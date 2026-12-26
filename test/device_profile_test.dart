import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/repositories/shared_prefs_device_profile_repository.dart';
import 'package:mini_browser/domain/enums/device_profile_enums.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/user_agent_generator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shape of a real Chrome for Android `User-Agent`.
final RegExp androidChromeUaPattern = RegExp(
  r'^Mozilla/5\.0 \(Linux; Android \d{2}; [A-Za-z0-9 \-]+\) '
  r'AppleWebKit/537\.36 \(KHTML, like Gecko\) '
  r'Chrome/\d{3}\.0\.0\.0 Mobile Safari/537\.36$',
);

void main() {
  group('AndroidChromeUserAgent.build', () {
    test('matches the reference Android Chrome User-Agent exactly', () {
      expect(
        AndroidChromeUserAgent.build(
          modelCode: 'SM-S928B',
          androidRelease: 15,
          chromeMajor: 131,
        ),
        'Mozilla/5.0 (Linux; Android 15; SM-S928B) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
      );
    });

    test('every device, Android, and Chrome preset yields a well-formed UA', () {
      for (final device in AndroidDevice.values) {
        for (final android in AndroidOsVersion.values) {
          for (final chrome in ChromeMilestones.presets) {
            final userAgent = AndroidChromeUserAgent.build(
              modelCode: device.modelCode,
              androidRelease: android.release,
              chromeMajor: chrome,
            );
            expect(
              androidChromeUaPattern.hasMatch(userAgent),
              isTrue,
              reason: userAgent,
            );
          }
        }
      }
    });
  });

  group('AndroidChromeClientHints', () {
    test('brand list matches what real Chrome sends for each milestone', () {
      // Sec-CH-UA values observed from Chrome for Android releases.
      const expected = <int, String>{
        120: '"Not_A Brand";v="8", "Chromium";v="120", "Google Chrome";v="120"',
        125: '"Google Chrome";v="125", "Chromium";v="125", "Not.A/Brand";v="24"',
        130: '"Chromium";v="130", "Google Chrome";v="130", "Not?A_Brand";v="99"',
        131: '"Google Chrome";v="131", "Chromium";v="131", "Not_A Brand";v="24"',
        135: '"Google Chrome";v="135", "Not-A.Brand";v="8", "Chromium";v="135"',
        140: '"Chromium";v="140", "Not=A?Brand";v="24", "Google Chrome";v="140"',
      };
      expected.forEach((major, secChUa) {
        final hints = AndroidChromeClientHints.build(
          model: 'SM-S928B',
          androidRelease: 15,
          chromeMajor: major,
        );
        expect(hints.secChUa, secChUa, reason: 'Chrome $major');
      });
    });

    test('describes the same device and versions as the User-Agent', () {
      final hints = AndroidChromeClientHints.build(
        model: 'SM-S928B',
        androidRelease: 15,
        chromeMajor: 130,
      );
      expect(hints.platform, 'Android');
      expect(hints.platformVersion, '15.0.0');
      expect(hints.model, 'SM-S928B');
      expect(hints.mobile, isTrue);
      expect(hints.fullVersion, '130.0.0.0');
      expect(
        hints.brands.map((brand) => brand.fullVersion),
        ['130.0.0.0', '130.0.0.0', '99.0.0.0'],
      );
    });

    test('serializes to the map the native WebView bridge expects', () {
      // Contract with WebViewIdentityChannel.kt (`setUserAgentMetadata`).
      final hints = AndroidChromeClientHints.build(
        model: 'SM-S928B',
        androidRelease: 15,
        chromeMajor: 130,
      );
      final expected = <String, Object?>{
        'brands': [
          {
            'brand': 'Chromium',
            'majorVersion': '130',
            'fullVersion': '130.0.0.0',
          },
          {
            'brand': 'Google Chrome',
            'majorVersion': '130',
            'fullVersion': '130.0.0.0',
          },
          {
            'brand': 'Not?A_Brand',
            'majorVersion': '99',
            'fullVersion': '99.0.0.0',
          },
        ],
        'fullVersion': '130.0.0.0',
        'platform': 'Android',
        'platformVersion': '15.0.0',
        'model': 'SM-S928B',
        'mobile': true,
      };
      expect(hints.toMap(), expected);

      // Every value must survive the platform channel codec unchanged.
      const codec = StandardMethodCodec();
      final decoded = codec.decodeMethodCall(
        codec.encodeMethodCall(
          MethodCall('setUserAgentMetadata', hints.toMap()),
        ),
      );
      expect(decoded.arguments, expected);
    });
  });

  group('presets', () {
    test('cover the requested devices, Android 11–16, and Chrome milestones',
        () {
      expect(
        AndroidDevice.values.map((device) => device.modelCode),
        containsAll(<String>[
          'SM-S921B',
          'SM-S928B',
          'SM-S931B',
          'SM-A556B',
          'Pixel 8',
          'Pixel 9',
          '23127PN0CG',
          '2312DRA50G',
          'CPH2581',
          'K',
        ]),
      );
      expect(
        AndroidOsVersion.values.map((version) => version.release),
        [11, 12, 13, 14, 15, 16],
      );
      expect(ChromeMilestones.presets, [120, 125, 130, 135, 140]);
    });
  });

  group('ChromeMilestones.parseMajor', () {
    test('accepts a major version with or without the .0.0.0 suffix', () {
      expect(ChromeMilestones.parseMajor('131'), 131);
      expect(ChromeMilestones.parseMajor(' 131.0.0.0 '), 131);
    });

    test('rejects malformed or out-of-range input', () {
      for (final input in ['', 'abc', '13', '1310', '99', '100', '131.1', '131.0.6778.135']) {
        expect(ChromeMilestones.parseMajor(input), isNull, reason: input);
      }
    });
  });

  group('AndroidChromeUserAgent custom validation', () {
    test('normalizes whitespace so the value is a single header line', () {
      expect(
        AndroidChromeUserAgent.normalizeCustom('  Foo/1.0\r\nX-Evil: 1  '),
        'Foo/1.0 X-Evil: 1',
      );
    });

    test('rejects empty, non-ASCII, and oversized values', () {
      expect(AndroidChromeUserAgent.validateCustom('   '), isNotNull);
      expect(AndroidChromeUserAgent.validateCustom('Brauzer/1.0 ў'), isNotNull);
      expect(
        AndroidChromeUserAgent.validateCustom('a' * 513),
        isNotNull,
      );
      expect(AndroidChromeUserAgent.validateCustom('MyBrowser/1.0'), isNull);
    });
  });

  group('DeviceProfile', () {
    const profile = DeviceProfile(
      id: 'dp-1',
      name: 'Ish telefoni',
      device: AndroidDevice.pixel9,
      androidVersion: AndroidOsVersion.android16,
      chromeMajor: 140,
    );

    test('custom User-Agent overrides the generated one', () {
      expect(
        profile.userAgent,
        'Mozilla/5.0 (Linux; Android 16; Pixel 9) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/140.0.0.0 Mobile Safari/537.36',
      );
      final custom = profile.copyWith(customUserAgent: 'MyBrowser/1.0');
      expect(custom.userAgent, 'MyBrowser/1.0');
      expect(custom.copyWith(clearCustomUserAgent: true).userAgent,
          profile.userAgent);
    });

    test('derives Client Hints only for generated User-Agents', () {
      final hints = profile.clientHints!;
      expect(hints.model, 'Pixel 9');
      expect(hints.platformVersion, '16.0.0');
      expect(hints.secChUa, contains('"Google Chrome";v="140"'));

      // The generic profile has no real hardware model to report.
      expect(
        profile.copyWith(device: AndroidDevice.generic).clientHints!.model,
        isEmpty,
      );
      // A custom UA's brand and versions are unknown, so nothing is guessed.
      expect(
        profile.copyWith(customUserAgent: 'MyBrowser/1.0').clientHints,
        isNull,
      );
    });

    test('flags an Android release older than the device launch OS', () {
      expect(profile.isAndroidOlderThanLaunch, isFalse);
      expect(
        profile
            .copyWith(androidVersion: AndroidOsVersion.android12)
            .isAndroidOlderThanLaunch,
        isTrue,
      );
    });

    test('survives a JSON round trip', () {
      final custom = profile.copyWith(customUserAgent: 'MyBrowser/1.0');
      for (final original in [profile, custom]) {
        final restored = DeviceProfile.fromJson(
          jsonDecode(jsonEncode(original.toJson())),
        );
        expect(restored, original);
      }
    });

    test('rejects corrupt JSON instead of producing a bogus profile', () {
      expect(DeviceProfile.fromJson(null), isNull);
      expect(DeviceProfile.fromJson('oops'), isNull);
      expect(DeviceProfile.fromJson({'id': 'x', 'chrome': 5}), isNull);
      expect(DeviceProfile.fromJson({'id': '', 'chrome': 131}), isNull);
    });
  });

  group('SharedPrefsDeviceProfileRepository', () {
    const first = DeviceProfile(
      id: 'dp-1',
      name: 'Birinchi',
      device: AndroidDevice.galaxyS25,
      androidVersion: AndroidOsVersion.android15,
      chromeMajor: 135,
    );
    const second = DeviceProfile(
      id: 'dp-2',
      name: '',
      device: AndroidDevice.onePlus12,
      androidVersion: AndroidOsVersion.android14,
      chromeMajor: 130,
      customUserAgent: 'MyBrowser/1.0',
    );

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('persists the active profile across repository instances', () async {
      expect(await SharedPrefsDeviceProfileRepository().loadActive(), isNull);

      await SharedPrefsDeviceProfileRepository().saveActive(first);
      expect(await SharedPrefsDeviceProfileRepository().loadActive(), first);

      await SharedPrefsDeviceProfileRepository().saveActive(null);
      expect(await SharedPrefsDeviceProfileRepository().loadActive(), isNull);
    });

    test('stores saved profiles newest first, replaces by id, and removes',
        () async {
      final repository = SharedPrefsDeviceProfileRepository();
      await repository.save(first);
      await repository.save(second);
      expect(await SharedPrefsDeviceProfileRepository().getSaved(),
          [second, first]);

      final renamed = first.copyWith(name: 'Yangilangan');
      await repository.save(renamed);
      expect(await repository.getSaved(), [renamed, second]);

      await repository.remove(second.id);
      expect(await repository.getSaved(), [renamed]);
    });

    test('ignores corrupt stored data', () async {
      SharedPreferences.setMockInitialValues({
        'device_profile.active': '{not json',
        'device_profile.saved': '[{"id":"dp-9","chrome":140},42,{"id":1}]',
      });
      final repository = SharedPrefsDeviceProfileRepository();
      expect(await repository.loadActive(), isNull);
      final saved = await repository.getSaved();
      expect(saved.map((profile) => profile.id), ['dp-9']);
    });
  });
}
