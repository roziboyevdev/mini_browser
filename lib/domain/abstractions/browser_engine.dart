import 'package:flutter/widgets.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';

/// Abstraction over a web rendering engine (WebView, test double, etc.).
abstract interface class BrowserEngine {
  /// Stream of normalized navigation lifecycle events for the bound tab.
  Stream<BrowserNavigationEvent> get events;

  /// Navigates the underlying web surface to [uri].
  Future<void> loadUrl(Uri uri);

  /// Navigates one step back in the engine's session history.
  Future<void> goBack();

  /// Navigates one step forward in the engine's session history.
  Future<void> goForward();

  /// Reloads the current page.
  Future<void> reload();

  /// Stops any active page load.
  Future<void> stopLoading();

  /// Updates JavaScript execution availability on this engine.
  Future<void> setJavaScriptEnabled(bool enabled);

  /// Clears stored cookies, cache, and local web storage.
  Future<void> clearBrowsingData();

  /// Builds the renderable Flutter widget for this browser engine.
  Widget buildView({Key? key});

  /// Releases resources held by this engine instance.
  void dispose();
}

/// Factory abstraction responsible for instantiating per-tab [BrowserEngine]s.
abstract interface class BrowserEngineFactory {
  BrowserEngine createEngine(
    String tabId, {
    required bool javaScriptEnabled,
  });
}
