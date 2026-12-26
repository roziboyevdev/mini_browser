import 'package:mini_browser/domain/models/user_agent_client_hints.dart';

/// Builds and validates `User-Agent` strings in the Chrome for Android format.
abstract final class AndroidChromeUserAgent {
  /// Longest custom `User-Agent` accepted from manual input.
  static const int maxCustomLength = 512;

  /// Generates the UA Chrome for Android sends for the given device data:
  ///
  /// `Mozilla/5.0 (Linux; Android 15; SM-S928B) AppleWebKit/537.36 (KHTML, like
  /// Gecko) Chrome/131.0.0.0 Mobile Safari/537.36`
  ///
  /// The WebKit/Safari tokens are frozen at `537.36` and the Chrome version is
  /// always reported as `<major>.0.0.0`, exactly as real Chrome does.
  static String build({
    required String modelCode,
    required int androidRelease,
    required int chromeMajor,
  }) {
    return 'Mozilla/5.0 (Linux; Android $androidRelease; $modelCode) '
        'AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/$chromeMajor.0.0.0 Mobile Safari/537.36';
  }

  /// Trims [input] and collapses whitespace so it is safe as a header value.
  static String normalizeCustom(String input) =>
      input.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Returns a user-facing error for an unusable custom UA, or `null` if valid.
  static String? validateCustom(String input) {
    final value = normalizeCustom(input);
    if (value.isEmpty) return 'User-Agent bo‘sh bo‘lmasligi kerak';
    if (value.length > maxCustomLength) {
      return 'User-Agent $maxCustomLength belgidan oshmasligi kerak';
    }
    // HTTP header values may only carry printable ASCII.
    if (!RegExp(r'^[\x20-\x7E]+$').hasMatch(value)) {
      return 'Faqat lotin harflari, raqam va ASCII belgilar ruxsat etiladi';
    }
    return null;
  }
}

/// Builds the User-Agent Client Hints Chrome for Android sends alongside its
/// `User-Agent`, so `Sec-CH-UA*` and `navigator.userAgentData` agree with it.
abstract final class AndroidChromeClientHints {
  static const String _chromiumBrand = 'Chromium';
  static const String _chromeBrand = 'Google Chrome';

  // Constants of Chromium's brand "GREASE" algorithm (user_agent_utils.cc).
  static const List<String> _greaseChars = [
    ' ', '(', ':', '-', '.', '/', ')', ';', '=', '?', '_', //
  ];
  static const List<String> _greaseVersions = ['8', '99', '24'];
  static const List<List<int>> _brandOrders = [
    [0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0], //
  ];

  static UserAgentClientHints build({
    required String model,
    required int androidRelease,
    required int chromeMajor,
  }) {
    // Mirrors the reduced `User-Agent`: only the major version is real data.
    final fullVersion = '$chromeMajor.0.0.0';
    return UserAgentClientHints(
      brands: brandList(chromeMajor),
      fullVersion: fullVersion,
      platform: 'Android',
      platformVersion: '$androidRelease.0.0',
      model: model,
      mobile: true,
    );
  }

  /// Reproduces Chrome's brand list for [chromeMajor]. Chrome derives both
  /// the placeholder ("GREASE") brand and the list order from the major
  /// version, e.g. Chrome 130 sends
  /// `"Chromium";v="130", "Google Chrome";v="130", "Not?A_Brand";v="99"`.
  static List<UserAgentBrand> brandList(int chromeMajor) {
    final major = '$chromeMajor';
    final greaseBrand = 'Not'
        '${_greaseChars[chromeMajor % _greaseChars.length]}A'
        '${_greaseChars[(chromeMajor + 1) % _greaseChars.length]}Brand';
    final greaseMajor = _greaseVersions[chromeMajor % _greaseVersions.length];

    final entries = [
      UserAgentBrand(
        brand: greaseBrand,
        majorVersion: greaseMajor,
        fullVersion: '$greaseMajor.0.0.0',
      ),
      UserAgentBrand(
        brand: _chromiumBrand,
        majorVersion: major,
        fullVersion: '$major.0.0.0',
      ),
      UserAgentBrand(
        brand: _chromeBrand,
        majorVersion: major,
        fullVersion: '$major.0.0.0',
      ),
    ];
    final order = _brandOrders[chromeMajor % _brandOrders.length];
    final ordered = List<UserAgentBrand?>.filled(entries.length, null);
    for (var i = 0; i < entries.length; i++) {
      ordered[order[i]] = entries[i];
    }
    return List.unmodifiable(ordered.cast<UserAgentBrand>());
  }
}
