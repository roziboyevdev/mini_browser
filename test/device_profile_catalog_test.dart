import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/repositories/shared_prefs_device_profile_repository.dart';
import 'package:mini_browser/domain/models/browser_engine_capabilities.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/device_profile_discovery.dart';
import 'package:mini_browser/domain/services/profile_verification_evaluator.dart';
import 'package:mini_browser/domain/services/random_device_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Bundled JSON catalog', () {
    test('loads valid auto-discovered profiles with all required fields', () {
      final file = File('assets/device_profiles/catalog.json');
      expect(file.existsSync(), isTrue);

      final decoded =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final rawProfiles = decoded['profiles']! as List<Object?>;
      expect(rawProfiles.length, greaterThan(20));

      final profiles = rawProfiles
          .map(DeviceProfile.fromJson)
          .whereType<DeviceProfile>()
          .toList();
      expect(profiles.length, rawProfiles.length);

      for (final profile in profiles) {
        expect(profile.manufacturer, isNotEmpty);
        expect(profile.deviceModel, isNotEmpty);
        expect(profile.browserVersion, isNotEmpty);
        expect(profile.profileSource, isNotEmpty);
        expect(profile.screenResolution.widthPx, greaterThan(0));
        expect(profile.dpr, greaterThanOrEqualTo(1.0));
        expect(profile.hardwareCapabilities.cpuCores, greaterThanOrEqualTo(2));
        expect(profile.hardwareCapabilities.gpuRenderer, isNotEmpty);
        if (profile.platformOs == 'Android' &&
            profile.launchAndroidVersion != null) {
          expect(
            profile.androidVersion,
            greaterThanOrEqualTo(profile.launchAndroidVersion!),
          );
        }
      }

      final statuses = profiles.map((p) => p.verificationStatus).toSet();
      expect(statuses, contains(ProfileVerificationStatus.verified));
      expect(statuses, contains(ProfileVerificationStatus.unsupported));
      expect(statuses, contains(ProfileVerificationStatus.incompatible));
    });
  });

  group('DeviceProfileDiscoveryEngine & compatibility validator', () {
    test('filters out impossible OS/device/browser combinations', () {
      const discovery = DeviceProfileDiscoveryEngine();
      const hardware = [
        DiscoveryHardwareSpec(
          manufacturer: 'Samsung',
          deviceModel: 'SM-S938B',
          displayName: 'Galaxy S25 Ultra',
          platformOs: 'Android',
          launchAndroidVersion: 15,
          supportedAndroidVersions: [12, 15],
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
          ),
          hardwareCapabilities: HardwareCapabilities(
            cpuCores: 8,
            memoryGb: 12,
            gpuVendor: 'Qualcomm',
            gpuRenderer: 'Adreno (TM) 830',
          ),
          source: 'test-spec',
        ),
      ];
      const browsers = [
        DiscoveryBrowserSpec(
          engine: ProfileBrowserEngine.gecko,
          browserName: 'Firefox for Android',
          browserVersion: '135.0',
          platformOs: 'Android',
          minAndroidVersion: 8,
          source: 'mozilla',
        ),
        DiscoveryBrowserSpec(
          engine: ProfileBrowserEngine.webkit,
          browserName: 'Safari',
          browserVersion: '18.0',
          platformOs: 'Android',
          minAndroidVersion: 8,
          source: 'invalid-webkit',
        ),
      ];

      final result = discovery.buildCatalog(
        hardwareSpecs: hardware,
        browserSpecs: browsers,
      );

      expect(result.profiles, hasLength(1));
      expect(result.profiles.single.androidVersion, 15);
      expect(result.profiles.single.browserEngine, ProfileBrowserEngine.gecko);
      expect(result.rejected.length, 3);
    });

    test('merges new JSON feed entries without duplicating signatures', () {
      const discovery = DeviceProfileDiscoveryEngine();
      final existing = [
        DeviceProfile.fromJson(
          (jsonDecode(
                  File('assets/device_profiles/catalog.json')
                      .readAsStringSync(),
                ) as Map<String, Object?>)['profiles']!
                as List<Object?>
            ..length,
        ),
      ].whereType<DeviceProfile>().toList();
      expect(existing, isEmpty);

      final initialRaw = jsonDecode(
        File('assets/device_profiles/catalog.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final firstProfile = DeviceProfile.fromJson(
        (initialRaw['profiles']! as List<Object?>).first,
      )!;

      final feedJson = jsonEncode({
        'profiles': [
          firstProfile.toJson(),
          firstProfile
              .copyWith(
                id: 'new_custom_pixel_10',
                manufacturer: 'Google',
                deviceModel: 'Pixel 10',
                displayName: 'Pixel 10',
                browserVersion: '136.0',
                userAgent: 'Mozilla/5.0 (Android 10; Mobile; rv:136.0) Gecko/136.0 Firefox/136.0',
              )
              .toJson(),
        ],
      });

      final merged = discovery.mergeFromJson(
        rawJson: feedJson,
        existing: [firstProfile],
      );
      expect(merged.addedCount, 1);
      expect(merged.updatedCount, 1);
      expect(merged.profiles, hasLength(2));
    });
  });

  group('ProfileVerificationEvaluator', () {
    test(
      'evaluates live measurements into Verified, Unsupported, Incompatible',
      () {
        final rawCatalog = jsonDecode(
          File('assets/device_profiles/catalog.json').readAsStringSync(),
        ) as Map<String, Object?>;
        final profiles = (rawCatalog['profiles']! as List<Object?>)
            .map(DeviceProfile.fromJson)
            .whereType<DeviceProfile>()
            .toList();

        final geckoProfile = profiles.firstWhere(
          (p) => p.browserEngine == ProfileBrowserEngine.gecko,
        );
        final chromeProfile = profiles.firstWhere(
          (p) =>
              p.browserEngine == ProfileBrowserEngine.chromium &&
              p.clientHints != null,
        );
        final unhintedChromium = profiles.firstWhere(
          (p) =>
              p.browserEngine == ProfileBrowserEngine.chromium &&
              p.clientHints == null,
        );
        final iosProfile = profiles.firstWhere((p) => p.platformOs == 'iOS');

        ProfileProbeMeasurement probeFor(DeviceProfile p) =>
            ProfileProbeMeasurement(
              requestUserAgent: p.userAgent,
              requestXRequestedWith: null,
              requestSecChUa: p.clientHints != null
                  ? '"Chromium";v="135", "Google Chrome";v="135", "Not_A Brand";v="24"'
                  : null,
              requestSecChUaMobile: p.clientHints != null ? '?1' : null,
              requestSecChUaPlatform: p.clientHints != null
                  ? '"Android"'
                  : null,
              requestSecChUaModel: p.clientHints != null
                  ? '"${p.deviceModel}"'
                  : null,
              requestSecChUaPlatformVersion: p.clientHints != null
                  ? '"${p.androidVersion}.0.0"'
                  : null,
              navigatorUserAgent: p.userAgent,
              navigatorPlatform: 'Linux armv81',
              navigatorWebdriver: false,
              navigatorMaxTouchPoints: 5,
              navigatorHardwareConcurrency: 8,
              navigatorDeviceMemory: 8,
              hasNavigatorUserAgentData: p.clientHints != null,
              screenWidth: 412,
              screenHeight: 915,
              devicePixelRatio: 2.625,
              webGlVendor: 'Qualcomm',
              webGlRenderer: 'Adreno (TM) 750',
              windowGlobalDiff: '',
            );

        final geckoEval = ProfileVerificationEvaluator.evaluateLive(
          profile: geckoProfile,
          capabilities: BrowserEngineCapabilities.geckoAndroid,
          measurement: probeFor(geckoProfile),
        );
        expect(geckoEval.status, ProfileVerificationStatus.verified);
        expect(geckoEval.checks.allPassed, isTrue);

        final chromeEval = ProfileVerificationEvaluator.evaluateLive(
          profile: chromeProfile,
          capabilities: BrowserEngineCapabilities.geckoAndroid,
          measurement: probeFor(chromeProfile),
        );
        expect(chromeEval.status, ProfileVerificationStatus.verified);
        expect(chromeEval.checks.allPassed, isTrue);

        final unhintedEval = ProfileVerificationEvaluator.evaluateLive(
          profile: unhintedChromium,
          capabilities: BrowserEngineCapabilities.geckoAndroid,
          measurement: probeFor(unhintedChromium),
        );
        expect(unhintedEval.status, ProfileVerificationStatus.unsupported);

        final iosEval = ProfileVerificationEvaluator.evaluateLive(
          profile: iosProfile,
          capabilities: BrowserEngineCapabilities.geckoAndroid,
          measurement: probeFor(iosProfile),
        );
        expect(iosEval.status, ProfileVerificationStatus.incompatible);
        expect(iosEval.checks.engineCompatibilityOk, isFalse);
      },
    );
  });

  group('RandomDeviceProfile & repository', () {
    test('picks only Verified profiles and avoids immediate repeats', () {
      final rawCatalog = jsonDecode(
        File('assets/device_profiles/catalog.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final profiles = (rawCatalog['profiles']! as List<Object?>)
          .map(DeviceProfile.fromJson)
          .whereType<DeviceProfile>()
          .toList();

      final rng = Random(42);
      DeviceProfile? prev;
      for (var i = 0; i < 40; i++) {
        final next = RandomDeviceProfile.nextVerified(
          profiles,
          rng,
          previous: prev,
        );
        expect(next, isNotNull);
        expect(next!.verificationStatus, ProfileVerificationStatus.verified);
        if (prev != null) {
          expect(next.id, isNot(prev.id));
        }
        prev = next;
      }

      final onlyUnsupported = profiles
          .where((p) => !p.verificationStatus.isVerified)
          .toList();
      expect(RandomDeviceProfile.nextVerified(onlyUnsupported, rng), isNull);

      for (var i = 0; i < 20; i++) {
        final hinted = RandomDeviceProfile.nextVerified(
          profiles,
          rng,
          previous: prev,
          preferClientHints: true,
        );
        expect(hinted, isNotNull);
        expect(hinted!.clientHints, isNotNull);
        expect(hinted.browserEngine, ProfileBrowserEngine.chromium);
        prev = hinted;
      }
    });

    test(
      'SharedPrefsDeviceProfileCatalogRepository persists catalog and state',
      () async {
        SharedPreferences.setMockInitialValues({});
        final jsonText = File('assets/device_profiles/catalog.json')
            .readAsStringSync();
        final repo = SharedPrefsDeviceProfileCatalogRepository(
          bundle: _StringAssetBundle(jsonText),
        );

        final loaded = await repo.loadCatalog();
        expect(loaded, isNotEmpty);

        await repo.saveActiveProfileId(loaded.first.id);
        await repo.saveRandomizeEachVisit(true);
        await repo.saveHistory([
          ProfileHistoryEntry(
            profileId: loaded.first.id,
            profileName: loaded.first.fullDeviceName,
            browserLabel: loaded.first.browserLabel,
            verificationStatus: loaded.first.verificationStatus,
            trigger: ProfileSelectionTrigger.manual,
            appliedAt: DateTime(2026, 12, 27, 15),
          ),
        ]);

        expect(await repo.loadActiveProfileId(), loaded.first.id);
        expect(await repo.loadRandomizeEachVisit(), isTrue);
        expect(await repo.loadHistory(), hasLength(1));
      },
    );
  });
}

final class _StringAssetBundle extends CachingAssetBundle {
  _StringAssetBundle(this.content);
  final String content;

  @override
  Future<ByteData> load(String key) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    return ByteData.sublistView(bytes);
  }
}
