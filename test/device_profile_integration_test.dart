import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/enums/device_profile_enums.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/device_profile_screen.dart';

import 'support/fake_browser_engine.dart';

const String _s24UltraAndroid15Chrome130 =
    'Mozilla/5.0 (Linux; Android 15; SM-S928B) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36';

const DeviceProfile _pixelProfile = DeviceProfile(
  id: 'dp-pixel',
  name: 'Pixel',
  device: AndroidDevice.pixel8,
  androidVersion: AndroidOsVersion.android14,
  chromeMajor: 125,
);

void main() {
  BrowserViewModel createViewModel(
    FakeBrowserEngineFactory factory, {
    InMemoryDeviceProfileRepository? profiles,
    bool? supportsDeviceProfiles,
  }) {
    return BrowserViewModel(
      engineFactory: factory,
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
      deviceProfileRepository: profiles ?? InMemoryDeviceProfileRepository(),
      externalLinkLauncher: FakeExternalLinkLauncher(),
      supportsDeviceProfiles: supportsDeviceProfiles,
    );
  }

  group('BrowserViewModel device profiles', () {
    test('uses the engine default User-Agent until a profile is applied',
        () async {
      final factory = FakeBrowserEngineFactory();
      final viewModel = createViewModel(factory);
      await viewModel.initialize();

      expect(viewModel.activeDeviceProfile, isNull);
      expect(viewModel.userAgentOverride, isNull);
      expect(factory.engines['tab-1']!.userAgentOverride, isNull);
      expect(factory.engines['tab-1']!.clientHintsOverride, isNull);
      expect(
        await viewModel.readEffectiveUserAgent(),
        FakeBrowserEngine.defaultUserAgent,
      );
      viewModel.dispose();
    });

    test('restores the persisted profile before the first tab loads anything',
        () async {
      final factory = FakeBrowserEngineFactory();
      final viewModel = createViewModel(
        factory,
        profiles: InMemoryDeviceProfileRepository(active: _pixelProfile),
      );
      await viewModel.initialize();
      await viewModel.navigateToInput('example.com');

      expect(viewModel.activeDeviceProfile, _pixelProfile);
      expect(
        factory.engines['tab-1']!.requestUserAgents,
        [_pixelProfile.userAgent],
      );
      expect(
        factory.engines['tab-1']!.clientHintsOverride,
        _pixelProfile.clientHints,
      );
      viewModel.dispose();
    });

    test('applies a profile to open tabs, reloads loaded pages, and new tabs',
        () async {
      final factory = FakeBrowserEngineFactory();
      final repository = InMemoryDeviceProfileRepository();
      final viewModel = createViewModel(factory, profiles: repository);
      await viewModel.initialize();
      await viewModel.navigateToInput('example.com');
      await viewModel.createTab(); // tab-2 stays on the start page

      await viewModel.applyDeviceProfile(_pixelProfile, saveToLibrary: true);

      final loadedTab = factory.engines['tab-1']!;
      final blankTab = factory.engines['tab-2']!;
      expect(loadedTab.userAgentOverride, _pixelProfile.userAgent);
      expect(blankTab.userAgentOverride, _pixelProfile.userAgent);
      expect(loadedTab.clientHintsOverride, _pixelProfile.clientHints);
      expect(blankTab.clientHintsOverride, _pixelProfile.clientHints);
      // The already loaded page is re-requested with the new User-Agent...
      expect(loadedTab.requestUserAgents, [
        FakeBrowserEngine.defaultUserAgent,
        _pixelProfile.userAgent,
      ]);
      // ...while a tab without a page is not navigated anywhere.
      expect(blankTab.loadedUris, isEmpty);

      await viewModel.createTab(initialUrl: 'flutter.dev');
      expect(
        factory.engines['tab-3']!.requestUserAgents,
        [_pixelProfile.userAgent],
      );
      expect(
        factory.engines['tab-3']!.clientHintsOverride,
        _pixelProfile.clientHints,
      );

      expect(await repository.loadActive(), _pixelProfile);
      expect(await repository.getSaved(), [_pixelProfile]);
      expect(viewModel.savedDeviceProfiles, [_pixelProfile]);
      viewModel.dispose();
    });

    test('re-applying the same profile does not reload pages again', () async {
      final factory = FakeBrowserEngineFactory();
      final viewModel = createViewModel(factory);
      await viewModel.initialize();
      await viewModel.navigateToInput('example.com');

      await viewModel.applyDeviceProfile(_pixelProfile);
      await viewModel.applyDeviceProfile(_pixelProfile);

      expect(factory.engines['tab-1']!.loadedUris.length, 2);
      viewModel.dispose();
    });

    test('reset restores the engine default and keeps saved profiles',
        () async {
      final factory = FakeBrowserEngineFactory();
      final repository = InMemoryDeviceProfileRepository();
      final viewModel = createViewModel(factory, profiles: repository);
      await viewModel.initialize();
      await viewModel.navigateToInput('example.com');
      await viewModel.applyDeviceProfile(_pixelProfile, saveToLibrary: true);

      await viewModel.resetDeviceProfile();

      final engine = factory.engines['tab-1']!;
      expect(viewModel.activeDeviceProfile, isNull);
      expect(engine.userAgentOverride, isNull);
      expect(engine.clientHintsOverride, isNull);
      expect(engine.requestUserAgents.last, FakeBrowserEngine.defaultUserAgent);
      expect(await repository.loadActive(), isNull);
      expect(viewModel.savedDeviceProfiles, [_pixelProfile]);

      await viewModel.deleteSavedDeviceProfile(_pixelProfile.id);
      expect(viewModel.savedDeviceProfiles, isEmpty);
      viewModel.dispose();
    });

    test('a custom User-Agent drops Client Hints left by a previous profile',
        () async {
      final factory = FakeBrowserEngineFactory();
      final viewModel = createViewModel(factory);
      await viewModel.initialize();
      await viewModel.applyDeviceProfile(_pixelProfile);
      expect(factory.engines['tab-1']!.clientHintsOverride, isNotNull);

      await viewModel.applyDeviceProfile(
        _pixelProfile.copyWith(id: 'dp-custom', customUserAgent: 'My/1.0'),
      );

      expect(factory.engines['tab-1']!.userAgentOverride, 'My/1.0');
      expect(factory.engines['tab-1']!.clientHintsOverride, isNull);
      viewModel.dispose();
    });

    test('never spoofs an Android identity on non-Android platforms',
        () async {
      final factory = FakeBrowserEngineFactory();
      final viewModel = createViewModel(
        factory,
        profiles: InMemoryDeviceProfileRepository(active: _pixelProfile),
        supportsDeviceProfiles: false,
      );
      await viewModel.initialize();
      await viewModel.applyDeviceProfile(_pixelProfile);

      expect(viewModel.activeDeviceProfile, isNull);
      expect(factory.engines['tab-1']!.userAgentOverride, isNull);
      expect(factory.engines['tab-1']!.clientHintsOverride, isNull);
      viewModel.dispose();
    });

    test('defaults to Android-only support', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final iosViewModel = createViewModel(FakeBrowserEngineFactory());
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final androidViewModel = createViewModel(FakeBrowserEngineFactory());
      debugDefaultTargetPlatformOverride = null;

      expect(iosViewModel.supportsDeviceProfiles, isFalse);
      expect(androidViewModel.supportsDeviceProfiles, isTrue);
      iosViewModel.dispose();
      androidViewModel.dispose();
    });
  });

  group('Settings → Device Profile screen', () {
    Future<void> openDeviceProfileScreen(WidgetTester tester) async {
      // Select "Sozlamalar" from the toolbar menu. The popup itself is not
      // opened because its labels overflow with the fixed-width test font.
      tester
          .widget<PopupMenuButton<BrowserMenuOption>>(
            find.byKey(const ValueKey<String>('browser_menu_btn')),
          )
          .onSelected!(BrowserMenuOption.openSettings);
      await tester.pumpAndSettle();
      final tile = find.byKey(const ValueKey<String>('device_profile_tile'));
      await tester.scrollUntilVisible(tile, 120,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    String previewText(WidgetTester tester) => tester
        .widget<SelectableText>(
          find.byKey(const ValueKey<String>('ua_preview_text')),
        )
        .data!;

    Future<void> tapVisible(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('builds, previews, saves, re-applies, and resets a profile', (
      WidgetTester tester,
    ) async {
      final factory = FakeBrowserEngineFactory();
      final repository = InMemoryDeviceProfileRepository();
      final viewModel = createViewModel(factory, profiles: repository);

      await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
      await tester.pumpAndSettle();
      await viewModel.navigateToInput('example.com');
      await tester.pumpAndSettle();

      await openDeviceProfileScreen(tester);
      expect(find.text('Qurilma profili'), findsWidgets);
      expect(find.text('Standart (WebView User-Agent)'), findsOneWidget);
      expect(find.text(FakeBrowserEngine.defaultUserAgent), findsOneWidget);

      // Device model.
      await tester.tap(find.byKey(const ValueKey<String>('device_model_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Samsung Galaxy S24 Ultra').last);
      await tester.pumpAndSettle();
      // Android and Chrome versions.
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('android_15')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('chrome_130')),
      );
      expect(previewText(tester), _s24UltraAndroid15Chrome130);

      // Nothing is applied until the profile is saved.
      expect(factory.engines['tab-1']!.userAgentOverride, isNull);

      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('save_profile_btn')),
      );
      final engine = factory.engines['tab-1']!;
      expect(engine.userAgentOverride, _s24UltraAndroid15Chrome130);
      expect(engine.requestUserAgents.last, _s24UltraAndroid15Chrome130);
      expect(viewModel.savedDeviceProfiles.single.userAgent,
          _s24UltraAndroid15Chrome130);
      expect((await repository.loadActive())?.userAgent,
          _s24UltraAndroid15Chrome130);

      // Saving the identical profile again must not duplicate it.
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('save_profile_btn')),
      );
      expect(viewModel.savedDeviceProfiles.length, 1);

      // Reset to default.
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('reset_profile_btn')),
      );
      expect(viewModel.activeDeviceProfile, isNull);
      expect(engine.userAgentOverride, isNull);

      // Reuse the saved profile.
      final savedId = viewModel.savedDeviceProfiles.single.id;
      await tapVisible(
        tester,
        find.byKey(ValueKey<String>('saved_profile_$savedId')),
      );
      expect(engine.userAgentOverride, _s24UltraAndroid15Chrome130);
      // The form (scrolled out of view above) is refilled from the profile.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('ua_preview_text')),
        -200,
        scrollable: find
            .descendant(
              of: find.byType(DeviceProfileScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(previewText(tester), _s24UltraAndroid15Chrome130);
    });

    testWidgets('supports a manual Chrome version and a custom User-Agent', (
      WidgetTester tester,
    ) async {
      final factory = FakeBrowserEngineFactory();
      final viewModel = createViewModel(factory);

      await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
      await tester.pumpAndSettle();
      await openDeviceProfileScreen(tester);

      FilledButton saveButton() => tester.widget<FilledButton>(
            find.byKey(const ValueKey<String>('save_profile_btn')),
          );

      // Manual Chrome version: invalid input blocks saving.
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('chrome_manual')),
      );
      final manualInput =
          find.byKey(const ValueKey<String>('chrome_manual_input'));
      await tester.enterText(manualInput, '13');
      await tester.pumpAndSettle();
      expect(saveButton().onPressed, isNull);

      await tester.enterText(manualInput, '131');
      await tester.pumpAndSettle();
      expect(
        previewText(tester),
        'Mozilla/5.0 (Linux; Android 14; SM-S921B) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
      );
      expect(saveButton().onPressed, isNotNull);

      // Custom User-Agent takes over the preview and the applied value.
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('custom_ua_switch')),
      );
      expect(saveButton().onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_ua_input')),
        'MyBrowser/2.0 (Android)',
      );
      await tester.pumpAndSettle();
      // The preview sits above the input and may have scrolled out of view.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('ua_preview_text')),
        -200,
        scrollable: find
            .descendant(
              of: find.byType(DeviceProfileScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(previewText(tester), 'MyBrowser/2.0 (Android)');

      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('save_profile_btn')),
      );
      expect(
        factory.engines['tab-1']!.userAgentOverride,
        'MyBrowser/2.0 (Android)',
      );
      expect(viewModel.activeDeviceProfile?.hasCustomUserAgent, isTrue);
    });
  });
}
