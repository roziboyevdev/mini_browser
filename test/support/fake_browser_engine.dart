import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/abstractions/external_link_launcher.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/user_agent_client_hints.dart';

/// Test double implementing [BrowserEngine] without platform WebView channels.
final class FakeBrowserEngine implements BrowserEngine {
  FakeBrowserEngine(
    this.tabId, {
    String? userAgent,
    UserAgentClientHints? clientHints,
    BrowserEngineCapabilities? capabilities,
  }) : _capabilities = capabilities ?? defaultCapabilities {
    _userAgent = userAgent;
    _clientHints = clientHints;
  }

  static const BrowserEngineCapabilities defaultCapabilities =
      BrowserEngineCapabilities.geckoAndroid;

  static const String defaultUserAgent =
      'Mozilla/5.0 (Android 15; Mobile; rv:162.0) Gecko/162.0 Firefox/162.0';

  final String tabId;
  final BrowserEngineCapabilities _capabilities;
  final StreamController<BrowserNavigationEvent> _events =
      StreamController<BrowserNavigationEvent>.broadcast();

  final List<Uri> loadedUris = [];
  bool javaScriptEnabled = true;
  String? _userAgent;
  UserAgentClientHints? _clientHints;
  int clearCount = 0;
  int clearCacheCount = 0;
  int reloadCount = 0;
  int recreateCount = 0;
  int clearAllOnRecreateCount = 0;
  bool disposed = false;

  String? get userAgentOverride => _userAgent;
  UserAgentClientHints? get clientHintsOverride => _clientHints;

  @override
  BrowserEngineCapabilities get capabilities => _capabilities;

  @override
  Stream<BrowserNavigationEvent> get events => _events.stream;

  void emit(BrowserNavigationEvent event) {
    if (!disposed) {
      _events.add(event);
    }
  }

  @override
  Future<void> loadUrl(Uri uri) async {
    loadedUris.add(uri);
    emit(PageStartedEvent(uri));
    emit(const ProgressChangedEvent(60));
    emit(
      NavigationHistoryStateEvent(
        canGoBack: loadedUris.length > 1,
        canGoForward: false,
      ),
    );
    emit(PageFinishedEvent(url: uri, title: 'Title for ${uri.host}'));
  }

  @override
  Future<void> goBack() async {}

  @override
  Future<void> goForward() async {}

  @override
  Future<void> reload() async {
    reloadCount += 1;
    if (loadedUris.isNotEmpty) {
      await loadUrl(loadedUris.last);
    }
  }

  @override
  Future<void> stopLoading() async {}

  @override
  Future<void> setJavaScriptEnabled(bool enabled) async {
    javaScriptEnabled = enabled;
  }

  @override
  Future<void> setUserAgent(String? userAgent) async {
    _userAgent = userAgent;
  }

  @override
  Future<void> setUserAgentClientHints(
    UserAgentClientHints? clientHints,
  ) async {
    _clientHints = clientHints;
  }

  @override
  Future<String?> getUserAgent() async => _userAgent ?? defaultUserAgent;

  @override
  Future<void> clearCache() async {
    clearCacheCount += 1;
  }

  @override
  Future<void> recreateSession({
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
    bool clearCache = true,
    bool clearAllData = false,
  }) async {
    recreateCount += 1;
    this.javaScriptEnabled = javaScriptEnabled;
    _userAgent = userAgent;
    _clientHints = clientHints;
    if (clearAllData) {
      clearAllOnRecreateCount += 1;
      clearCount += 1;
    } else if (clearCache) {
      clearCacheCount += 1;
    }
  }

  @override
  Future<void> clearBrowsingData() async {
    clearCount += 1;
  }

  @override
  Widget buildView({Key? key}) {
    return Container(
      key: key,
      alignment: Alignment.center,
      child: Text('FakeWebView($tabId)'),
    );
  }

  @override
  void dispose() {
    disposed = true;
    unawaited(_events.close());
  }
}

final class FakeBrowserEngineFactory implements BrowserEngineFactory {
  FakeBrowserEngineFactory({this.capabilities});

  final BrowserEngineCapabilities? capabilities;
  final Map<String, FakeBrowserEngine> engines = {};
  final List<FakeBrowserEngine> createdEngines = [];

  @override
  BrowserEngine createEngine(
    String tabId, {
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
  }) {
    final engine = FakeBrowserEngine(
      tabId,
      userAgent: userAgent,
      clientHints: clientHints,
      capabilities: capabilities,
    )..javaScriptEnabled = javaScriptEnabled;
    engines[tabId] = engine;
    createdEngines.add(engine);
    return engine;
  }
}

/// [ExternalLinkLauncher] double that records links and returns [outcome].
final class FakeExternalLinkLauncher implements ExternalLinkLauncher {
  ExternalLinkOutcome outcome = const ExternalLinkLaunched();
  final List<String> openedUrls = [];

  @override
  Future<ExternalLinkOutcome> open(String url) async {
    openedUrls.add(url);
    return outcome;
  }
}
