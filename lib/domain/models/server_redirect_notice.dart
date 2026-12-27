import 'package:flutter/foundation.dart';

/// Tells the user that the server answered a page request with an HTTP
/// redirect to an app store instead of the page itself.
///
/// The browser follows the redirect as usual and only explains it.
@immutable
class ServerRedirectNotice {
  const ServerRedirectNotice({
    required this.originalUrl,
    required this.targetUrl,
  });

  /// Page that was requested before the server redirected.
  final Uri originalUrl;

  /// Store link the server answered with.
  final Uri targetUrl;

  static const Set<String> _storeHosts = {
    'play.google.com',
    'apps.apple.com',
    'itunes.apple.com',
    'appgallery.huawei.com',
  };

  /// Whether a redirect from [from] to [to] deserves an explanation.
  ///
  /// Ordinary redirects (http → https, sign-in, short links) are part of
  /// normal browsing and stay silent.
  static bool appliesTo({required Uri from, required Uri to}) =>
      (from.isScheme('http') || from.isScheme('https')) &&
      !isStoreLink(from) &&
      isStoreLink(to);

  /// Whether [uri] leads to an app store, on the web or in its app.
  static bool isStoreLink(Uri uri) => switch (uri.scheme) {
        'http' || 'https' => _storeHosts.contains(uri.host),
        'market' => true,
        'intent' => uri.fragment.contains('package=com.android.vending;') ||
            uri.fragment.contains('scheme=market;'),
        _ => false,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServerRedirectNotice &&
          originalUrl == other.originalUrl &&
          targetUrl == other.targetUrl;

  @override
  int get hashCode => Object.hash(originalUrl, targetUrl);
}
