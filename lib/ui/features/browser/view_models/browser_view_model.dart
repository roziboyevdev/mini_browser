import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/abstractions/session_policy.dart';
import 'package:mini_browser/domain/abstractions/storage_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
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
  });

  final BrowserEngineFactory _engineFactory;
  final UrlResolver _urlResolver;
  final BookmarkRepository _bookmarkRepository;
  final HistoryRepository _historyRepository;
  final SettingsRepository _settingsRepository;

  final List<_TabSession> _sessions = [];
  int _activeIndex = 0;
  int _tabSequence = 0;

  List<BookmarkItem> _bookmarks = const [];
  List<HistoryEntry> _history = const [];
  BrowserSettings _settings = const BrowserSettings();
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

  _TabSession _createSession({required bool switchToNew}) {
    _tabSequence += 1;
    final tabId = 'tab-$_tabSequence';
    final engine = _engineFactory.createEngine(
      tabId,
      javaScriptEnabled: _settings.javaScriptEnabled,
    );
    late final _TabSession session;
    final subscription = engine.events.listen(
      (event) => _handleEngineEvent(session, event),
    );
    session = _TabSession(
      tab: BrowserTab(id: tabId),
      engine: engine,
      subscription: subscription,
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

    session.tab = session.tab.copyWith(
      url: resolved,
      title: resolved.host.isNotEmpty ? resolved.host : resolved.toString(),
      status: BrowserLoadStatus.loading,
      progress: 5,
      clearError: true,
    );
    notifyListeners();
    await session.engine.loadUrl(resolved);
  }

  void _handleEngineEvent(_TabSession session, BrowserNavigationEvent event) {
    switch (event) {
      case PageStartedEvent(:final url):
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
