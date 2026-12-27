import 'dart:convert';

import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/user_agent_generator.dart';

/// Raw hardware specification collected from a device database/source.
class DiscoveryHardwareSpec {
  const DiscoveryHardwareSpec({
    required this.manufacturer,
    required this.deviceModel,
    required this.displayName,
    required this.platformOs,
    required this.launchAndroidVersion,
    required this.supportedAndroidVersions,
    required this.screenResolution,
    required this.dpr,
    required this.touchCapabilities,
    required this.hardwareCapabilities,
    required this.source,
  });

  final String manufacturer;
  final String deviceModel;
  final String displayName;
  final String platformOs;
  final int launchAndroidVersion;
  final List<int> supportedAndroidVersions;
  final ScreenResolution screenResolution;
  final double dpr;
  final TouchCapabilities touchCapabilities;
  final HardwareCapabilities hardwareCapabilities;
  final String source;

  static DiscoveryHardwareSpec? fromJson(Object? json) {
    if (json is! Map) return null;
    final manufacturer = json['manufacturer'];
    final deviceModel = json['deviceModel'];
    final displayName = json['displayName'];
    final platformOs = json['platformOs'] ?? 'Android';
    final launch = json['launchAndroidVersion'];
    final supported = json['supportedAndroidVersions'];
    final screen = ScreenResolution.fromJson(json['screenResolution']);
    final dpr = json['dpr'];
    final touch = TouchCapabilities.fromJson(json['touchCapabilities']);
    final hardware = HardwareCapabilities.fromJson(json['hardwareCapabilities']);
    final source = json['source'];

    if (manufacturer is! String ||
        deviceModel is! String ||
        displayName is! String ||
        platformOs is! String ||
        launch is! int ||
        supported is! List ||
        screen == null ||
        dpr is! num ||
        touch == null ||
        hardware == null ||
        source is! String) {
      return null;
    }

    return DiscoveryHardwareSpec(
      manufacturer: manufacturer,
      deviceModel: deviceModel,
      displayName: displayName,
      platformOs: platformOs,
      launchAndroidVersion: launch,
      supportedAndroidVersions: supported.whereType<int>().toList(),
      screenResolution: screen,
      dpr: dpr.toDouble(),
      touchCapabilities: touch,
      hardwareCapabilities: hardware,
      source: source,
    );
  }
}

/// Browser release entry used during discovery.
class DiscoveryBrowserSpec {
  const DiscoveryBrowserSpec({
    required this.engine,
    required this.browserName,
    required this.browserVersion,
    required this.platformOs,
    required this.minAndroidVersion,
    required this.source,
    this.freezeAndroidToken = true,
    this.includeClientHints = true,
  });

  final ProfileBrowserEngine engine;
  final String browserName;
  final String browserVersion;
  final String platformOs;
  final int minAndroidVersion;
  final String source;
  final bool freezeAndroidToken;
  final bool includeClientHints;

  static DiscoveryBrowserSpec? fromJson(Object? json) {
    if (json is! Map) return null;
    final engine = ProfileBrowserEngine.fromJson(json['engine']);
    final browserName = json['browserName'];
    final browserVersion = json['browserVersion'];
    final platformOs = json['platformOs'] ?? 'Android';
    final minAndroid = json['minAndroidVersion'] ?? 8;
    final source = json['source'];
    final freeze = json['freezeAndroidToken'];
    if (engine == null ||
        browserName is! String ||
        browserVersion is! String ||
        platformOs is! String ||
        minAndroid is! int ||
        source is! String) {
      return null;
    }
    return DiscoveryBrowserSpec(
      engine: engine,
      browserName: browserName,
      browserVersion: browserVersion,
      platformOs: platformOs,
      minAndroidVersion: minAndroid,
      source: source,
      freezeAndroidToken: freeze is bool ? freeze : true,
    );
  }
}

/// Record of an invalid/impossible candidate filtered out during discovery.
class RejectedDiscoveryCandidate {
  const RejectedDiscoveryCandidate({
    required this.label,
    required this.reason,
  });

  final String label;
  final String reason;

  Map<String, Object?> toJson() => {
        'label': label,
        'reason': reason,
      };
}

/// Summary output produced by [DeviceProfileDiscoveryEngine].
class DiscoveryCatalogBuildResult {
  const DiscoveryCatalogBuildResult({
    required this.profiles,
    required this.rejected,
    required this.generatedAt,
  });

  final List<DeviceProfile> profiles;
  final List<RejectedDiscoveryCandidate> rejected;
  final DateTime generatedAt;

  Map<String, Object?> toCatalogJson() => {
        'schemaVersion': 1,
        'generatedAt': generatedAt.toIso8601String(),
        'totalProfiles': profiles.length,
        'rejectedCandidatesCount': rejected.length,
        'profiles': [for (final p in profiles) p.toJson()],
      };

  String toPrettyJson() =>
      const JsonEncoder.withIndent('  ').convert(toCatalogJson());
}

/// Validates hardware, OS, and browser combinations to prevent impossible
/// profiles from entering the catalog.
abstract final class ProfileCompatibilityValidator {
  static const int minValidAndroid = 8;
  static const int maxValidAndroid = 16;

  /// Returns `null` when [hardware] + [androidVersion] + [browser] is a
  /// plausible real-world combination, or an error explanation otherwise.
  static String? validateCandidate({
    required DiscoveryHardwareSpec hardware,
    required int androidVersion,
    required DiscoveryBrowserSpec browser,
  }) {
    if (hardware.platformOs != browser.platformOs) {
      return 'OS mos emas: ${hardware.platformOs} vs ${browser.platformOs}';
    }

    if (hardware.platformOs == 'Android') {
      if (androidVersion < minValidAndroid ||
          androidVersion > maxValidAndroid) {
        return 'Android $androidVersion qo‘llab-quvvatlanadigan diapazonda emas';
      }
      if (androidVersion < hardware.launchAndroidVersion) {
        return '${hardware.displayName} Android ${hardware.launchAndroidVersion} '
            'bilan chiqarilgan — Android $androidVersion mavjud emas';
      }
      if (androidVersion < browser.minAndroidVersion) {
        return '${browser.browserName} ${browser.browserVersion} kamida '
            'Android ${browser.minAndroidVersion} talab qiladi';
      }
      if (browser.engine == ProfileBrowserEngine.webkit) {
        return 'Android’da native Safari/WebKit brauzeri mavjud emas';
      }
    }

    final major = BrowserUserAgentGenerator.parseMajorVersion(
      browser.browserVersion,
    );
    if (major == null) {
      return 'Brauzer versiyasi noto‘g‘ri: ${browser.browserVersion}';
    }
    if (browser.engine == ProfileBrowserEngine.chromium && major < 101) {
      return 'Chrome $major reduced UA (Android 10; K) spetsifikatsiyasidan eski';
    }
    if (browser.engine == ProfileBrowserEngine.gecko && major < 100) {
      return 'Firefox/Gecko $major zamonaviy Android qurilmalari uchun eskirgan';
    }

    final screen = hardware.screenResolution;
    if (screen.widthPx <= 0 ||
        screen.heightPx <= 0 ||
        screen.viewportWidth <= 0 ||
        screen.viewportHeight <= 0 ||
        hardware.dpr < 1.0) {
      return 'Ekran o‘lchami yoki DPR qiymati noto‘g‘ri';
    }
    final expectedCssWidth = screen.widthPx / hardware.dpr;
    if ((expectedCssWidth - screen.viewportWidth).abs() > 36) {
      return 'Viewport kengligi (${screen.viewportWidth}) va DPR (${hardware.dpr}) '
          'jismoniy piksel (${screen.widthPx}) bilan mos emas';
    }

    if (hardware.touchCapabilities.formFactor != DeviceFormFactor.desktop &&
        (!hardware.touchCapabilities.hasTouch ||
            hardware.touchCapabilities.maxTouchPoints < 1)) {
      return 'Mobil qurilmada sensor (touch) mavjud bo‘lishi shart';
    }

    final hw = hardware.hardwareCapabilities;
    if (hw.cpuCores < 2 ||
        hw.memoryGb < 2 ||
        hw.gpuVendor.trim().isEmpty ||
        hw.gpuRenderer.trim().isEmpty) {
      return 'Apparat (CPU/RAM/GPU) tavsifi to‘liq emas';
    }

    return null;
  }
}

/// Discovers, validates, normalizes, and merges device profiles into a
/// unified catalog without hardcoded UI enums.
final class DeviceProfileDiscoveryEngine {
  const DeviceProfileDiscoveryEngine();

  /// Generates a validated catalog from discovered [hardwareSpecs] and
  /// [browserSpecs].
  DiscoveryCatalogBuildResult buildCatalog({
    required List<DiscoveryHardwareSpec> hardwareSpecs,
    required List<DiscoveryBrowserSpec> browserSpecs,
    DateTime? timestamp,
  }) {
    final now = timestamp ?? DateTime.now().toUtc();
    final profiles = <DeviceProfile>[];
    final rejected = <RejectedDiscoveryCandidate>[];
    final seenSignatures = <String>{};

    for (final hardware in hardwareSpecs) {
      for (final osVersion in hardware.supportedAndroidVersions) {
        for (final browser in browserSpecs) {
          final label =
              '${hardware.manufacturer} ${hardware.displayName} (Android $osVersion) / '
              '${browser.browserName} ${browser.browserVersion}';
          final error = ProfileCompatibilityValidator.validateCandidate(
            hardware: hardware,
            androidVersion: osVersion,
            browser: browser,
          );
          if (error != null) {
            rejected.add(
              RejectedDiscoveryCandidate(label: label, reason: error),
            );
            continue;
          }

          final userAgent = BrowserUserAgentGenerator.build(
            engine: browser.engine,
            browserVersion: browser.browserVersion,
            androidVersion: osVersion,
            formFactor: hardware.touchCapabilities.formFactor,
            platformOs: hardware.platformOs,
            freezeAndroidToken: browser.freezeAndroidToken,
          );

          final chromeMajor = browser.engine == ProfileBrowserEngine.chromium &&
                  browser.includeClientHints
              ? BrowserUserAgentGenerator.parseMajorVersion(
                  browser.browserVersion,
                )
              : null;
          final clientHints = chromeMajor != null
              ? AndroidChromeClientHints.build(
                  model: hardware.deviceModel,
                  androidRelease: osVersion,
                  chromeMajor: chromeMajor,
                  mobile: hardware.touchCapabilities.formFactor !=
                      DeviceFormFactor.desktop,
                )
              : null;

          final id = _slugify(
            '${hardware.manufacturer}_${hardware.deviceModel}_'
            '${hardware.platformOs.toLowerCase()}${osVersion}_'
            '${browser.engine.jsonValue}_${browser.browserName}_${browser.browserVersion}',
          );

          final profile = DeviceProfile(
            id: id,
            manufacturer: hardware.manufacturer,
            deviceModel: hardware.deviceModel,
            displayName: hardware.displayName,
            platformOs: hardware.platformOs,
            androidVersion: osVersion,
            launchAndroidVersion: hardware.launchAndroidVersion,
            browserEngine: browser.engine,
            browserName: browser.browserName,
            browserVersion: browser.browserVersion,
            screenResolution: hardware.screenResolution,
            dpr: hardware.dpr,
            touchCapabilities: hardware.touchCapabilities,
            hardwareCapabilities: hardware.hardwareCapabilities,
            profileSource: '${hardware.source} + ${browser.source}',
            verificationStatus: ProfileVerificationStatus.untested,
            userAgent: userAgent,
            clientHints: clientHints,
            isDefault: !profiles.any((p) => p.isDefault) &&
                browser.engine == ProfileBrowserEngine.chromium &&
                browser.includeClientHints,
          );

          if (seenSignatures.add(profile.signature)) {
            profiles.add(profile);
          }
        }
      }
    }

    return DiscoveryCatalogBuildResult(
      profiles: List.unmodifiable(profiles),
      rejected: List.unmodifiable(rejected),
      generatedAt: now,
    );
  }

  /// Parses an external JSON catalog/feed and merges valid new profiles into
  /// [existing] without duplicating existing signatures.
  CatalogMergeResult mergeFromJson({
    required String rawJson,
    required List<DeviceProfile> existing,
  }) {
    final decoded = jsonDecode(rawJson);
    final rawList = switch (decoded) {
      {'profiles': final List<Object?> items} => items,
      final List<Object?> items => items,
      _ => throw const FormatException('Katalog JSON formati noto‘g‘ri'),
    };

    final merged = List<DeviceProfile>.from(existing);
    final bySignature = <String, int>{
      for (var i = 0; i < merged.length; i++) merged[i].signature: i,
    };

    var added = 0;
    var updated = 0;
    var skipped = 0;

    for (final item in rawList) {
      final profile = DeviceProfile.fromJson(item);
      if (profile == null) {
        skipped += 1;
        continue;
      }
      final existingIndex = bySignature[profile.signature];
      if (existingIndex == null) {
        bySignature[profile.signature] = merged.length;
        merged.add(profile);
        added += 1;
      } else {
        merged[existingIndex] = profile;
        updated += 1;
      }
    }

    return CatalogMergeResult(
      profiles: List.unmodifiable(merged),
      addedCount: added,
      updatedCount: updated,
      skippedCount: skipped,
    );
  }

  static String _slugify(String raw) => raw
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}

class CatalogMergeResult {
  const CatalogMergeResult({
    required this.profiles,
    required this.addedCount,
    required this.updatedCount,
    required this.skippedCount,
  });

  final List<DeviceProfile> profiles;
  final int addedCount;
  final int updatedCount;
  final int skippedCount;
}
