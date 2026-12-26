import 'package:mini_browser/domain/enums/browser_enums.dart';

/// Contract for normalizing omnibox input into a navigable [Uri].
abstract interface class UrlResolver {
  Uri? resolve(String rawInput, {required SearchEngine searchEngine});
}

/// Resolves user omnibox input into either a direct HTTP(S) URI or a search URI.
final class SmartUrlResolver implements UrlResolver {
  const SmartUrlResolver();

  static final RegExp _schemePattern = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://');
  static final RegExp _ipPattern = RegExp(r'^\d{1,3}(\.\d{1,3}){3}(:\d+)?(/.*)?$');
  static final RegExp _localhostPattern = RegExp(r'^localhost(:\d+)?(/.*)?$', caseSensitive: false);
  static final RegExp _domainPattern = RegExp(
    r'^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+(:\d+)?(/.*)?$',
  );

  @override
  Uri? resolve(String rawInput, {required SearchEngine searchEngine}) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    if (_schemePattern.hasMatch(trimmed)) {
      final parsed = Uri.tryParse(trimmed);
      if (parsed != null &&
          (parsed.scheme == 'http' || parsed.scheme == 'https') &&
          parsed.host.isNotEmpty) {
        return parsed;
      }
      return searchEngine.buildSearchUri(trimmed);
    }

    final hasWhitespace = trimmed.contains(RegExp(r'\s'));
    if (!hasWhitespace && (_localhostPattern.hasMatch(trimmed) || _ipPattern.hasMatch(trimmed))) {
      return Uri.tryParse('http://$trimmed');
    }

    if (!hasWhitespace && _domainPattern.hasMatch(trimmed)) {
      return Uri.tryParse('https://$trimmed');
    }

    return searchEngine.buildSearchUri(trimmed);
  }
}
