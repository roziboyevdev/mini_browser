import 'dart:math';

import 'package:mini_browser/domain/models/device_profile.dart';

/// Selects random device profiles exclusively from verified catalog entries.
abstract final class RandomDeviceProfile {
  /// Picks a random profile whose [DeviceProfile.verificationStatus] is
  /// [ProfileVerificationStatus.verified].
  ///
  /// When [preferClientHints] is `true` and at least one verified profile
  /// carries Client Hints (`Sec-CH-UA*`), selection stays within that pool so
  /// Chrome-only sites also receive Client Hints on every rotation.
  ///
  /// Avoids repeating [previous] when at least two eligible profiles exist,
  /// and returns `null` when no verified profile is available.
  static DeviceProfile? nextVerified(
    List<DeviceProfile> catalog,
    Random random, {
    DeviceProfile? previous,
    bool preferClientHints = false,
  }) {
    final verified = catalog
        .where((profile) => profile.verificationStatus.isVerified)
        .toList(growable: false);
    if (verified.isEmpty) return null;

    final hinted = preferClientHints
        ? verified
            .where((profile) => profile.clientHints != null)
            .toList(growable: false)
        : const <DeviceProfile>[];
    final eligible = hinted.isNotEmpty ? hinted : verified;

    if (eligible.length == 1) return eligible.first;

    final pool = previous == null
        ? eligible
        : eligible.where((p) => p.id != previous.id).toList(growable: false);
    final candidates = pool.isEmpty ? eligible : pool;
    return candidates[random.nextInt(candidates.length)];
  }
}
