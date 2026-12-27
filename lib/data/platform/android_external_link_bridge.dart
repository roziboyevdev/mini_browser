import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/abstractions/external_link_launcher.dart';

/// Dart side of `ExternalLinkChannel.kt`.
///
/// Asks Android to open links to non-web schemes in the owning app, once the
/// user agreed to it.
final class AndroidExternalLinkBridge implements ExternalLinkLauncher {
  AndroidExternalLinkBridge._();

  static final AndroidExternalLinkBridge instance =
      AndroidExternalLinkBridge._();

  static const MethodChannel _channel =
      MethodChannel('mini_browser/external_links');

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
