import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/data/repositories/shared_prefs_device_profile_repository.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/enums/device_profile_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/random_device_profile.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/device_profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_browser_engine.dart';

const DeviceProfile _pixelProfile = DeviceProfile(
  id: 'dp-pixel',
  name: 'Pixel',
  device: AndroidDevice.pixel8,
  androidVersion: AndroidOsVersion.android14,
  chromeMajor: 125,
);

final RegExp _androidChromeUserAgent = RegExp(
  r'^Mozilla/5\.0 \(Linux; Android (\d+); ([^;)]+)\) AppleWebKit/537\.36 '
  r'\(KHTML, like Gecko\) Chrome/(\d+)\.0\.0\.0 Mobile Safari/537\.36$',
);

void main() {
  late FakeBrowserEngineFactory factory;

  BrowserViewModel createViewModel({
    InMemoryDeviceProfileRepository? profiles,
    bool? supportsDeviceProfiles,
  }) {
    factory = FakeBrowserEngineFactory();
    return BrowserViewModel(
      engineFactory: factory,
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
      deviceProfileRepository: profiles ?? InMemoryDeviceProfileRepository(),
      externalLinkLauncher: FakeExternalLinkLauncher(),
      supportsDeviceProfiles: supportsDeviceProfiles,
      random: Random(7),
    );
  }

  group('RandomDeviceProfile', () {
    test('only produces combinations a real handset could report', () {
      final random = Random(1);
      final seenDevices = <AndroidDevice>{};
      DeviceProfile? previous;

      for (var i = 0; i < 500; i++) {
        final profile = RandomDeviceProfile.next(random, previous: previous);
        seenDevices.add(profile.device);

        expect(profile.device, isNot(AndroidDevice.generic));
        expect(profile.isAndroidOlderThanLaunch, isFalse);
        expect(ChromeMilestones.presets, contains(profile.chromeMajor));
        expect(profile.hasCustomUserAgent, isFalse);
        expect(profile.clientHints, isNotNull);

        final match = _androidChromeUserAgent.firstMatch(profile.userAgent);
        expect(match, isNotNull, reason: profile.userAgent);
        expect(match!.group(2), profile.device.modelCode);

        previous = profile;
      }
      // Every named preset turns up, so the pick really is spread out.
      expect(seenDevices, RandomDeviceProfile.devices.toSet());
    });

    test('never pairs a new Android release with an older Chrome', () {
      expect(
        RandomDeviceProfile.chromeMajorsFor(AndroidOsVersion.android14),
        ChromeMilestones.presets,
      );
      expect(
        RandomDeviceProfile.chromeMajorsFor(AndroidOsVersion.android15),
        [130, 135, 140],
      );
      expect(
        RandomDeviceProfile.chromeMajorsFor(AndroidOsVersion.android16),
        [140],
      );
      for (final version in AndroidOsVersion.values) {
        expect(RandomDeviceProfile.chromeMajorsFor(version), isNotEmpty);
      }
    });

    test('never repeats the previous User-Agent', () {
      final random = Random(3);
      var previous = RandomDeviceProfile.next(random);
      for (var i = 0; i < 500; i++) {
        final profile = RandomDeviceProfile.next(random, previous: previous);
        expect(profile.userAgent, isNot(previous.userAgent));
        previous = profile;
      }
    });
  });

  group('BrowserViewModel random device profile', () {
    test('is off by default and leaves the fixed profile alone', () async {
      final viewModel = createViewModel(
        profiles: InMemoryDeviceProfileRepository(active: _pixelProfile),
      );
      await viewModel.initialize();
      await viewModel.navigateToInput('example.com');
      await viewModel.navigateToInput('example.org');

      expect(viewModel.randomDeviceProfileEnabled, isFalse);
      expect(
        factory.engines['tab-1']!.requestUserAgents,
        [_pixelProfile.userAgent, _pixelProfile.userAgent],
      );
      viewModel.dispose();
    });

    test('every visit is requested as a different device', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      await viewModel.setRandomDeviceProfile(true);
      final engine = factory.engines['tab-1']!;

      // The same site four times: typed twice, reloaded, typed again.
      await viewModel.navigateToInput('example.com');
      await viewModel.navigateToInput('example.com');
      await viewModel.executeCommand(NavigationCommand.reload);
      await viewModel.navigateToInput('example.com');

      final userAgents = engine.requestUserAgents;
      expect(userAgents, hasLength(4));
      for (var i = 0; i < userAgents.length; i++) {
        expect(userAgents[i], matches(_androidChromeUserAgent));
        if (i > 0) expect(userAgents[i], isNot(userAgents[i - 1]));
      }
      // The engine carries the profile of the visit that is on screen,
      // Client Hints included.
      expect(viewModel.activeDeviceProfile!.userAgent, userAgents.last);
      expect(engine.userAgentOverride, userAgents.last);
      expect(
        engine.clientHintsOverride,
        viewModel.activeDeviceProfile!.clientHints,
      );
      viewModel.dispose();
    });

    test('pages opened from links stay on the visit profile', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      await viewModel.setRandomDeviceProfile(true);
      await viewModel.navigateToInput('example.com');
      final engine = factory.engines['tab-1']!;
      final visitUserAgent = engine.userAgentOverride;

      // The page navigates on its own; the browser did not start a visit.
      engine.emit(PageStartedEvent(Uri.parse('https://example.com/next')));
      engine.emit(
        PageFinishedEvent(
          url: Uri.parse('https://example.com/next'),
          title: 'Next',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await viewModel.executeCommand(NavigationCommand.back);

      expect(engine.userAgentOverride, visitUserAgent);
      viewModel.dispose();
    });

    test('turning it on re-requests open pages as a random device', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      await viewModel.navigateToInput('example.com');
      final engine = factory.engines['tab-1']!;

      await viewModel.setRandomDeviceProfile(true);

      expect(engine.requestUserAgents.first, FakeBrowserEngine.defaultUserAgent);
      expect(engine.requestUserAgents.last, matches(_androidChromeUserAgent));
      expect(engine.loadedUris, hasLength(2));
      viewModel.dispose();
    });

    test('each tab gets its own profile', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      await viewModel.setRandomDeviceProfile(true);
      await viewModel.navigateToInput('example.com');
      await viewModel.createTab(initialUrl: 'example.org');

      final first = factory.engines['tab-1']!;
      final second = factory.engines['tab-2']!;
      expect(second.requestUserAgents.single, matches(_androidChromeUserAgent));
      expect(viewModel.activeDeviceProfile!.userAgent, second.userAgentOverride);

      // A visit in the second tab does not touch the first tab's identity.
      final firstUserAgent = first.userAgentOverride;
      await viewModel.navigateToInput('example.net');
      expect(first.userAgentOverride, firstUserAgent);

      viewModel.switchTab('tab-1');
      expect(viewModel.activeDeviceProfile!.userAgent, firstUserAgent);
      viewModel.dispose();
    });

    test('turning it off brings back the fixed profile', () async {
      final repository = InMemoryDeviceProfileRepository(active: _pixelProfile);
      final viewModel = createViewModel(profiles: repository);
      await viewModel.initialize();
      await viewModel.setRandomDeviceProfile(true);
      await viewModel.navigateToInput('example.com');

      await viewModel.setRandomDeviceProfile(false);

      final engine = factory.engines['tab-1']!;
      expect(viewModel.activeDeviceProfile, _pixelProfile);
      expect(engine.userAgentOverride, _pixelProfile.userAgent);
      expect(engine.clientHintsOverride, _pixelProfile.clientHints);
      // The open page was re-requested with it, and later visits keep it.
      expect(engine.requestUserAgents.last, _pixelProfile.userAgent);
      await viewModel.navigateToInput('example.org');
      expect(engine.requestUserAgents.last, _pixelProfile.userAgent);
      // Random profiles never replaced the stored selection.
      expect(await repository.loadActive(), _pixelProfile);
      viewModel.dispose();
    });

    test('choosing a fixed profile or the default ends random mode', () async {
      final repository = InMemoryDeviceProfileRepository();
      final viewModel = createViewModel(profiles: repository);
      await viewModel.initialize();
      await viewModel.setRandomDeviceProfile(true);
      await viewModel.navigateToInput('example.com');
      final engine = factory.engines['tab-1']!;

      await viewModel.applyDeviceProfile(_pixelProfile);
      expect(viewModel.randomDeviceProfileEnabled, isFalse);
      expect(await repository.loadRandomizeEachVisit(), isFalse);
      expect(engine.userAgentOverride, _pixelProfile.userAgent);
      await viewModel.navigateToInput('example.org');
      expect(engine.requestUserAgents.last, _pixelProfile.userAgent);

      await viewModel.setRandomDeviceProfile(true);
      await viewModel.resetDeviceProfile();
      expect(viewModel.randomDeviceProfileEnabled, isFalse);
      expect(engine.userAgentOverride, isNull);
      viewModel.dispose();
    });

    test('survives a restart and applies before the first request', () async {
      final repository = InMemoryDeviceProfileRepository();
      final first = createViewModel(profiles: repository);
      await first.initialize();
      await first.setRandomDeviceProfile(true);
      first.dispose();

      final second = createViewModel(profiles: repository);
      await second.initialize();
      expect(second.randomDeviceProfileEnabled, isTrue);
      expect(
        factory.engines['tab-1']!.userAgentOverride,
        matches(_androidChromeUserAgent),
      );
      await second.navigateToInput('example.com');
      expect(
        factory.engines['tab-1']!.requestUserAgents.single,
        matches(_androidChromeUserAgent),
      );
      second.dispose();
    });

    test('does nothing where device profiles are unsupported', () async {
      final viewModel = createViewModel(
        profiles: InMemoryDeviceProfileRepository(randomizeEachVisit: true),
        supportsDeviceProfiles: false,
      );
      await viewModel.initialize();
      await viewModel.setRandomDeviceProfile(true);
      await viewModel.navigateToInput('example.com');

      expect(viewModel.randomDeviceProfileEnabled, isFalse);
      expect(
        factory.engines['tab-1']!.requestUserAgents.single,
        FakeBrowserEngine.defaultUserAgent,
      );
      viewModel.dispose();
    });
  });

  group('SharedPrefsDeviceProfileRepository random mode', () {
    test('is off until saved and persists across instances', () async {
      SharedPreferences.setMockInitialValues({});
      expect(
        await SharedPrefsDeviceProfileRepository().loadRandomizeEachVisit(),
        isFalse,
      );
      await SharedPrefsDeviceProfileRepository().saveRandomizeEachVisit(true);
      expect(
        await SharedPrefsDeviceProfileRepository().loadRandomizeEachVisit(),
        isTrue,
      );
    });
  });

  group('Device Profile screen random switch', () {
    testWidgets('turns random mode on and off', (WidgetTester tester) async {
      final viewModel = createViewModel();
      await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
      await tester.pumpAndSettle();
      await viewModel.navigateToInput('example.com');
      await tester.pumpAndSettle();

      // Open Settings → Device Profile (the popup itself overflows with the
      // test font, so its action is invoked directly).
      tester
          .widget<PopupMenuButton<BrowserMenuOption>>(
            find.byKey(const ValueKey<String>('browser_menu_btn')),
          )
          .onSelected!(BrowserMenuOption.openSettings);
      await tester.pumpAndSettle();
      final tile = find.byKey(const ValueKey<String>('device_profile_tile'));
      await tester.scrollUntilVisible(
        tile,
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(DeviceProfileScreen), findsOneWidget);
      expect(find.text('Faol profil'), findsOneWidget);

      final randomSwitch =
          find.byKey(const ValueKey<String>('random_profile_switch'));
      await tester.tap(randomSwitch);
      await tester.pumpAndSettle();

      expect(viewModel.randomDeviceProfileEnabled, isTrue);
      expect(find.text('Faol profil · tasodifiy'), findsOneWidget);
      final engine = factory.engines['tab-1']!;
      // The card shows the profile and the UA the engine really reports.
      expect(
        find.text(viewModel.activeDeviceProfile!.displayName),
        findsWidgets,
      );
      expect(find.text(engine.userAgentOverride!), findsWidgets);

      await tester.tap(randomSwitch);
      await tester.pumpAndSettle();

      expect(viewModel.randomDeviceProfileEnabled, isFalse);
      expect(find.text('Faol profil'), findsOneWidget);
      expect(engine.userAgentOverride, isNull);
    });
  });
}
