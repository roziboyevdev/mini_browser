import 'package:flutter/widgets.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/browser_engine_capabilities.dart';
import 'package:mini_browser/domain/models/user_agent_client_hints.dart';

export 'package:mini_browser/domain/models/browser_engine_capabilities.dart';

/// Abstraction over a web rendering engine (Gecko, WebKit, test double).
abstract interface class BrowserEngine {
  /// Capabilities exposed by the underlying native engine.
  BrowserEngineCapabilities get capabilities;

  /// Stream of normalized navigation lifecycle events for the bound tab.
  Stream<BrowserNavigationEvent> get events;

  /// Navigates the underlying web surface to [uri].
  Future<void> loadUrl(Uri uri);

  /// Navigates one step back in the engine's session history.
  Future<void> goBack();

  /// Navigates one step forward in the engine's session history.
  Future<void> goForward();

  /// Reloads the current page within the existing session.
  Future<void> reload();

  /// Stops any active page load.
  Future<void> stopLoading();

  /// Updates JavaScript execution availability on this engine.
  Future<void> setJavaScriptEnabled(bool enabled);

  /// Overrides the `User-Agent` header and `navigator.userAgent`, or `null`
  /// to restore the engine default.
  Future<void> setUserAgent(String? userAgent);

  /// Overrides Client Hints (`Sec-CH-UA*`) when supported by the engine.
  Future<void> setUserAgentClientHints(UserAgentClientHints? clientHints);

  /// Reads the effective `User-Agent` currently reported by the live engine.
  Future<String?> getUserAgent();

  /// Clears HTTP caches without destroying cookies or session storage.
  Future<void> clearCache();

  /// Closes the current native session and creates a fresh one with updated
  /// settings, keeping the platform view attached.
  Future<void> recreateSession({
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
    bool clearCache = true,
    bool clearAllData = false,
  });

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
    String? userAgent,
    UserAgentClientHints? clientHints,
  });
}
