import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/abstractions/external_link_launcher.dart';
import 'package:mini_browser/domain/abstractions/session_policy.dart';
import 'package:mini_browser/domain/abstractions/storage_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/models/external_link_request.dart';
import 'package:mini_browser/domain/models/server_redirect_notice.dart';
import 'package:mini_browser/domain/services/device_profile_discovery.dart';
import 'package:mini_browser/domain/services/profile_verification_evaluator.dart';
import 'package:mini_browser/domain/services/random_device_profile.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';

/// Internal pairing of an immutable [BrowserTab] with its live [BrowserEngine].
final class _TabSession {
  _TabSession({
    required this.tab,
    required this.engine,
    required this.subscription,
    this.activeProfile,
  });

  BrowserTab tab;
  final BrowserEngine engine;

  /// Profile currently applied to this tab's native session.
  DeviceProfile? activeProfile;

  /// Increments whenever the underlying native session is recreated.
  int sessionGeneration = 1;

  /// Set while the tab shows an app store the server redirected it to.
  ServerRedirectNotice? redirectNotice;
  final StreamSubscription<BrowserNavigationEvent> subscription;

  void dispose() {
    unawaited(subscription.cancel());
    engine.dispose();
  }
}

/// ViewModel coordinating tabs, navigation commands, bookmarks, history,
/// settings, and dynamic catalog-driven Device Profile management.
final class BrowserViewModel extends ChangeNotifier {
  BrowserViewModel({
    required this._engineFactory,
    required this._urlResolver,
    required this._bookmarkRepository,
    required this._historyRepository,
    required this._settingsRepository,
    required this._externalLinkLauncher,
    DeviceProfileCatalogRepository? deviceProfileRepository,
    this.supportsDeviceProfiles = true,
    Random? random,
  }) : _deviceProfileRepository =
           deviceProfileRepository ?? InMemoryDeviceProfileCatalogRepository(),
       _random = random ?? Random();

  final BrowserEngineFactory _engineFactory;
  final UrlResolver _urlResolver;
  final BookmarkRepository _bookmarkRepository;
  final HistoryRepository _historyRepository;
  final SettingsRepository _settingsRepository;
  final ExternalLinkLauncher _externalLinkLauncher;
  final DeviceProfileCatalogRepository _deviceProfileRepository;
  final Random _random;

  final bool supportsDeviceProfiles;

  final List<_TabSession> _sessions = [];
  int _activeIndex = 0;
  int _tabSequence = 0;

  List<BookmarkItem> _bookmarks = const [];
  List<HistoryEntry> _history = const [];
  BrowserSettings _settings = const BrowserSettings();

  List<DeviceProfile> _catalog = const [];
  DeviceProfile? _activeDeviceProfile;
  bool _randomDeviceProfile = false;
  List<ProfileHistoryEntry> _profileHistory = const [];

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

  /// Full auto-discovered device profile catalog loaded from JSON.
  List<DeviceProfile> get deviceCatalog => _catalog;

  /// Verified subset eligible for random selection and test rotation.
  List<DeviceProfile> get verifiedProfiles => _catalog
      .where((profile) => profile.verificationStatus.isVerified)
      .toList(growable: false);

  /// Verified subset carrying Client Hints (`Sec-CH-UA*`), used by default
  /// random rotation when supported by the active engine.
  List<DeviceProfile> get verifiedRandomPool {
    final verified = verifiedProfiles;
    final supportsHints = _sessions.isNotEmpty
        ? activeEngine.capabilities.supportsClientHintsOverride
        : BrowserEngineCapabilities.geckoAndroid.supportsClientHintsOverride;
    if (!supportsHints) return verified;
    final hinted = verified
        .where((profile) => profile.clientHints != null)
        .toList(growable: false);
    return hinted.isNotEmpty ? hinted : verified;
  }

  /// Catalog entry marked as default, or the first verified entry if none.
  DeviceProfile? get defaultCatalogProfile {
    for (final profile in _catalog) {
      if (profile.isDefault && profile.verificationStatus.isVerified) {
        return profile;
      }
    }
    final verified = verifiedProfiles;
    return verified.isNotEmpty ? verified.first : null;
  }

  /// Profile bound to the visible tab, or `null` when engine native defaults
  /// are active.
  DeviceProfile? get activeDeviceProfile {
    if (_sessions.isNotEmpty) {
      return _sessions[_activeIndex].activeProfile;
    }
    return _activeDeviceProfile;
  }

  /// Native session generation counter for the active tab (starts at 1 and
  /// increments every time a fresh native session is created).
  int get activeSessionGeneration =>
      _sessions.isEmpty ? 0 : _sessions[_activeIndex].sessionGeneration;

  bool get randomDeviceProfileEnabled => _randomDeviceProfile;
  List<ProfileHistoryEntry> get profileHistory => _profileHistory;

  ExternalLinkRequest? get activeExternalLinkRequest {
    final request = _externalLinkRequest;
    if (request == null || _sessions.isEmpty) return null;
    return request.tabId == activeTab.id ? request : null;
  }

  ServerRedirectNotice? get activeRedirectNotice =>
      _sessions.isEmpty ? null : _sessions[_activeIndex].redirectNotice;

  bool get isActiveTabBookmarked {
    final activeUrl = activeTab.url?.toString();
    if (activeUrl == null) return false;
    return _bookmarks.any((item) => item.url == activeUrl);
  }

  Widget buildTabView(int index) {
    final session = _sessions[index];
    return session.engine.buildView(key: ValueKey<String>(session.tab.id));
  }

  /// Loads initial settings, bookmarks, history, profile catalog, and creates
  /// the first tab session.
  Future<void> initialize() async {
    if (_initialized) return;
    _settings = await _settingsRepository.load();
    _bookmarks = await _bookmarkRepository.getAll();
    _history = await _historyRepository.getAll();

    if (supportsDeviceProfiles) {
      _catalog = await _deviceProfileRepository.loadCatalog();
      _randomDeviceProfile = await _deviceProfileRepository
          .loadRandomizeEachVisit();
      _profileHistory = await _deviceProfileRepository.loadHistory();
      final activeId = await _deviceProfileRepository.loadActiveProfileId();
      if (activeId != null) {
        _activeDeviceProfile = _findCatalogProfile(activeId);
      } else if (!_randomDeviceProfile) {
        _activeDeviceProfile = defaultCatalogProfile;
      }
    }

    final session = _createSession(switchToNew: true);
    await privacyPolicy.onTabCreated(session.engine);
    if (supportsDeviceProfiles && session.activeProfile != null) {
      await _recordProfileHistory(
        session.activeProfile!,
        trigger: _randomDeviceProfile
            ? ProfileSelectionTrigger.random
            : ProfileSelectionTrigger.initial,
        sessionNumber: session.sessionGeneration,
      );
    }
    _initialized = true;
    notifyListeners();
  }

  DeviceProfile? _findCatalogProfile(String id) {
    for (final profile in _catalog) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  Future<void> createTab({String? initialUrl}) async {
    final session = _createSession(switchToNew: true);
    notifyListeners();
    await privacyPolicy.onTabCreated(session.engine);
    if (initialUrl != null && initialUrl.trim().isNotEmpty) {
      await _navigateSession(session, initialUrl);
    }
  }

  void switchTab(String tabId) {
    final targetIndex = _sessions.indexWhere((s) => s.tab.id == tabId);
    if (targetIndex == -1 || targetIndex == _activeIndex) return;
    _activeIndex = targetIndex;
    notifyListeners();
  }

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

  /// Where submitting [rawInput] in the omnibox would lead, or `null` when it
  /// is empty.
  Uri? resolveInput(String rawInput) =>
      _urlResolver.resolve(rawInput, searchEngine: _settings.searchEngine);

  Future<void> navigateToInput(String rawInput) async {
    if (_sessions.isEmpty) return;
    await _navigateSession(_sessions[_activeIndex], rawInput);
  }

  /// Dispatches navigation commands.
  ///
  /// When [NavigationCommand.reload] runs while random profile rotation is
  /// enabled, it picks a new verified profile, recreates the native session,
  /// and reloads the current URL cleanly rather than reusing the old session.
  Future<void> executeCommand(NavigationCommand command) async {
    if (_sessions.isEmpty) return;
    final session = _sessions[_activeIndex];
    switch (command) {
      case NavigationCommand.back:
        await session.engine.goBack();
      case NavigationCommand.forward:
        await session.engine.goForward();
      case NavigationCommand.reload:
        if (supportsDeviceProfiles && _randomDeviceProfile) {
          await _rotateProfileAndRecreateSession(
            session,
            trigger: ProfileSelectionTrigger.refresh,
            reloadCurrentUrl: true,
          );
        } else {
          await session.engine.reload();
        }
      case NavigationCommand.stop:
        await session.engine.stopLoading();
        session.tab = session.tab.copyWith(
          status: BrowserLoadStatus.loaded,
          progress: 100,
        );
        notifyListeners();
      case NavigationCommand.home:
        await privacyPolicy.onTabResetOrClosed(session.engine);
        session.redirectNotice = null;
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

  Future<void> removeBookmark(String url) async {
    await _bookmarkRepository.removeByUrl(url);
    _bookmarks = await _bookmarkRepository.getAll();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await _historyRepository.clear();
    _history = const [];
    notifyListeners();
  }

  Future<void> clearBrowsingData() async {
    for (final session in _sessions) {
      await session.engine.clearBrowsingData();
    }
    await clearHistory();
  }

  Future<void> updateSearchEngine(SearchEngine engine) async {
    _settings = _settings.copyWith(searchEngine: engine);
    await _settingsRepository.save(_settings);
    notifyListeners();
  }

  Future<void> updatePrivacyMode(PrivacyMode mode) async {
    _settings = _settings.copyWith(privacyMode: mode);
    await _settingsRepository.save(_settings);
    if (mode.isEphemeral) {
      await clearBrowsingData();
    } else {
      notifyListeners();
    }
  }

  Future<void> burnActiveSession() async {
    await clearBrowsingData();
    if (_sessions.isEmpty) return;
    final session = _sessions[_activeIndex];
    session.redirectNotice = null;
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

  Future<void> setJavaScriptEnabled(bool enabled) async {
    _settings = _settings.copyWith(javaScriptEnabled: enabled);
    await _settingsRepository.save(_settings);
    for (final session in _sessions) {
      await session.engine.setJavaScriptEnabled(enabled);
    }
    notifyListeners();
  }

  Future<void> openExternalLink() async {
    final request = activeExternalLinkRequest;
    if (request == null || request.appNotFound) return;
    final outcome = await _externalLinkLauncher.open(request.url);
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

  void dismissExternalLink() {
    if (_externalLinkRequest == null) return;
    _externalLinkRequest = null;
    notifyListeners();
  }

  void dismissRedirectNotice() {
    if (activeRedirectNotice == null) return;
    _sessions[_activeIndex].redirectNotice = null;
    notifyListeners();
  }

  // --- Dynamic Device Profile Management ---

  /// Applies [profile] manually across sessions, ending random mode and
  /// recreating the native session cleanly.
  Future<void> applyDeviceProfile(
    DeviceProfile profile, {
    ProfileSelectionTrigger trigger = ProfileSelectionTrigger.manual,
  }) async {
    if (!supportsDeviceProfiles) return;
    _randomDeviceProfile = false;
    _activeDeviceProfile = profile;
    await _deviceProfileRepository.saveRandomizeEachVisit(false);
    await _deviceProfileRepository.saveActiveProfileId(profile.id);

    for (final session in List<_TabSession>.of(_sessions)) {
      await _recreateSessionForProfile(
        session,
        profile,
        reloadCurrentUrl: session.tab.url != null,
      );
    }

    if (_sessions.isNotEmpty) {
      await _recordProfileHistory(
        profile,
        trigger: trigger,
        sessionNumber: _sessions[_activeIndex].sessionGeneration,
      );
    }
    notifyListeners();
  }

  /// Applies the catalog's default verified profile (or engine default if none).
  Future<void> applyDefaultDeviceProfile() async {
    final fallback = defaultCatalogProfile;
    if (fallback == null) {
      await resetDeviceProfile();
    } else {
      await applyDeviceProfile(
        fallback,
        trigger: ProfileSelectionTrigger.initial,
      );
    }
  }

  /// Clears profile overrides and recreates clean native default sessions.
  Future<void> resetDeviceProfile() async {
    if (!supportsDeviceProfiles) return;
    _randomDeviceProfile = false;
    _activeDeviceProfile = null;
    await _deviceProfileRepository.saveRandomizeEachVisit(false);
    await _deviceProfileRepository.saveActiveProfileId(null);

    for (final session in List<_TabSession>.of(_sessions)) {
      await _recreateSessionForProfile(
        session,
        null,
        reloadCurrentUrl: session.tab.url != null,
      );
    }

    if (_sessions.isNotEmpty) {
      final ua = await readEffectiveUserAgent();
      await _recordRawHistory(
        profileId: 'native_default',
        profileName: 'Standart (Native GeckoView)',
        browserLabel: ua ?? 'GeckoView',
        status: ProfileVerificationStatus.verified,
        trigger: ProfileSelectionTrigger.reset,
        sessionNumber: _sessions[_activeIndex].sessionGeneration,
      );
    }
    notifyListeners();
  }

  /// Enables or disables automatic verified-only random rotation on refresh
  /// and new visits.
  Future<void> setRandomDeviceProfile(bool enabled) async {
    if (!supportsDeviceProfiles || enabled == _randomDeviceProfile) return;
    _randomDeviceProfile = enabled;
    await _deviceProfileRepository.saveRandomizeEachVisit(enabled);

    if (enabled) {
      for (final session in List<_TabSession>.of(_sessions)) {
        await _rotateProfileAndRecreateSession(
          session,
          trigger: ProfileSelectionTrigger.random,
          reloadCurrentUrl: session.tab.url != null,
        );
      }
    } else {
      for (final session in List<_TabSession>.of(_sessions)) {
        await _recreateSessionForProfile(
          session,
          _activeDeviceProfile,
          reloadCurrentUrl: session.tab.url != null,
        );
      }
    }
    notifyListeners();
  }

  /// Starts a fresh native test session on the active tab (optionally picking
  /// a new verified profile), clearing caches and resetting stale state.
  Future<void> startNewTestSession({bool rotateProfile = true}) async {
    if (!supportsDeviceProfiles || _sessions.isEmpty) return;
    final session = _sessions[_activeIndex];
    if (rotateProfile) {
      await _rotateProfileAndRecreateSession(
        session,
        trigger: _randomDeviceProfile
            ? ProfileSelectionTrigger.refresh
            : ProfileSelectionTrigger.random,
        reloadCurrentUrl: session.tab.url != null,
      );
    } else {
      await _recreateSessionForProfile(
        session,
        session.activeProfile,
        reloadCurrentUrl: session.tab.url != null,
      );
    }
    notifyListeners();
  }

  /// Reads the live `User-Agent` currently reported by the active engine.
  Future<String?> readEffectiveUserAgent() async {
    if (_sessions.isEmpty) return null;
    try {
      return await activeEngine.getUserAgent();
    } catch (_) {
      return null;
    }
  }

  /// Merges discovered/external JSON profiles into the catalog, evaluates
  /// untested entries against the active engine's capabilities, and saves.
  Future<CatalogMergeResult> updateCatalogFromJson(String rawJson) async {
    const discovery = DeviceProfileDiscoveryEngine();
    final merged = discovery.mergeFromJson(
      rawJson: rawJson,
      existing: _catalog,
    );
    final caps = _sessions.isNotEmpty
        ? activeEngine.capabilities
        : BrowserEngineCapabilities.geckoAndroid;
    final evaluated = [
      for (final p in merged.profiles)
        p.verificationStatus == ProfileVerificationStatus.untested
            ? ProfileVerificationEvaluator.evaluateAgainstCapabilities(
                profile: p,
                capabilities: caps,
              ).applyTo(p)
            : p,
    ];
    _catalog = List.unmodifiable(evaluated);
    await _deviceProfileRepository.saveCatalog(_catalog);
    notifyListeners();
    return CatalogMergeResult(
      profiles: _catalog,
      addedCount: merged.addedCount,
      updatedCount: merged.updatedCount,
      skippedCount: merged.skippedCount,
    );
  }

  /// Re-evaluates the entire catalog against the active engine's capabilities
  /// and persists the refreshed statuses.
  Future<void> verifyCatalogAgainstActiveEngine() async {
    if (_catalog.isEmpty) return;
    final caps = _sessions.isNotEmpty
        ? activeEngine.capabilities
        : BrowserEngineCapabilities.geckoAndroid;
    final updated = [
      for (final profile in _catalog)
        ProfileVerificationEvaluator.evaluateAgainstCapabilities(
          profile: profile,
          capabilities: caps,
        ).applyTo(profile),
    ];
    _catalog = List.unmodifiable(updated);
    await _deviceProfileRepository.saveCatalog(_catalog);
    notifyListeners();
  }

  /// Applies externally collected verification results (e.g. from an on-device
  /// local HTTP probe suite) to matching catalog profiles.
  Future<void> applyVerificationResults(
    Map<String, ProfileVerificationResult> results,
  ) async {
    if (results.isEmpty) return;
    _catalog = List.unmodifiable([
      for (final profile in _catalog)
        results[profile.id]?.applyTo(profile) ?? profile,
    ]);
    await _deviceProfileRepository.saveCatalog(_catalog);
    notifyListeners();
  }

  Future<void> resetCatalogToBundled() async {
    _catalog = await _deviceProfileRepository.resetCatalogToBundled();
    notifyListeners();
  }

  Future<void> clearProfileHistory() async {
    _profileHistory = const [];
    await _deviceProfileRepository.saveHistory(_profileHistory);
    notifyListeners();
  }

  Future<void> _rotateProfileAndRecreateSession(
    _TabSession session, {
    required ProfileSelectionTrigger trigger,
    required bool reloadCurrentUrl,
  }) async {
    final next = RandomDeviceProfile.nextVerified(
      _catalog,
      _random,
      previous: session.activeProfile,
      preferClientHints:
          session.engine.capabilities.supportsClientHintsOverride,
    );
    if (next == null) {
      await _recreateSessionForProfile(
        session,
        session.activeProfile,
        reloadCurrentUrl: reloadCurrentUrl,
      );
      return;
    }
    await _recreateSessionForProfile(
      session,
      next,
      reloadCurrentUrl: reloadCurrentUrl,
    );
    await _recordProfileHistory(
      next,
      trigger: trigger,
      sessionNumber: session.sessionGeneration,
    );
  }

  Future<void> _recreateSessionForProfile(
    _TabSession session,
    DeviceProfile? profile, {
    required bool reloadCurrentUrl,
  }) async {
    session.activeProfile = profile;
    session.sessionGeneration += 1;
    session.redirectNotice = null;
    if (_externalLinkRequest?.tabId == session.tab.id) {
      _externalLinkRequest = null;
    }

    await session.engine.recreateSession(
      javaScriptEnabled: _settings.javaScriptEnabled,
      userAgent: profile?.userAgent,
      clientHints: profile?.clientHints,
      clearCache: true,
      clearAllData: _settings.privacyMode.isEphemeral,
    );

    final targetUrl = session.tab.url;
    if (reloadCurrentUrl && targetUrl != null) {
      session.tab = session.tab.copyWith(
        status: BrowserLoadStatus.loading,
        progress: 5,
        canGoBack: false,
        canGoForward: false,
        clearError: true,
      );
      notifyListeners();
      await session.engine.loadUrl(targetUrl);
    } else {
      session.tab = session.tab.copyWith(canGoBack: false, canGoForward: false);
      notifyListeners();
    }
  }

  Future<void> _recordProfileHistory(
    DeviceProfile profile, {
    required ProfileSelectionTrigger trigger,
    required int sessionNumber,
  }) => _recordRawHistory(
    profileId: profile.id,
    profileName: profile.fullDeviceName,
    browserLabel: '${profile.osLabel} · ${profile.browserLabel}',
    status: profile.verificationStatus,
    trigger: trigger,
    sessionNumber: sessionNumber,
  );

  Future<void> _recordRawHistory({
    required String profileId,
    required String profileName,
    required String browserLabel,
    required ProfileVerificationStatus status,
    required ProfileSelectionTrigger trigger,
    required int sessionNumber,
  }) async {
    final entry = ProfileHistoryEntry(
      profileId: profileId,
      profileName: profileName,
      browserLabel: browserLabel,
      verificationStatus: status,
      trigger: trigger,
      appliedAt: DateTime.now(),
      sessionNumber: sessionNumber,
    );
    _profileHistory = List.unmodifiable([entry, ..._profileHistory].take(100));
    await _deviceProfileRepository.saveHistory(_profileHistory);
  }

  _TabSession _createSession({required bool switchToNew}) {
    _tabSequence += 1;
    final tabId = 'tab-$_tabSequence';
    final initialProfile = supportsDeviceProfiles
        ? (_randomDeviceProfile
              ? RandomDeviceProfile.nextVerified(
                  _catalog,
                  _random,
                  preferClientHints: BrowserEngineCapabilities
                      .geckoAndroid
                      .supportsClientHintsOverride,
                )
              : _activeDeviceProfile)
        : null;
    final engine = _engineFactory.createEngine(
      tabId,
      javaScriptEnabled: _settings.javaScriptEnabled,
      userAgent: initialProfile?.userAgent,
      clientHints: initialProfile?.clientHints,
    );
    late final _TabSession session;
    final subscription = engine.events.listen(
      (event) => _handleEngineEvent(session, event),
    );
    session = _TabSession(
      tab: BrowserTab(id: tabId),
      engine: engine,
      subscription: subscription,
      activeProfile: initialProfile,
    );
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

    session.redirectNotice = null;
    session.tab = session.tab.copyWith(
      url: resolved,
      title: resolved.host.isNotEmpty ? resolved.host : resolved.toString(),
      status: BrowserLoadStatus.loading,
      progress: 5,
      clearError: true,
    );
    notifyListeners();

    if (supportsDeviceProfiles && _randomDeviceProfile) {
      await _rotateProfileAndRecreateSession(
        session,
        trigger: ProfileSelectionTrigger.random,
        reloadCurrentUrl: false,
      );
    }

    await session.engine.loadUrl(resolved);
  }

  void _handleEngineEvent(_TabSession session, BrowserNavigationEvent event) {
    switch (event) {
      case PageStartedEvent(:final url):
        if (_externalLinkRequest?.tabId == session.tab.id) {
          _externalLinkRequest = null;
        }
        if (!ServerRedirectNotice.isStoreLink(url)) {
          session.redirectNotice = null;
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
        final resolvedTitle = (title != null && title.trim().isNotEmpty)
            ? title.trim()
            : url.host;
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
        session.tab = session.tab.copyWith(
          url: pageUrl,
          status: session.tab.status.isBusy
              ? BrowserLoadStatus.loaded
              : session.tab.status,
          progress: session.tab.status.isBusy ? 100 : session.tab.progress,
        );
      case UrlChangedEvent(:final url):
        session.tab = session.tab.copyWith(url: url);
      case ServerRedirectEvent(:final from, :final to):
        if (!ServerRedirectNotice.appliesTo(from: from, to: to)) return;
        session.redirectNotice = ServerRedirectNotice(
          originalUrl: from,
          targetUrl: to,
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
