import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// [BrowserEngine] implementation backed by `webview_flutter`.
final class WebViewFlutterEngine implements BrowserEngine {
  WebViewFlutterEngine({required bool javaScriptEnabled})
      : _controller = WebViewController() {
    _configureController(javaScriptEnabled: javaScriptEnabled);
  }

  final WebViewController _controller;
  final StreamController<BrowserNavigationEvent> _eventController =
      StreamController<BrowserNavigationEvent>.broadcast();
  bool _disposed = false;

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
            _emit(ProgressChangedEvent(progress));
          },
          onPageStarted: (String url) {
            final uri = Uri.tryParse(url);
            if (uri != null) {
              _emit(PageStartedEvent(uri));
            }
            unawaited(_publishHistoryState());
          },
          onPageFinished: (String url) {
            final uri = Uri.tryParse(url);
            if (uri != null) {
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
  }) {
    return WebViewFlutterEngine(javaScriptEnabled: javaScriptEnabled);
  }
}
