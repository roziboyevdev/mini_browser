import 'dart:math';

import 'package:mini_browser/domain/enums/device_profile_enums.dart';
import 'package:mini_browser/domain/models/device_profile.dart';

/// Picks a device profile at random from the built-in presets.
///
/// Only combinations a real handset could report are produced: a named
/// device, an Android release it shipped with or was updated to, and a preset
/// Chrome milestone that existed once that Android release was out. No
/// version numbers are invented.
abstract final class RandomDeviceProfile {
  /// Id shared by every generated profile; they are never saved to the library.
  static const String id = 'random';

  /// Named handsets only: the generic profile has no real hardware model.
  static final List<AndroidDevice> devices = List.unmodifiable(
    AndroidDevice.values.where((device) => device != AndroidDevice.generic),
  );

  /// Android releases [device] can run: its launch release and newer.
  static List<AndroidOsVersion> androidVersionsFor(AndroidDevice device) => [
        for (final version in AndroidOsVersion.values)
          if (version.release >= device.launchAndroid) version,
      ];

  /// Preset Chrome milestones plausible on [version]: a phone on Android 15
  /// (autumn 2024) or 16 (mid 2025) was never left with an older Chrome.
  static List<int> chromeMajorsFor(AndroidOsVersion version) {
    final oldest = switch (version) {
      AndroidOsVersion.android16 => 137,
      AndroidOsVersion.android15 => 130,
      _ => ChromeMilestones.presets.first,
    };
    return [
      for (final major in ChromeMilestones.presets)
        if (major >= oldest) major,
    ];
  }

  /// A random profile whose `User-Agent` differs from [previous]'s, so two
  /// visits in a row never look like the same device.
  static DeviceProfile next(Random random, {DeviceProfile? previous}) {
    DeviceProfile pick() {
      final device = devices[random.nextInt(devices.length)];
      final androidVersions = androidVersionsFor(device);
      final androidVersion =
          androidVersions[random.nextInt(androidVersions.length)];
      final chromeMajors = chromeMajorsFor(androidVersion);
      return DeviceProfile(
        id: id,
        name: '',
        device: device,
        androidVersion: androidVersion,
        chromeMajor: chromeMajors[random.nextInt(chromeMajors.length)],
      );
    }

    var profile = pick();
    for (var attempt = 0;
        attempt < 20 && profile.userAgent == previous?.userAgent;
        attempt++) {
      profile = pick();
    }
    return profile;
  }
}
