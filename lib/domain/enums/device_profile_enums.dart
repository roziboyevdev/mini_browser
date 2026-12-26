/// Android handsets offered as device profile presets.
///
/// [modelCode] is the exact token real Chrome for Android places in the
/// `User-Agent` product comment (`Build.MODEL` of the retail device), and
/// [launchAndroid] is the Android release the device first shipped with.
enum AndroidDevice {
  galaxyS24('Samsung Galaxy S24', 'SM-S921B', 14),
  galaxyS24Ultra('Samsung Galaxy S24 Ultra', 'SM-S928B', 14),
  galaxyS25('Samsung Galaxy S25', 'SM-S931B', 15),
  galaxyS25Ultra('Samsung Galaxy S25 Ultra', 'SM-S938B', 15),
  galaxyA55('Samsung Galaxy A55', 'SM-A556B', 14),
  pixel8('Google Pixel 8', 'Pixel 8', 14),
  pixel9('Google Pixel 9', 'Pixel 9', 14),
  xiaomi14('Xiaomi 14', '23127PN0CG', 14),
  redmiNote13Pro('Redmi Note 13 Pro 5G', '2312DRA50G', 13),
  onePlus12('OnePlus 12', 'CPH2581', 14),

  /// `K` is the fixed model token Chrome itself sends in its reduced UA.
  generic('Generic Android Device', 'K', 11);

  const AndroidDevice(this.displayName, this.modelCode, this.launchAndroid);

  final String displayName;
  final String modelCode;
  final int launchAndroid;

  /// Model reported through Client Hints, which carry the real hardware
  /// model; the generic profile has none, so it reports an empty value.
  String get hardwareModel => this == AndroidDevice.generic ? '' : modelCode;

  /// Resolves a persisted enum [name], falling back to [generic].
  static AndroidDevice fromName(String? name) {
    for (final device in values) {
      if (device.name == name) return device;
    }
    return AndroidDevice.generic;
  }
}

/// Android OS releases selectable for a device profile.
enum AndroidOsVersion {
  android11(11),
  android12(12),
  android13(13),
  android14(14),
  android15(15),
  android16(16);

  const AndroidOsVersion(this.release);

  /// Major release number as it appears in the `User-Agent` string.
  final int release;

  String get label => 'Android $release';

  /// Resolves a persisted [release] number, falling back to [android14].
  static AndroidOsVersion fromRelease(int? release) {
    for (final version in values) {
      if (version.release == release) return version;
    }
    return AndroidOsVersion.android14;
  }
}

/// Chrome stable milestones offered as one-tap presets.
///
/// Every entry is a milestone that was actually released; other versions are
/// only ever entered manually by the user and are never generated.
abstract final class ChromeMilestones {
  static const List<int> presets = [120, 125, 130, 135, 140];

  /// Oldest major accepted for manual entry: Chrome 101 is the first release
  /// that reports its version as `<major>.0.0.0` in the `User-Agent`.
  static const int minMajor = 101;

  /// Upper bound that only guards against malformed (non 3-digit) input.
  static const int maxMajor = 999;

  static bool isValidMajor(int major) =>
      major >= minMajor && major <= maxMajor;

  /// Parses manual input such as `131` or `131.0.0.0` into a major version.
  static int? parseMajor(String input) {
    final match = RegExp(r'^(\d{3})(?:\.0\.0\.0)?$').firstMatch(input.trim());
    if (match == null) return null;
    final major = int.parse(match.group(1)!);
    return isValidMajor(major) ? major : null;
  }
}
