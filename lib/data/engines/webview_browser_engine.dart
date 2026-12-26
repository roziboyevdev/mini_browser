import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mini_browser/data/platform/android_external_link_bridge.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/external_link_request.dart';
import 'package:mini_browser/domain/models/user_agent_client_hints.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// [BrowserEngine] implementation backed by `webview_flutter`.
final class WebViewFlutterEngine implements BrowserEngine {
  WebViewFlutterEngine({
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
  }) : _controller = WebViewController() {
    _configureController(javaScriptEnabled: javaScriptEnabled);
    // Applied before the first navigation so every request carries them.
    if (userAgent != null) {
      unawaited(_controller.setUserAgent(userAgent));
    }
    if (clientHints != null) {
      unawaited(setUserAgentClientHints(clientHints));
    }
    _interceptExternalLinks();
  }

  /// Native WebView identifier while external links are being intercepted.
  int? _interceptedWebViewId;

  /// Must run after the navigation delegate is set: the native side wraps the
  /// WebView client installed by it.
  void _interceptExternalLinks() {
    final platform = _controller.platform;
    if (platform is! AndroidWebViewController) return;
    final webViewId = platform.webViewIdentifier;
    _interceptedWebViewId = webViewId;
    unawaited(
      AndroidExternalLinkBridge.instance.intercept(
        webViewId,
        (url) => unawaited(_emitExternalLink(url)),
      ),
    );
  }

  Future<void> _emitExternalLink(String url) async {
    Uri? pageUrl;
    try {
      final current = await _controller.currentUrl();
      pageUrl = current == null ? null : Uri.tryParse(current);
    } catch (_) {
      pageUrl = null;
    }
    if (pageUrl != null && ExternalLinkRequest.isExternal(pageUrl)) {
      pageUrl = null;
    }
    _emit(ExternalLinkRequestedEvent(url, pageUrl: pageUrl));
  }

  /// Native bridge (see `WebViewIdentityChannel.kt`) for WebView settings the
  /// `webview_flutter` API does not expose.
  static const MethodChannel _identityChannel =
      MethodChannel('mini_browser/webview_identity');

  final WebViewController _controller;
  final StreamController<BrowserNavigationEvent> _eventController =
      StreamController<BrowserNavigationEvent>.broadcast();
  bool _disposed = false;

  /// Set while the last main-frame load ended in a cancelled app link.
  bool _loadCancelled = false;

  void _configureController({required bool javaScriptEnabled}) {
    _controller
      ..setJavaScriptMode(
        javaScriptEnabled
            ? JavaScriptMode.unrestricted
            : JavaScriptMode.disabled,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            // After a cancelled app link the WebView still reports stale
            // progress of the load that will never finish.
            if (_loadCancelled && progress < 100) return;
            _emit(ProgressChangedEvent(progress));
          },
          onPageStarted: (String url) {
            final uri = Uri.tryParse(url);
            // The WebView also reports cancelled app links as pages.
            if (uri != null && !ExternalLinkRequest.isExternal(uri)) {
              _loadCancelled = false;
              _emit(PageStartedEvent(uri));
            }
            unawaited(_publishHistoryState());
          },
          onPageFinished: (String url) {
            final uri = Uri.tryParse(url);
            if (uri != null && ExternalLinkRequest.isExternal(uri)) {
              // A cancelled app link: no page finished, but loading is over.
              _loadCancelled = true;
              _emit(const ProgressChangedEvent(100));
            } else if (uri != null) {
              unawaited(_emitPageFinished(uri));
            }
            unawaited(_publishHistoryState());
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame ?? true) {
              _emit(NavigationErrorEvent(error.description));
            }
          },
        ),
      );
  }

  Future<void> _emitPageFinished(Uri uri) async {
    String? title;
    try {
      title = await _controller.getTitle();
    } catch (_) {
      title = null;
    }
    _emit(PageFinishedEvent(url: uri, title: title));
  }

  Future<void> _publishHistoryState() async {
    try {
      final canGoBack = await _controller.canGoBack();
      final canGoForward = await _controller.canGoForward();
      _emit(
        NavigationHistoryStateEvent(
          canGoBack: canGoBack,
          canGoForward: canGoForward,
        ),
      );
    } catch (_) {
      // Ignore transient platform channel errors during disposal.
    }
  }

  void _emit(BrowserNavigationEvent event) {
    if (!_disposed && !_eventController.isClosed) {
      _eventController.add(event);
    }
  }

  @override
  Stream<BrowserNavigationEvent> get events => _eventController.stream;

  @override
  Future<void> loadUrl(Uri uri) => _controller.loadRequest(uri);

  @override
  Future<void> goBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      await _publishHistoryState();
    }
  }

  @override
  Future<void> goForward() async {
    if (await _controller.canGoForward()) {
      await _controller.goForward();
      await _publishHistoryState();
    }
  }

  @override
  Future<void> reload() => _controller.reload();

  @override
  Future<void> stopLoading() => _controller.runJavaScript('window.stop();');

  @override
  Future<void> setJavaScriptEnabled(bool enabled) {
    return _controller.setJavaScriptMode(
      enabled ? JavaScriptMode.unrestricted : JavaScriptMode.disabled,
    );
  }

  @override
  Future<void> setUserAgent(String? userAgent) =>
      _controller.setUserAgent(userAgent);

  @override
  Future<void> setUserAgentClientHints(
    UserAgentClientHints? clientHints,
  ) async {
    final platform = _controller.platform;
    if (platform is! AndroidWebViewController) return;
    try {
      await _identityChannel.invokeMethod<bool>('setUserAgentMetadata', {
        'webViewId': platform.webViewIdentifier,
        'metadata': clientHints?.toMap(),
      });
    } on PlatformException {
      // The WebView is gone or rejected the data; it keeps its own hints.
    } on MissingPluginException {
      // Host activity without the bridge; the WebView keeps its own hints.
    }
  }

  @override
  Future<String?> getUserAgent() => _controller.getUserAgent();

  @override
  Future<void> clearBrowsingData() async {
    await WebViewCookieManager().clearCookies();
    await _controller.clearCache();
    await _controller.clearLocalStorage();
  }

  @override
  Widget buildView({Key? key}) {
    return WebViewWidget(key: key, controller: _controller);
  }

  @override
  void dispose() {
    _disposed = true;
    final webViewId = _interceptedWebViewId;
    if (webViewId != null) {
      AndroidExternalLinkBridge.instance.release(webViewId);
    }
    unawaited(_eventController.close());
  }
}

/// Factory creating [WebViewFlutterEngine] instances for each browser tab.
final class WebViewFlutterEngineFactory implements BrowserEngineFactory {
  const WebViewFlutterEngineFactory();

  @override
  BrowserEngine createEngine(
    String tabId, {
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
  }) {
    return WebViewFlutterEngine(
      javaScriptEnabled: javaScriptEnabled,
      userAgent: userAgent,
      clientHints: clientHints,
    );
  }
}
