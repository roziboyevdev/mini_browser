import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/abstractions/external_link_launcher.dart';
import 'package:mini_browser/domain/abstractions/session_policy.dart';
import 'package:mini_browser/domain/abstractions/storage_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/models/external_link_request.dart';
import 'package:mini_browser/domain/services/random_device_profile.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';

/// Internal pairing of an immutable [BrowserTab] with its live [BrowserEngine].
final class _TabSession {
  _TabSession({
    required this.tab,
    required this.engine,
    required this.subscription,
  });

  BrowserTab tab;
  final BrowserEngine engine;

  /// Profile picked for this tab's current visit while random mode is on.
  DeviceProfile? randomProfile;
  final StreamSubscription<BrowserNavigationEvent> subscription;

  void dispose() {
    unawaited(subscription.cancel());
    engine.dispose();
  }
}

/// ViewModel coordinating tabs, navigation commands, bookmarks, history, and settings.
final class BrowserViewModel extends ChangeNotifier {
  BrowserViewModel({
    required this._engineFactory,
    required this._urlResolver,
    required this._bookmarkRepository,
    required this._historyRepository,
    required this._settingsRepository,
    required this._deviceProfileRepository,
    required this._externalLinkLauncher,
    bool? supportsDeviceProfiles,
    Random? random,
  })  : supportsDeviceProfiles = supportsDeviceProfiles ??
            defaultTargetPlatform == TargetPlatform.android,
        _random = random ?? Random();

  final BrowserEngineFactory _engineFactory;
  final UrlResolver _urlResolver;
  final BookmarkRepository _bookmarkRepository;
  final HistoryRepository _historyRepository;
  final SettingsRepository _settingsRepository;
  final DeviceProfileRepository _deviceProfileRepository;
  final ExternalLinkLauncher _externalLinkLauncher;
  final Random _random;

  /// Device profiles spoof an Android Chrome identity, so they are only
  /// applied when the app itself runs on Android.
  final bool supportsDeviceProfiles;

  final List<_TabSession> _sessions = [];
  int _activeIndex = 0;
  int _tabSequence = 0;

  List<BookmarkItem> _bookmarks = const [];
  List<HistoryEntry> _history = const [];
  BrowserSettings _settings = const BrowserSettings();
  DeviceProfile? _activeDeviceProfile;
  List<DeviceProfile> _savedDeviceProfiles = const [];
  bool _randomDeviceProfile = false;
  ExternalLinkRequest? _externalLinkRequest;
  bool _initialized = false;

  bool get isInitialized => _initialized;
  List<BrowserTab> get tabs =>
      List.unmodifiable(_sessions.map((session) => session.tab));
  int get activeIndex => _activeIndex;
  int get tabCount => _sessions.length;
  BrowserTab get activeTab => _sessions[_activeIndex].tab;
  BrowserEngine get activeEngine => _sessions[_activeIndex].engine;
  List<BookmarkItem> get bookmarks => _bookmarks;
  List<HistoryEntry> get history => _history;
  BrowserSettings get settings => _settings;
  SessionPrivacyPolicy get privacyPolicy =>
      SessionPrivacyPolicy.fromMode(_settings.privacyMode);

  /// Profile applied to the visible tab, or `null` while the engine default
  /// UA is in use. In random mode this is the tab's profile for its current
  /// visit rather than the fixed selection.
  DeviceProfile? get activeDeviceProfile {
    if (_randomDeviceProfile && _sessions.isNotEmpty) {
      return _sessions[_activeIndex].randomProfile;
    }
    return _activeDeviceProfile;
  }

  /// Whether every visit (address bar, bookmark, history, reload) gets a new
  /// random device profile instead of the fixed selection.
  bool get randomDeviceProfileEnabled => _randomDeviceProfile;
  List<DeviceProfile> get savedDeviceProfiles => _savedDeviceProfiles;

  /// Pending request of the visible tab's page to open another app, if any.
  ExternalLinkRequest? get activeExternalLinkRequest {
    final request = _externalLinkRequest;
    if (request == null || _sessions.isEmpty) return null;
    return request.tabId == activeTab.id ? request : null;
  }

  /// `User-Agent` override handed to engines; `null` means engine default.
  String? get userAgentOverride => activeDeviceProfile?.userAgent;

  bool get isActiveTabBookmarked {
    final activeUrl = activeTab.url?.toString();
    if (activeUrl == null) return false;
    return _bookmarks.any((item) => item.url == activeUrl);
  }

  /// Exposes the engine widget for the tab at [index] inside an [IndexedStack].
  Widget buildTabView(int index) {
    final session = _sessions[index];
    return session.engine.buildView(key: ValueKey<String>(session.tab.id));
  }

  /// Loads initial settings, bookmarks, history, and creates the first tab.
  Future<void> initialize() async {
    if (_initialized) return;
    _settings = await _settingsRepository.load();
    _bookmarks = await _bookmarkRepository.getAll();
    _history = await _historyRepository.getAll();
    if (supportsDeviceProfiles) {
      _activeDeviceProfile = await _deviceProfileRepository.loadActive();
      _savedDeviceProfiles = await _deviceProfileRepository.getSaved();
      _randomDeviceProfile =
          await _deviceProfileRepository.loadRandomizeEachVisit();
    }
    final session = _createSession(switchToNew: true);
    await privacyPolicy.onTabCreated(session.engine);
    _initialized = true;
    notifyListeners();
  }

  /// Creates a new tab and optionally navigates it to [initialUrl].
  Future<void> createTab({String? initialUrl}) async {
    final session = _createSession(switchToNew: true);
    notifyListeners();
    await privacyPolicy.onTabCreated(session.engine);
    if (initialUrl != null && initialUrl.trim().isNotEmpty) {
      await _navigateSession(session, initialUrl);
    }
  }

  /// Switches the active tab to the one matching [tabId].
  void switchTab(String tabId) {
    final targetIndex = _sessions.indexWhere((s) => s.tab.id == tabId);
    if (targetIndex == -1 || targetIndex == _activeIndex) return;
    _activeIndex = targetIndex;
    notifyListeners();
  }

  /// Closes the tab matching [tabId], resetting to a fresh tab if it was the last one.
  Future<void> closeTab(String tabId) async {
    final index = _sessions.indexWhere((s) => s.tab.id == tabId);
    if (index == -1) return;

    final removed = _sessions.removeAt(index);
    if (_externalLinkRequest?.tabId == tabId) {
      _externalLinkRequest = null;
    }

    if (_sessions.isEmpty) {
      final fresh = _createSession(switchToNew: true);
      notifyListeners();
      await privacyPolicy.onTabResetOrClosed(removed.engine);
      removed.dispose();
      await privacyPolicy.onTabCreated(fresh.engine);
      return;
    }

    if (_activeIndex >= _sessions.length) {
      _activeIndex = _sessions.length - 1;
    } else if (index < _activeIndex) {
      _activeIndex -= 1;
    }
    notifyListeners();
    await privacyPolicy.onTabResetOrClosed(removed.engine);
    removed.dispose();
  }

  /// Resolves [rawInput] via [UrlResolver] and loads it in the active tab.
  Future<void> navigateToInput(String rawInput) async {
    if (_sessions.isEmpty) return;
    await _navigateSession(_sessions[_activeIndex], rawInput);
  }

  /// Dispatches a [NavigationCommand] cleanly using Dart 3 exhaustive switching.
  Future<void> executeCommand(NavigationCommand command) async {
    if (_sessions.isEmpty) return;
    final session = _sessions[_activeIndex];
    switch (command) {
      case NavigationCommand.back:
        await session.engine.goBack();
      case NavigationCommand.forward:
        await session.engine.goForward();
      case NavigationCommand.reload:
        await _rotateRandomProfile(session);
        await session.engine.reload();
      case NavigationCommand.stop:
        await session.engine.stopLoading();
        session.tab = session.tab.copyWith(
          status: BrowserLoadStatus.loaded,
          progress: 100,
        );
        notifyListeners();
      case NavigationCommand.home:
        await privacyPolicy.onTabResetOrClosed(session.engine);
        session.tab = session.tab.copyWith(
          title: 'Yangi sahifa',
          clearUrl: true,
          status: BrowserLoadStatus.idle,
          progress: 0,
          canGoBack: false,
          canGoForward: false,
          clearError: true,
        );
        notifyListeners();
    }
  }

  /// Toggles bookmark state for the currently active tab's URL.
  Future<void> toggleBookmarkForActiveTab() async {
    final uri = activeTab.url;
    if (uri == null) return;
    final urlString = uri.toString();
    final exists = await _bookmarkRepository.isBookmarked(urlString);
    if (exists) {
      await _bookmarkRepository.removeByUrl(urlString);
    } else {
      await _bookmarkRepository.add(
        BookmarkItem(
          id: 'bm-${DateTime.now().microsecondsSinceEpoch}',
          title: activeTab.displayTitle,
          url: urlString,
          createdAt: DateTime.now(),
        ),
      );
    }
    _bookmarks = await _bookmarkRepository.getAll();
    notifyListeners();
  }

  /// Removes a bookmark by [url].
  Future<void> removeBookmark(String url) async {
    await _bookmarkRepository.removeByUrl(url);
    _bookmarks = await _bookmarkRepository.getAll();
    notifyListeners();
  }

  /// Clears all saved history entries.
  Future<void> clearHistory() async {
    await _historyRepository.clear();
    _history = const [];
    notifyListeners();
  }

  /// Clears cookies, cache, and local storage across all open engines.
  Future<void> clearBrowsingData() async {
    for (final session in _sessions) {
      await session.engine.clearBrowsingData();
    }
    await clearHistory();
  }

  /// Updates the default search engine preference.
  Future<void> updateSearchEngine(SearchEngine engine) async {
    _settings = _settings.copyWith(searchEngine: engine);
    await _settingsRepository.save(_settings);
    notifyListeners();
  }

  /// Updates the active [PrivacyMode] and clears retained data if ephemeral.
  Future<void> updatePrivacyMode(PrivacyMode mode) async {
    _settings = _settings.copyWith(privacyMode: mode);
    await _settingsRepository.save(_settings);
    if (mode.isEphemeral) {
      await clearBrowsingData();
    } else {
      notifyListeners();
    }
  }

  /// Clears all cookies, cache, storage, and resets the active tab to home.
  Future<void> burnActiveSession() async {
    await clearBrowsingData();
    if (_sessions.isEmpty) return;
    final session = _sessions[_activeIndex];
    session.tab = session.tab.copyWith(
      title: 'Yangi sahifa',
      clearUrl: true,
      status: BrowserLoadStatus.idle,
      progress: 0,
      canGoBack: false,
      canGoForward: false,
      clearError: true,
    );
    notifyListeners();
  }

  /// Toggles JavaScript support across all active tabs and persists the setting.
  Future<void> setJavaScriptEnabled(bool enabled) async {
    _settings = _settings.copyWith(javaScriptEnabled: enabled);
    await _settingsRepository.save(_settings);
    for (final session in _sessions) {
      await session.engine.setJavaScriptEnabled(enabled);
    }
    notifyListeners();
  }

  /// Opens the pending external link in its app after the user agreed to it.
  ///
  /// Falls back to the link's web page when it names one, and otherwise keeps
  /// the request flagged as [ExternalLinkRequest.appNotFound].
  Future<void> openExternalLink() async {
    final request = activeExternalLinkRequest;
    if (request == null || request.appNotFound) return;
    final outcome = await _externalLinkLauncher.open(request.url);
    // The user may have dismissed it or navigated away in the meantime.
    if (_externalLinkRequest != request) return;

    switch (outcome) {
      case ExternalLinkLaunched():
        _externalLinkRequest = null;
        notifyListeners();
      case ExternalLinkFallback(:final url):
        _externalLinkRequest = null;
        notifyListeners();
        final index = _sessions.indexWhere((s) => s.tab.id == request.tabId);
        if (index != -1) {
          await _navigateSession(_sessions[index], url.toString());
        }
      case ExternalLinkNotFound():
        _externalLinkRequest = request.copyWith(appNotFound: true);
        notifyListeners();
    }
  }

  /// Declines (or closes) the pending external link prompt.
  void dismissExternalLink() {
    if (_externalLinkRequest == null) return;
    _externalLinkRequest = null;
    notifyListeners();
  }

  /// Applies [profile] to every tab and remembers it as the active one.
  ///
  /// With [saveToLibrary] the profile is also stored for later reuse.
  Future<void> applyDeviceProfile(
    DeviceProfile profile, {
    bool saveToLibrary = false,
  }) async {
    if (!supportsDeviceProfiles) return;
    if (saveToLibrary) {
      await _deviceProfileRepository.save(profile);
      _savedDeviceProfiles = await _deviceProfileRepository.getSaved();
    }
    await _setActiveDeviceProfile(profile);
  }

  /// Drops the active profile so engines fall back to their default UA.
  Future<void> resetDeviceProfile() async {
    if (!supportsDeviceProfiles) return;
    await _setActiveDeviceProfile(null);
  }

  /// Turns random mode on or off.
  ///
  /// While on, every tab gets a freshly picked profile for each visit. Turning
  /// it off brings back the fixed profile chosen before (or the engine
  /// default). Open pages are reloaded either way.
  Future<void> setRandomDeviceProfile(bool enabled) async {
    if (!supportsDeviceProfiles || enabled == _randomDeviceProfile) return;
    _randomDeviceProfile = enabled;
    await _deviceProfileRepository.saveRandomizeEachVisit(enabled);
    for (final session in List<_TabSession>.of(_sessions)) {
      session.randomProfile = enabled
          ? RandomDeviceProfile.next(_random, previous: session.randomProfile)
          : null;
    }
    notifyListeners();
    await _applyProfilesToSessions();
  }

  /// Removes a saved profile; the currently applied UA is left untouched.
  Future<void> deleteSavedDeviceProfile(String id) async {
    await _deviceProfileRepository.remove(id);
    _savedDeviceProfiles = await _deviceProfileRepository.getSaved();
    notifyListeners();
  }

  /// Reads the `User-Agent` the active tab's engine really reports right now.
  Future<String?> readEffectiveUserAgent() async {
    if (_sessions.isEmpty) return null;
    try {
      return await activeEngine.getUserAgent();
    } catch (_) {
      return null;
    }
  }

  /// Makes [profile] the fixed selection; choosing one ends random mode.
  Future<void> _setActiveDeviceProfile(DeviceProfile? profile) async {
    final wasRandom = _randomDeviceProfile;
    final previousUserAgent = _activeDeviceProfile?.userAgent;
    _activeDeviceProfile = profile;
    await _deviceProfileRepository.saveActive(profile);
    if (wasRandom) {
      _randomDeviceProfile = false;
      await _deviceProfileRepository.saveRandomizeEachVisit(false);
      for (final session in _sessions) {
        session.randomProfile = null;
      }
    }
    notifyListeners();
    if (!wasRandom && profile?.userAgent == previousUserAgent) return;
    await _applyProfilesToSessions();
  }

  DeviceProfile? _profileFor(_TabSession session) =>
      _randomDeviceProfile ? session.randomProfile : _activeDeviceProfile;

  /// Pushes each tab's profile to its engine and reloads open pages.
  Future<void> _applyProfilesToSessions() async {
    for (final session in List<_TabSession>.of(_sessions)) {
      final profile = _profileFor(session);
      await session.engine.setUserAgent(profile?.userAgent);
      await session.engine.setUserAgentClientHints(profile?.clientHints);
      // A loaded document keeps the UA it was requested with, so reload it to
      // re-request the page and refresh `navigator.userAgent`.
      if (session.tab.url != null) {
        await session.engine.reload();
      }
    }
  }

  /// In random mode, gives [session] a new profile for the visit that is
  /// about to start. Links followed inside a page keep the visit's profile.
  Future<void> _rotateRandomProfile(_TabSession session) async {
    if (!_randomDeviceProfile) return;
    final profile = RandomDeviceProfile.next(
      _random,
      previous: session.randomProfile,
    );
    session.randomProfile = profile;
    await session.engine.setUserAgent(profile.userAgent);
    await session.engine.setUserAgentClientHints(profile.clientHints);
  }

  _TabSession _createSession({required bool switchToNew}) {
    _tabSequence += 1;
    final tabId = 'tab-$_tabSequence';
    final randomProfile =
        _randomDeviceProfile ? RandomDeviceProfile.next(_random) : null;
    final profile = _randomDeviceProfile ? randomProfile : _activeDeviceProfile;
    final engine = _engineFactory.createEngine(
      tabId,
      javaScriptEnabled: _settings.javaScriptEnabled,
      userAgent: profile?.userAgent,
      clientHints: profile?.clientHints,
    );
    late final _TabSession session;
    final subscription = engine.events.listen(
      (event) => _handleEngineEvent(session, event),
    );
    session = _TabSession(
      tab: BrowserTab(id: tabId),
      engine: engine,
      subscription: subscription,
    )..randomProfile = randomProfile;
    _sessions.add(session);
    if (switchToNew) {
      _activeIndex = _sessions.length - 1;
    }
    return session;
  }

  Future<void> _navigateSession(_TabSession session, String rawInput) async {
    final resolved = _urlResolver.resolve(
      rawInput,
      searchEngine: _settings.searchEngine,
    );
    if (resolved == null) return;

    session.tab = session.tab.copyWith(
      url: resolved,
      title: resolved.host.isNotEmpty ? resolved.host : resolved.toString(),
      status: BrowserLoadStatus.loading,
      progress: 5,
      clearError: true,
    );
    notifyListeners();
    await _rotateRandomProfile(session);
    notifyListeners();
    await session.engine.loadUrl(resolved);
  }

  void _handleEngineEvent(_TabSession session, BrowserNavigationEvent event) {
    switch (event) {
      case PageStartedEvent(:final url):
        // A new page replaces whatever the previous one asked for.
        if (_externalLinkRequest?.tabId == session.tab.id) {
          _externalLinkRequest = null;
        }
        session.tab = session.tab.copyWith(
          url: url,
          status: BrowserLoadStatus.loading,
          progress: 10,
          clearError: true,
        );
      case ProgressChangedEvent(:final progress):
        session.tab = session.tab.copyWith(
          progress: progress.clamp(0, 100),
          status: progress >= 100
              ? BrowserLoadStatus.loaded
              : BrowserLoadStatus.loading,
        );
      case PageFinishedEvent(:final url, :final title):
        final resolvedTitle =
            (title != null && title.trim().isNotEmpty) ? title.trim() : url.host;
        session.tab = session.tab.copyWith(
          url: url,
          title: resolvedTitle,
          status: BrowserLoadStatus.loaded,
          progress: 100,
          clearError: true,
        );
        if (privacyPolicy.shouldRecordHistory) {
          unawaited(_recordHistory(resolvedTitle, url.toString()));
        }
      case TitleChangedEvent(:final title):
        if (title.trim().isNotEmpty) {
          session.tab = session.tab.copyWith(title: title.trim());
        }
      case NavigationErrorEvent(:final description):
        session.tab = session.tab.copyWith(
          status: BrowserLoadStatus.error,
          errorMessage: description,
          progress: 0,
        );
      case ExternalLinkRequestedEvent(:final url, :final pageUrl):
        _externalLinkRequest = ExternalLinkRequest(
          tabId: session.tab.id,
          url: url,
        );
        // The engine cancelled that navigation: nothing is loading anymore
        // and the page that was on screen is still the current one.
        session.tab = session.tab.copyWith(
          url: pageUrl,
          status: session.tab.status.isBusy
              ? BrowserLoadStatus.loaded
              : session.tab.status,
          progress: session.tab.status.isBusy ? 100 : session.tab.progress,
        );
      case NavigationHistoryStateEvent(:final canGoBack, :final canGoForward):
        session.tab = session.tab.copyWith(
          canGoBack: canGoBack,
          canGoForward: canGoForward,
        );
    }
    notifyListeners();
  }

  Future<void> _recordHistory(String title, String url) async {
    await _historyRepository.record(
      HistoryEntry(
        id: 'hist-${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        url: url,
        visitedAt: DateTime.now(),
      ),
    );
    _history = await _historyRepository.getAll();
    notifyListeners();
  }

  @override
  void dispose() {
    for (final session in _sessions) {
      session.dispose();
    }
    _sessions.clear();
    super.dispose();
  }
}
