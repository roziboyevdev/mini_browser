import 'package:flutter/foundation.dart';
import 'package:mini_browser/domain/enums/device_profile_enums.dart';
import 'package:mini_browser/domain/models/user_agent_client_hints.dart';
import 'package:mini_browser/domain/services/user_agent_generator.dart';

/// Immutable Android device identity used to derive the browser `User-Agent`.
@immutable
class DeviceProfile {
  const DeviceProfile({
    required this.id,
    required this.name,
    required this.device,
    required this.androidVersion,
    required this.chromeMajor,
    this.customUserAgent,
  });

  /// Starting point shown in the editor before the user changes anything.
  static const DeviceProfile initialDraft = DeviceProfile(
    id: 'draft',
    name: '',
    device: AndroidDevice.galaxyS24,
    androidVersion: AndroidOsVersion.android14,
    chromeMajor: 140,
  );

  final String id;
  final String name;
  final AndroidDevice device;
  final AndroidOsVersion androidVersion;
  final int chromeMajor;

  /// Manually entered UA overriding the generated one when non-null.
  final String? customUserAgent;

  bool get hasCustomUserAgent =>
      customUserAgent != null && customUserAgent!.isNotEmpty;

  /// UA generated purely from device, Android, and Chrome selections.
  String get generatedUserAgent => AndroidChromeUserAgent.build(
        modelCode: device.modelCode,
        androidRelease: androidVersion.release,
        chromeMajor: chromeMajor,
      );

  /// UA actually applied to the web engine for this profile.
  String get userAgent =>
      hasCustomUserAgent ? customUserAgent! : generatedUserAgent;

  /// Client Hints consistent with [userAgent].
  ///
  /// `null` for a custom `User-Agent`: its browser brand and versions are
  /// unknown, so the engine keeps its own hints rather than guessing.
  UserAgentClientHints? get clientHints => hasCustomUserAgent
      ? null
      : AndroidChromeClientHints.build(
          model: device.hardwareModel,
          androidRelease: androidVersion.release,
          chromeMajor: chromeMajor,
        );

  /// Whether the selected Android release predates the device's launch OS.
  bool get isAndroidOlderThanLaunch =>
      androidVersion.release < device.launchAndroid;

  /// Short human-readable summary such as `Galaxy S24 · Android 14 · Chrome 140`.
  String get summary {
    if (hasCustomUserAgent) return 'Maxsus User-Agent';
    return '${device.displayName} · ${androidVersion.label} · '
        'Chrome $chromeMajor';
  }

  String get displayName => name.trim().isNotEmpty ? name.trim() : summary;

  DeviceProfile copyWith({
    String? id,
    String? name,
    AndroidDevice? device,
    AndroidOsVersion? androidVersion,
    int? chromeMajor,
    String? customUserAgent,
    bool clearCustomUserAgent = false,
  }) {
    return DeviceProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      device: device ?? this.device,
      androidVersion: androidVersion ?? this.androidVersion,
      chromeMajor: chromeMajor ?? this.chromeMajor,
      customUserAgent: clearCustomUserAgent
          ? null
          : (customUserAgent ?? this.customUserAgent),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'device': device.name,
        'android': androidVersion.release,
        'chrome': chromeMajor,
        'customUserAgent': customUserAgent,
      };

  /// Restores a profile from [json], returning `null` for unusable data.
  static DeviceProfile? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final chrome = json['chrome'];
    if (id is! String || id.isEmpty) return null;
    if (chrome is! int || !ChromeMilestones.isValidMajor(chrome)) return null;

    final name = json['name'];
    final android = json['android'];
    final custom = json['customUserAgent'];
    final hasValidCustom = custom is String &&
        AndroidChromeUserAgent.validateCustom(custom) == null;

    return DeviceProfile(
      id: id,
      name: name is String ? name : '',
      device: AndroidDevice.fromName(json['device'] as String?),
      androidVersion: AndroidOsVersion.fromRelease(
        android is int ? android : null,
      ),
      chromeMajor: chrome,
      customUserAgent: hasValidCustom
          ? AndroidChromeUserAgent.normalizeCustom(custom)
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceProfile &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          device == other.device &&
          androidVersion == other.androidVersion &&
          chromeMajor == other.chromeMajor &&
          customUserAgent == other.customUserAgent;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        device,
        androidVersion,
        chromeMajor,
        customUserAgent,
      );
}
