import 'package:flutter/foundation.dart';

/// A page's pending attempt to leave the browser for another app.
///
/// Nothing is launched until the user confirms it.
@immutable
class ExternalLinkRequest {
  const ExternalLinkRequest({
    required this.tabId,
    required this.url,
    this.appNotFound = false,
  });

  /// Tab whose page requested the link.
  final String tabId;

  /// Raw link exactly as the page requested it.
  final String url;

  /// Set once opening was attempted and no app could handle the link.
  final bool appNotFound;

  static final RegExp _intentPackage = RegExp(r'[#;]package=([^;]+);');

  /// Schemes a browser engine loads itself; anything else belongs to an app.
  static const Set<String> _webSchemes = {
    'http',
    'https',
    'about',
    'data',
    'blob',
    'file',
    'content',
    'javascript',
  };

  /// Whether [uri] is a link for another app (`intent:`, `market:`, `tel:` …)
  /// rather than a page the browser can show.
  static bool isExternal(Uri uri) =>
      uri.scheme.isNotEmpty && !_webSchemes.contains(uri.scheme.toLowerCase());

  /// Short description of where the link leads, for the confirmation prompt:
  /// the target package or host of an `intent:` link, otherwise the link.
  String get targetLabel {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.scheme.toLowerCase() == 'intent') {
      final package = _intentPackage.firstMatch(url)?.group(1);
      if (package != null) return package;
      if (uri.host.isNotEmpty) return uri.host;
    }
    return url;
  }

  ExternalLinkRequest copyWith({bool? appNotFound}) => ExternalLinkRequest(
        tabId: tabId,
        url: url,
        appNotFound: appNotFound ?? this.appNotFound,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExternalLinkRequest &&
          tabId == other.tabId &&
          url == other.url &&
          appNotFound == other.appNotFound;

  @override
  int get hashCode => Object.hash(tabId, url, appNotFound);
}
