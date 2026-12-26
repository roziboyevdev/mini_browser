import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/abstractions/external_link_launcher.dart';

/// Dart side of `ExternalLinkChannel.kt`.
///
/// Reports navigations to non-web schemes from Android WebViews and, once the
/// user agrees, asks Android to open them in the owning app.
final class AndroidExternalLinkBridge implements ExternalLinkLauncher {
  AndroidExternalLinkBridge._();

  static final AndroidExternalLinkBridge instance =
      AndroidExternalLinkBridge._();

  static const MethodChannel _channel =
      MethodChannel('mini_browser/external_links');

  final Map<int, ValueChanged<String>> _listeners = {};
  bool _listening = false;

  /// Starts reporting external links of the WebView [webViewId].
  Future<void> intercept(
    int webViewId,
    ValueChanged<String> onExternalLink,
  ) async {
    _listeners[webViewId] = onExternalLink;
    if (!_listening) {
      _listening = true;
      _channel.setMethodCallHandler(_handleNativeCall);
    }
    try {
      await _channel.invokeMethod<bool>('intercept', {'webViewId': webViewId});
    } on PlatformException {
      // WebView already gone; such links keep ending in an error page.
    } on MissingPluginException {
      // Host without the bridge; such links keep ending in an error page.
    }
  }

  void release(int webViewId) => _listeners.remove(webViewId);

  Future<Object?> _handleNativeCall(MethodCall call) async {
    if (call.method != 'onExternalLink') return null;
    final arguments = call.arguments;
    if (arguments is! Map) return null;
    final webViewId = arguments['webViewId'];
    final url = arguments['url'];
    if (webViewId is int && url is String) {
      _listeners[webViewId]?.call(url);
    }
    return null;
  }

  @override
  Future<ExternalLinkOutcome> open(String url) async {
    try {
      final result = await _channel
          .invokeMapMethod<String, Object?>('open', {'url': url});
      return parseOutcome(result);
    } on PlatformException {
      return const ExternalLinkNotFound();
    } on MissingPluginException {
      return const ExternalLinkNotFound();
    }
  }

  /// Decodes the native `open` reply; anything unexpected means "not found".
  @visibleForTesting
  static ExternalLinkOutcome parseOutcome(Map<String, Object?>? result) {
    switch (result?['outcome']) {
      case 'launched':
        return const ExternalLinkLaunched();
      case 'fallback':
        final fallbackUrl = result?['fallbackUrl'];
        final uri = fallbackUrl is String ? Uri.tryParse(fallbackUrl) : null;
        if (uri != null &&
            (uri.scheme == 'http' || uri.scheme == 'https') &&
            uri.host.isNotEmpty) {
          return ExternalLinkFallback(uri);
        }
    }
    return const ExternalLinkNotFound();
  }
}
