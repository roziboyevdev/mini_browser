import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mini_browser/data/platform/gecko_bridge.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/user_agent_client_hints.dart';

/// [BrowserEngine] rendering pages with GeckoView bundled inside the app
/// (Android System WebView is never used, so `X-Requested-With` is never sent).
///
/// Supports per-session `User-Agent` overrides via `GeckoSessionSettings`
/// and Chrome Client Hints (`Sec-CH-UA*` + `navigator.userAgentData`) via the
/// built-in `gecko_profile_ext` WebExtension.
final class GeckoBrowserEngine implements BrowserEngine {
  GeckoBrowserEngine({
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
  })  : _userAgent = userAgent,
        _clientHints = clientHints {
    _id = GeckoBridge.instance.createTab(
      javaScriptEnabled: javaScriptEnabled,
      userAgent: userAgent,
      profilePayload: _buildProfilePayload(userAgent, clientHints),
      onEvent: (event) => _translator.translate(event).forEach(_emit),
    );
  }

  static const BrowserEngineCapabilities geckoCapabilities =
      BrowserEngineCapabilities.geckoAndroid;

  late final int _id;
  String? _userAgent;
  UserAgentClientHints? _clientHints;
  final GeckoEventTranslator _translator = GeckoEventTranslator();
  final StreamController<BrowserNavigationEvent> _eventController =
      StreamController<BrowserNavigationEvent>.broadcast();

  static Map<String, Object?>? _buildProfilePayload(
    String? userAgent,
    UserAgentClientHints? clientHints,
  ) {
    if (userAgent == null && clientHints == null) return null;
    final isChromium = clientHints != null;
    return {
      'userAgent': userAgent,
      if (isChromium) 'vendor': 'Google Inc.',
      'platform': 'Linux armv81',
      if (clientHints != null) 'clientHints': clientHints.toJson(),
    };
  }

  void _emit(BrowserNavigationEvent event) {
    if (!_eventController.isClosed) _eventController.add(event);
  }

  Future<T?> _call<T>(
    String method, [
    Map<String, Object?> arguments = const {},
  ]) =>
      GeckoBridge.instance.call<T>(_id, method, arguments);

  @override
  BrowserEngineCapabilities get capabilities => geckoCapabilities;

  @override
  Stream<BrowserNavigationEvent> get events => _eventController.stream;

  @override
  Future<void> loadUrl(Uri uri) => _call('load', {'url': uri.toString()});

  @override
  Future<void> goBack() => _call('goBack');

  @override
  Future<void> goForward() => _call('goForward');

  @override
  Future<void> reload() => _call('reload');

  @override
  Future<void> stopLoading() => _call('stop');

  @override
  Future<void> setJavaScriptEnabled(bool enabled) =>
      _call('setJavaScriptEnabled', {'enabled': enabled});

  @override
  Future<void> setUserAgent(String? userAgent) async {
    _userAgent = userAgent;
    await _call<void>('setUserAgent', {'userAgent': userAgent});
    await _call<void>('setProfilePayload', {
      'profilePayload': _buildProfilePayload(_userAgent, _clientHints),
    });
  }

  @override
  Future<void> setUserAgentClientHints(
    UserAgentClientHints? clientHints,
  ) async {
    _clientHints = clientHints;
    await _call<void>('setProfilePayload', {
      'profilePayload': _buildProfilePayload(_userAgent, _clientHints),
    });
  }

  @override
  Future<String?> getUserAgent() => _call<String>('getUserAgent');

  @override
  Future<void> clearCache() => _call('clearCache');

  @override
  Future<void> recreateSession({
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
    bool clearCache = true,
    bool clearAllData = false,
  }) {
    _userAgent = userAgent;
    _clientHints = clientHints;
    _translator.reset();
    return _call('recreateSession', {
      'javaScriptEnabled': javaScriptEnabled,
      'userAgent': userAgent,
      'profilePayload': _buildProfilePayload(userAgent, clientHints),
      'clearCache': clearCache,
      'clearAllData': clearAllData,
    });
  }

  @override
  Future<void> clearBrowsingData() => _call('clearBrowsingData');

  @override
  Widget buildView({Key? key}) {
    return AndroidView(
      key: key,
      viewType: GeckoBridge.viewType,
      creationParams: _id,
      creationParamsCodec: const StandardMessageCodec(),
      gestureRecognizers: const {
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
    );
  }

  @override
  void dispose() {
    unawaited(_eventController.close());
    GeckoBridge.instance.closeTab(_id);
  }
}

/// Turns raw events of `GeckoTab.kt` into [BrowserNavigationEvent]s.
@visibleForTesting
final class GeckoEventTranslator {
  Uri? _requested;
  Uri? _current;
  String? _title;
  bool _loading = false;
  bool _canGoBack = false;
  bool _canGoForward = false;

  void reset() {
    _requested = null;
    _current = null;
    _title = null;
    _loading = false;
    _canGoBack = false;
    _canGoForward = false;
  }

  static const Map<String, String> _errorMessages = {
    'offline': 'Internetga ulanish yo‘q.',
    'unknownHost': 'Bunday sayt topilmadi. Manzilni tekshiring.',
    'timeout': 'Sayt juda uzoq javob bermadi.',
    'refused': 'Sayt ulanishni rad etdi.',
    'interrupted': 'Ulanish uzilib qoldi.',
    'redirectLoop': 'Sayt cheksiz qayta yo‘naltiryapti.',
    'badAddress': 'Manzil noto‘g‘ri yozilgan.',
    'insecure': 'Sayt bilan xavfsiz ulanish o‘rnatib bo‘lmadi.',
    'dangerous': 'Bu sayt xavfli deb belgilangan.',
    'crashed': 'Sahifa to‘xtab qoldi.',
  };

  List<BrowserNavigationEvent> translate(Map<Object?, Object?> event) {
    switch (event) {
      case {'type': 'pageStart', 'url': final String url}:
        final uri = Uri.tryParse(url);
        if (uri == null) return const [];
        _requested = uri;
        _title = null;
        _loading = true;
        return [PageStartedEvent(uri)];

      case {'type': 'location', 'url': final String url}:
        final uri = Uri.tryParse(url);
        if (uri == null) return const [];
        final requested = _requested;
        _requested = null;
        _current = uri;
        return [
          if (requested != null && requested != uri)
            ServerRedirectEvent(from: requested, to: uri),
          UrlChangedEvent(uri),
        ];

      case {'type': 'progress', 'value': final int value}:
        return [if (_loading) ProgressChangedEvent(value)];

      case {'type': 'title', 'value': final String? value}:
        _title = value;
        return [if (value != null) TitleChangedEvent(value)];

      case {'type': 'pageStop', 'success': final bool success}:
        final current = _current;
        if (!_loading) return const [];
        _loading = false;
        _requested = null;
        return [
          if (success && current != null)
            PageFinishedEvent(url: current, title: _title)
          else
            const ProgressChangedEvent(100),
        ];

      case {'type': 'error', 'reason': final String reason}:
        _loading = false;
        _requested = null;
        return [
          NavigationErrorEvent(
            _errorMessages[reason] ?? 'Sahifani yuklab bo‘lmadi.',
          ),
        ];

      case {
          'type': 'externalLink',
          'url': final String url,
          'isRedirect': final bool isRedirect,
        }:
        final requested = _requested;
        _requested = null;
        _loading = false;
        final target = Uri.tryParse(url);
        return [
          if (isRedirect && requested != null && target != null)
            ServerRedirectEvent(from: requested, to: target),
          ExternalLinkRequestedEvent(url, pageUrl: _current),
        ];

      case {'type': 'canGoBack', 'value': final bool value}:
        _canGoBack = value;
        return [_history];

      case {'type': 'canGoForward', 'value': final bool value}:
        _canGoForward = value;
        return [_history];
    }
    return const [];
  }

  NavigationHistoryStateEvent get _history => NavigationHistoryStateEvent(
        canGoBack: _canGoBack,
        canGoForward: _canGoForward,
      );
}

/// Factory creating a [GeckoBrowserEngine] for each browser tab.
final class GeckoBrowserEngineFactory implements BrowserEngineFactory {
  const GeckoBrowserEngineFactory();

  @override
  BrowserEngine createEngine(
    String tabId, {
    required bool javaScriptEnabled,
    String? userAgent,
    UserAgentClientHints? clientHints,
  }) =>
      GeckoBrowserEngine(
        javaScriptEnabled: javaScriptEnabled,
        userAgent: userAgent,
        clientHints: clientHints,
      );
}
