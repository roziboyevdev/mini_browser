import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/abstractions/external_link_launcher.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/user_agent_client_hints.dart';

/// Test double implementing [BrowserEngine] without platform WebView channels.
final class FakeBrowserEngine implements BrowserEngine {
  FakeBrowserEngine(this.tabId);

  final String tabId;
  final StreamController<BrowserNavigationEvent> _events =
      StreamController<BrowserNavigationEvent>.broadcast();

  /// System default reported while no override is set.
  static const String defaultUserAgent = 'FakeEngine/1.0 (default)';

  final List<Uri> loadedUris = [];

  /// `User-Agent` in effect for each load, in the same order as [loadedUris].
  final List<String> requestUserAgents = [];
  bool javaScriptEnabled = true;
  String? userAgentOverride;
  UserAgentClientHints? clientHintsOverride;
  int clearCount = 0;
  bool disposed = false;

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
    requestUserAgents.add(userAgentOverride ?? defaultUserAgent);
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
    userAgentOverride = userAgent;
  }

  @override
  Future<void> setUserAgentClientHints(
    UserAgentClientHints? clientHints,
  ) async {
    clientHintsOverride = clientHints;
  }

  @override
  Future<String?> getUserAgent() async => userAgentOverride ?? defaultUserAgent;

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
  final Map<String, FakeBrowserEngine> engines = {};

  @override
  BrowserEngine createEngine(
    String tabId, {
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
  }) {
    final engine = FakeBrowserEngine(tabId)
      ..javaScriptEnabled = javaScriptEnabled
      ..userAgentOverride = userAgent
      ..clientHintsOverride = clientHints;
    engines[tabId] = engine;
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
