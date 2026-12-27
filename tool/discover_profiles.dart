// Automatic Device Profile Discovery & JSON Catalog Generator.
//
// Builds `assets/device_profiles/catalog.json` from researched hardware specs
// and browser release specifications, filters invalid/impossible combinations
// via `ProfileCompatibilityValidator`, and evaluates initial engine
// compatibility against Android GeckoView capabilities.
//
// Usage:
//   dart run tool/discover_profiles.dart [extra_candidates.json]
import 'dart:convert';
import 'dart:io';

import 'package:mini_browser/domain/models/browser_engine_capabilities.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/device_profile_discovery.dart';
import 'package:mini_browser/domain/services/profile_verification_evaluator.dart';

/// Researched real-world device specifications (2023–2026) from
/// devicespecifications.com, gsmarena.com, and nanoreview.net.
const List<DiscoveryHardwareSpec> _researchedHardware = [
  DiscoveryHardwareSpec(
    manufacturer: 'Samsung',
    deviceModel: 'SM-S938B',
    displayName: 'Galaxy S25 Ultra',
    platformOs: 'Android',
    launchAndroidVersion: 15,
    supportedAndroidVersions: [13, 15, 16], // 13 is intentionally impossible -> rejected
    screenResolution: ScreenResolution(
      widthPx: 1440,
      heightPx: 3120,
      viewportWidth: 412,
      viewportHeight: 892,
    ),
    dpr: 3.5,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 12,
      gpuVendor: 'Qualcomm',
      gpuRenderer: 'Adreno (TM) 830',
    ),
    source: 'devicespecifications.com (SM-S938B)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Samsung',
    deviceModel: 'SM-S928B',
    displayName: 'Galaxy S24 Ultra',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1440,
      heightPx: 3120,
      viewportWidth: 412,
      viewportHeight: 892,
    ),
    dpr: 3.5,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 12,
      gpuVendor: 'Qualcomm',
      gpuRenderer: 'Adreno (TM) 750',
    ),
    source: 'devicespecifications.com (SM-S928B)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Samsung',
    deviceModel: 'SM-S921B',
    displayName: 'Galaxy S24',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1080,
      heightPx: 2340,
      viewportWidth: 360,
      viewportHeight: 780,
    ),
    dpr: 3.0,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 10,
      memoryGb: 8,
      gpuVendor: 'Samsung',
      gpuRenderer: 'Samsung Xclipse 940',
    ),
    source: 'devicespecifications.com (SM-S921B)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Samsung',
    deviceModel: 'SM-A556B',
    displayName: 'Galaxy A55 5G',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1080,
      heightPx: 2340,
      viewportWidth: 360,
      viewportHeight: 780,
    ),
    dpr: 3.0,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 8,
      gpuVendor: 'Samsung',
      gpuRenderer: 'Samsung Xclipse 530',
    ),
    source: 'devicespecifications.com (SM-A556B)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Samsung',
    deviceModel: 'SM-X710',
    displayName: 'Galaxy Tab S9',
    platformOs: 'Android',
    launchAndroidVersion: 13,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1600,
      heightPx: 2560,
      viewportWidth: 800,
      viewportHeight: 1280,
    ),
    dpr: 2.0,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.tablet,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 8,
      gpuVendor: 'Qualcomm',
      gpuRenderer: 'Adreno (TM) 740',
    ),
    source: 'gsmarena.com (Galaxy Tab S9)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Google',
    deviceModel: 'Pixel 9 Pro',
    displayName: 'Pixel 9 Pro',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15, 16],
    screenResolution: ScreenResolution(
      widthPx: 1280,
      heightPx: 2856,
      viewportWidth: 427,
      viewportHeight: 952,
    ),
    dpr: 3.0,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 16,
      gpuVendor: 'ARM',
      gpuRenderer: 'Mali-G715 MC7',
    ),
    source: 'devicespecifications.com (Pixel 9 Pro)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Google',
    deviceModel: 'Pixel 9',
    displayName: 'Pixel 9',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1080,
      heightPx: 2424,
      viewportWidth: 393,
      viewportHeight: 874,
    ),
    dpr: 2.75,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 12,
      gpuVendor: 'ARM',
      gpuRenderer: 'Mali-G715 MC7',
    ),
    source: 'screenmetriclab.com (Pixel 9)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Google',
    deviceModel: 'Pixel 8a',
    displayName: 'Pixel 8a',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1080,
      heightPx: 2400,
      viewportWidth: 412,
      viewportHeight: 915,
    ),
    dpr: 2.625,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 9,
      memoryGb: 8,
      gpuVendor: 'ARM',
      gpuRenderer: 'Immortalis-G715s MC10',
    ),
    source: 'devicespecifications.com (Pixel 8a)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Xiaomi',
    deviceModel: '23127PN0CG',
    displayName: 'Xiaomi 14',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1200,
      heightPx: 2670,
      viewportWidth: 400,
      viewportHeight: 890,
    ),
    dpr: 3.0,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 12,
      gpuVendor: 'Qualcomm',
      gpuRenderer: 'Adreno (TM) 750',
    ),
    source: 'gsmarena.com (Xiaomi 14)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Xiaomi',
    deviceModel: '2312DRA50G',
    displayName: 'Redmi Note 13 Pro 5G',
    platformOs: 'Android',
    launchAndroidVersion: 13,
    supportedAndroidVersions: [13, 14],
    screenResolution: ScreenResolution(
      widthPx: 1220,
      heightPx: 2712,
      viewportWidth: 407,
      viewportHeight: 904,
    ),
    dpr: 3.0,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 8,
      gpuVendor: 'Qualcomm',
      gpuRenderer: 'Adreno (TM) 710',
    ),
    source: 'devicespecifications.com (2312DRA50G)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'OnePlus',
    deviceModel: 'CPH2581',
    displayName: 'OnePlus 12',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1440,
      heightPx: 3168,
      viewportWidth: 412,
      viewportHeight: 906,
    ),
    dpr: 3.5,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 16,
      gpuVendor: 'Qualcomm',
      gpuRenderer: 'Adreno (TM) 750',
    ),
    source: 'gsmarena.com (CPH2581)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Motorola',
    deviceModel: 'XT2403-2',
    displayName: 'Motorola Edge 50 Pro',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1220,
      heightPx: 2712,
      viewportWidth: 407,
      viewportHeight: 904,
    ),
    dpr: 3.0,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 12,
      gpuVendor: 'Qualcomm',
      gpuRenderer: 'Adreno (TM) 720',
    ),
    source: 'nanoreview.net (Edge 50 Pro)',
  ),
  DiscoveryHardwareSpec(
    manufacturer: 'Nothing',
    deviceModel: 'A142',
    displayName: 'Phone (2a)',
    platformOs: 'Android',
    launchAndroidVersion: 14,
    supportedAndroidVersions: [14, 15],
    screenResolution: ScreenResolution(
      widthPx: 1080,
      heightPx: 2412,
      viewportWidth: 393,
      viewportHeight: 877,
    ),
    dpr: 2.75,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 10,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 8,
      memoryGb: 12,
      gpuVendor: 'ARM',
      gpuRenderer: 'Mali-G610 MC4',
    ),
    source: 'smartprix.com (A142)',
  ),
  // Cross-platform reference device (valid real-world device, incompatible on Android Gecko)
  DiscoveryHardwareSpec(
    manufacturer: 'Apple',
    deviceModel: 'iPhone17,1',
    displayName: 'iPhone 16 Pro',
    platformOs: 'iOS',
    launchAndroidVersion: 18,
    supportedAndroidVersions: [18],
    screenResolution: ScreenResolution(
      widthPx: 1206,
      heightPx: 2622,
      viewportWidth: 402,
      viewportHeight: 874,
    ),
    dpr: 3.0,
    touchCapabilities: TouchCapabilities(
      hasTouch: true,
      maxTouchPoints: 5,
      formFactor: DeviceFormFactor.phone,
    ),
    hardwareCapabilities: HardwareCapabilities(
      cpuCores: 6,
      memoryGb: 8,
      gpuVendor: 'Apple Inc.',
      gpuRenderer: 'Apple GPU',
    ),
    source: 'apple.com (iPhone 16 Pro reference)',
  ),
];

const List<DiscoveryBrowserSpec> _researchedBrowsers = [
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.gecko,
    browserName: 'GeckoView',
    browserVersion: '162.0',
    platformOs: 'Android',
    minAndroidVersion: 8,
    freezeAndroidToken: false,
    source: 'mozilla.org (geckoview 162)',
  ),
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.gecko,
    browserName: 'Firefox for Android',
    browserVersion: '135.0',
    platformOs: 'Android',
    minAndroidVersion: 8,
    freezeAndroidToken: true,
    source: 'mozilla.org (Firefox Mobile 135)',
  ),
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.gecko,
    browserName: 'Firefox for Android',
    browserVersion: '134.0',
    platformOs: 'Android',
    minAndroidVersion: 8,
    freezeAndroidToken: true,
    source: 'mozilla.org (Firefox Mobile 134)',
  ),
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.chromium,
    browserName: 'Chrome for Android',
    browserVersion: '135.0.0.0',
    platformOs: 'Android',
    minAndroidVersion: 10,
    source: 'chromium.org (Chrome 135)',
  ),
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.chromium,
    browserName: 'Chrome for Android',
    browserVersion: '131.0.0.0',
    platformOs: 'Android',
    minAndroidVersion: 10,
    source: 'chromium.org (Chrome 131)',
  ),
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.chromium,
    browserName: 'Chrome for Android',
    browserVersion: '124.0.0.0',
    platformOs: 'Android',
    minAndroidVersion: 10,
    source: 'chromium.org (Chrome 124)',
  ),
  // Chromium without Google Chrome Client Hints (reference Unsupported entry):
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.chromium,
    browserName: 'Chromium Generic (No Client Hints)',
    browserVersion: '124.0.0.0',
    platformOs: 'Android',
    minAndroidVersion: 10,
    includeClientHints: false,
    source: 'chromium.org (unhinted reference)',
  ),
  // Intentionally legacy browser candidate to verify filtering:
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.chromium,
    browserName: 'Chrome Legacy',
    browserVersion: '90.0.0.0',
    platformOs: 'Android',
    minAndroidVersion: 8,
    source: 'legacy-test-candidate',
  ),
  // Cross-platform WebKit reference browser (only valid on iOS):
  DiscoveryBrowserSpec(
    engine: ProfileBrowserEngine.webkit,
    browserName: 'Mobile Safari',
    browserVersion: '18.0',
    platformOs: 'iOS',
    minAndroidVersion: 18,
    source: 'webkit.org (Safari 18)',
  ),
];

void main(List<String> args) {
  const discovery = DeviceProfileDiscoveryEngine();
  final hardwareSpecs = List<DiscoveryHardwareSpec>.from(_researchedHardware);
  final browserSpecs = List<DiscoveryBrowserSpec>.from(_researchedBrowsers);

  if (args.isNotEmpty) {
    final extraFile = File(args.first);
    if (extraFile.existsSync()) {
      final decoded = jsonDecode(extraFile.readAsStringSync());
      if (decoded is Map) {
        final rawHw = decoded['hardware'] as List?;
        final rawBr = decoded['browsers'] as List?;
        if (rawHw != null) {
          hardwareSpecs.addAll(
            rawHw.map(DiscoveryHardwareSpec.fromJson).whereType<DiscoveryHardwareSpec>(),
          );
        }
        if (rawBr != null) {
          browserSpecs.addAll(
            rawBr.map(DiscoveryBrowserSpec.fromJson).whereType<DiscoveryBrowserSpec>(),
          );
        }
      }
    }
  }

  final built = discovery.buildCatalog(
    hardwareSpecs: hardwareSpecs,
    browserSpecs: browserSpecs,
  );

  // Run capability evaluation against GeckoBrowserEngine capabilities as initial
  // baseline (live on-device verification runs in integration_test).
  final evaluated = [
    for (final profile in built.profiles)
      ProfileVerificationEvaluator.evaluateAgainstCapabilities(
        profile: profile,
        capabilities: BrowserEngineCapabilities.geckoAndroid,
        now: built.generatedAt,
      ).applyTo(profile),
  ];

  final finalResult = DiscoveryCatalogBuildResult(
    profiles: evaluated,
    rejected: built.rejected,
    generatedAt: built.generatedAt,
  );

  final outFile = File('assets/device_profiles/catalog.json');
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync('${finalResult.toPrettyJson()}\n');

  final verifiedCount =
      evaluated.where((p) => p.verificationStatus == ProfileVerificationStatus.verified).length;
  final unsupportedCount =
      evaluated.where((p) => p.verificationStatus == ProfileVerificationStatus.unsupported).length;
  final incompatibleCount =
      evaluated.where((p) => p.verificationStatus == ProfileVerificationStatus.incompatible).length;

  stdout.writeln(
    'Generated ${outFile.path}: ${evaluated.length} valid profiles '
    '(verified=$verifiedCount, unsupported=$unsupportedCount, incompatible=$incompatibleCount), '
    'rejected=${built.rejected.length}.',
  );
  for (final r in built.rejected.take(5)) {
    stdout.writeln('  [REJECTED] ${r.label} -> ${r.reason}');
  }
}
