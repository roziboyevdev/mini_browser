import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/models/user_agent_client_hints.dart';

/// Builds spec-accurate `User-Agent` strings across Android browser engines.
abstract final class BrowserUserAgentGenerator {
  static const int maxCustomLength = 512;

  /// Generates a `User-Agent` matching [engine], [browserVersion],
  /// [androidVersion], and [formFactor].
  static String build({
    required ProfileBrowserEngine engine,
    required String browserVersion,
    required int androidVersion,
    required DeviceFormFactor formFactor,
    String platformOs = 'Android',
    bool freezeAndroidToken = true,
  }) {
    if (platformOs == 'iOS' && engine == ProfileBrowserEngine.webkit) {
      return 'Mozilla/5.0 (iPhone; CPU iPhone OS ${androidVersion}_0 like Mac OS X) '
          'AppleWebKit/605.1.15 (KHTML, like Gecko) '
          'Version/$browserVersion Mobile/15E148 Safari/604.1';
    }
    switch (engine) {
      case ProfileBrowserEngine.gecko:
        final osToken = freezeAndroidToken ? 10 : androidVersion;
        final deviceClass =
            formFactor == DeviceFormFactor.tablet ? 'Tablet' : 'Mobile';
        final rv = _normalizeGeckoVersion(browserVersion);
        return 'Mozilla/5.0 (Android $osToken; $deviceClass; rv:$rv) '
            'Gecko/$rv Firefox/$rv';
      case ProfileBrowserEngine.chromium:
        final major = parseMajorVersion(browserVersion) ?? 131;
        final mobileToken =
            formFactor == DeviceFormFactor.desktop ? '' : ' Mobile';
        return 'Mozilla/5.0 (Linux; Android 10; K) '
            'AppleWebKit/537.36 (KHTML, like Gecko) '
            'Chrome/$major.0.0.0$mobileToken Safari/537.36';
      case ProfileBrowserEngine.webkit:
        return 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) '
            'AppleWebKit/605.1.15 (KHTML, like Gecko) '
            'Version/$browserVersion Mobile/15E148 Safari/604.1';
    }
  }

  static String _normalizeGeckoVersion(String version) {
    final trimmed = version.trim();
    if (trimmed.contains('.')) return trimmed;
    return '$trimmed.0';
  }

  static int? parseMajorVersion(String version) {
    final match = RegExp(r'^(\d+)').firstMatch(version.trim());
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static String normalizeCustom(String input) =>
      input.trim().replaceAll(RegExp(r'\s+'), ' ');

  static String? validateCustom(String input) {
    final value = normalizeCustom(input);
    if (value.isEmpty) return 'User-Agent bo‘sh bo‘lmasligi kerak';
    if (value.length > maxCustomLength) {
      return 'User-Agent $maxCustomLength belgidan oshmasligi kerak';
    }
    if (!RegExp(r'^[\x20-\x7E]+$').hasMatch(value)) {
      return 'Faqat lotin harflari, raqam va ASCII belgilar ruxsat etiladi';
    }
    return null;
  }
}

/// Builds Chromium Client Hints (`Sec-CH-UA*`) metadata using Chromium's GREASE
/// brand list algorithm.
abstract final class AndroidChromeClientHints {
  static const String _chromiumBrand = 'Chromium';
  static const String _chromeBrand = 'Google Chrome';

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
    bool mobile = true,
  }) {
    final fullVersion = '$chromeMajor.0.0.0';
    return UserAgentClientHints(
      brands: brandList(chromeMajor),
      fullVersion: fullVersion,
      platform: 'Android',
      platformVersion: '$androidRelease.0.0',
      model: model,
      mobile: mobile,
    );
  }

  static List<UserAgentBrand> brandList(
    int chromeMajor, {
    String? fullVersion,
  }) {
    final major = '$chromeMajor';
    final browserVersion = fullVersion ?? '$major.0.0.0';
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
        fullVersion: browserVersion,
      ),
      UserAgentBrand(
        brand: _chromeBrand,
        majorVersion: major,
        fullVersion: browserVersion,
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
