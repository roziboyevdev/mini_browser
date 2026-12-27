import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/device_profile_screen.dart';

import 'support/fake_browser_engine.dart';

List<DeviceProfile> _loadCatalog() {
  final raw = jsonDecode(
    File('assets/device_profiles/catalog.json').readAsStringSync(),
  ) as Map<String, Object?>;
  return (raw['profiles']! as List<Object?>)
      .map(DeviceProfile.fromJson)
      .whereType<DeviceProfile>()
      .toList();
}

void main() {
  group('BrowserViewModel profile & session lifecycle', () {
    late FakeBrowserEngineFactory factory;
    late List<DeviceProfile> catalog;
    late BrowserViewModel viewModel;

    setUp(() {
      factory = FakeBrowserEngineFactory();
      catalog = _loadCatalog();
      viewModel = BrowserViewModel(
        engineFactory: factory,
        urlResolver: const SmartUrlResolver(),
        bookmarkRepository: InMemoryBookmarkRepository(),
        historyRepository: InMemoryHistoryRepository(),
        settingsRepository: InMemorySettingsRepository(),
        deviceProfileRepository: InMemoryDeviceProfileCatalogRepository(
          initialCatalog: catalog,
        ),
        externalLinkLauncher: FakeExternalLinkLauncher(),
        random: Random(7),
      );
    });

    tearDown(() => viewModel.dispose());

    test(
      'distinguishes ordinary reload from random-mode session recreation',
      () async {
        await viewModel.initialize();
        final engine = factory.engines['tab-1']!;
        expect(viewModel.activeSessionGeneration, 1);

        await viewModel.navigateToInput('https://example.com');
        expect(engine.loadedUris.last.toString(), 'https://example.com');

        // Ordinary reload reuses existing native session.
        await viewModel.executeCommand(NavigationCommand.reload);
        expect(engine.reloadCount, 1);
        expect(engine.recreateCount, 0);
        expect(viewModel.activeSessionGeneration, 1);

        // Enable random mode (verified Chrome-only when supported) -> recreates session.
        await viewModel.setRandomDeviceProfile(true);
        final firstProfile = viewModel.activeDeviceProfile;
        expect(firstProfile, isNotNull);
        expect(
          firstProfile!.verificationStatus,
          ProfileVerificationStatus.verified,
        );
        expect(firstProfile.clientHints, isNotNull);
        expect(engine.recreateCount, 1);
        expect(viewModel.activeSessionGeneration, 2);
        expect(engine.userAgentOverride, firstProfile.userAgent);

        // Refresh while random mode is ON rotates to a new verified Chrome profile,
        // clears all ephemeral data/cache, and recreates the native session.
        await viewModel.executeCommand(NavigationCommand.reload);
        final secondProfile = viewModel.activeDeviceProfile;
        expect(secondProfile, isNotNull);
        expect(
          secondProfile!.verificationStatus,
          ProfileVerificationStatus.verified,
        );
        expect(secondProfile.clientHints, isNotNull);
        expect(secondProfile.id, isNot(firstProfile.id));
        expect(engine.recreateCount, 2);
        expect(engine.clearAllOnRecreateCount, greaterThanOrEqualTo(2));
        expect(viewModel.activeSessionGeneration, 3);
        expect(
          viewModel.profileHistory.first.trigger,
          ProfileSelectionTrigger.refresh,
        );
      },
    );

    test(
      'manual selection, reset, new test session, and JSON catalog update',
      () async {
        await viewModel.initialize();
        final engine = factory.engines['tab-1']!;
        final target = catalog.firstWhere(
          (p) => p.verificationStatus == ProfileVerificationStatus.verified,
        );

        await viewModel.applyDeviceProfile(target);
        expect(viewModel.activeDeviceProfile, target);
        expect(engine.userAgentOverride, target.userAgent);
        expect(viewModel.profileHistory.first.profileId, target.id);

        await viewModel.startNewTestSession(rotateProfile: true);
        expect(viewModel.activeSessionGeneration, 3);
        expect(viewModel.activeDeviceProfile?.id, isNot(target.id));

        await viewModel.resetDeviceProfile();
        expect(viewModel.activeDeviceProfile, isNull);
        expect(engine.userAgentOverride, isNull);
        expect(
          viewModel.profileHistory.first.trigger,
          ProfileSelectionTrigger.reset,
        );

        final extraProfileJson = jsonEncode({
          'profiles': [
            target
                .copyWith(
                  id: 'imported_pixel_10_gecko',
                  manufacturer: 'Google',
                  deviceModel: 'Pixel 10',
                  displayName: 'Pixel 10',
                  browserVersion: '136.0',
                  verificationStatus: ProfileVerificationStatus.untested,
                  userAgent: 'Mozilla/5.0 (Android 10; Mobile; rv:136.0) Gecko/136.0 Firefox/136.0',
                )
                .toJson(),
          ],
        });
        final merge = await viewModel.updateCatalogFromJson(extraProfileJson);
        expect(merge.addedCount, 1);
        final imported = viewModel.deviceCatalog.firstWhere(
          (p) => p.id == 'imported_pixel_10_gecko',
        );
        expect(imported.verificationStatus, ProfileVerificationStatus.verified);
      },
    );

    test(
      'starts with random mode enabled when configured by repository',
      () async {
        final randomByDefaultVm = BrowserViewModel(
          engineFactory: factory,
          urlResolver: const SmartUrlResolver(),
          bookmarkRepository: InMemoryBookmarkRepository(),
          historyRepository: InMemoryHistoryRepository(),
          settingsRepository: InMemorySettingsRepository(),
          deviceProfileRepository: InMemoryDeviceProfileCatalogRepository(
            initialCatalog: catalog,
            randomizeEachVisit: true,
          ),
          externalLinkLauncher: FakeExternalLinkLauncher(),
          random: Random(99),
        );
        await randomByDefaultVm.initialize();
        expect(randomByDefaultVm.randomDeviceProfileEnabled, isTrue);
        expect(randomByDefaultVm.activeDeviceProfile?.clientHints, isNotNull);
        randomByDefaultVm.dispose();
      },
    );
  });

  testWidgets('reload button opens and announces a new test session', (
    tester,
  ) async {
    final factory = FakeBrowserEngineFactory();
    final viewModel = BrowserViewModel(
      engineFactory: factory,
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
      deviceProfileRepository: InMemoryDeviceProfileCatalogRepository(
        initialCatalog: _loadCatalog(),
        randomizeEachVisit: true,
      ),
      externalLinkLauncher: FakeExternalLinkLauncher(),
      random: Random(5),
    );
    await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
    await tester.pumpAndSettle();
    await viewModel.navigateToInput('https://example.com');
    final engine = factory.engines['tab-1']!;
    engine.emit(PageFinishedEvent(url: Uri.parse('https://example.com')));
    await tester.pumpAndSettle();

    Future<void> tapReload() async {
      await tester.tap(find.byKey(const ValueKey<String>('browser_menu_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('cmd_reload')));
      await tester.pumpAndSettle();
    }

    final before = viewModel.activeDeviceProfile!;
    final generation = viewModel.activeSessionGeneration;
    await tapReload();

    final after = viewModel.activeDeviceProfile!;
    expect(after.id, isNot(before.id));
    expect(engine.userAgentOverride, after.userAgent);
    expect(
      find.text('Yangi test sessiyasi #${generation + 1}\n${after.summary}'),
      findsOneWidget,
    );

    // With random profiles off the page reloads in the same session, silently.
    await viewModel.setRandomDeviceProfile(false);
    engine.emit(PageFinishedEvent(url: Uri.parse('https://example.com')));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    final reloads = engine.reloadCount;
    await tapReload();
    expect(engine.reloadCount, reloads + 1);
    expect(find.textContaining('Yangi test sessiyasi'), findsNothing);
  });

  testWidgets(
    'DeviceProfileScreen loads dynamic catalog, filters, previews, and applies',
    (tester) async {
      final factory = FakeBrowserEngineFactory();
      final catalog = _loadCatalog();
      final viewModel = BrowserViewModel(
        engineFactory: factory,
        urlResolver: const SmartUrlResolver(),
        bookmarkRepository: InMemoryBookmarkRepository(),
        historyRepository: InMemoryHistoryRepository(),
        settingsRepository: InMemorySettingsRepository(),
        deviceProfileRepository: InMemoryDeviceProfileCatalogRepository(
          initialCatalog: catalog,
        ),
        externalLinkLauncher: FakeExternalLinkLauncher(),
        random: Random(11),
      );

      await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
      await tester.pumpAndSettle();

      // Open menu -> Sozlamalar -> Qurilma profili
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sozlamalar'));
      await tester.pumpAndSettle();
      final tileFinder = find.byKey(
        const ValueKey<String>('device_profile_tile'),
      );
      await tester.scrollUntilVisible(tileFinder, 200);
      await tester.pumpAndSettle();
      await tester.tap(tileFinder);
      await tester.pumpAndSettle();

      final profileListScrollable = find
          .descendant(
            of: find.byType(DeviceProfileScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      // The header above the catalog fills the small test screen.
      for (final target in [
        find.textContaining('Dinamik katalog'),
        find.byKey(const ValueKey<String>('filter_verified')),
      ]) {
        await tester.scrollUntilVisible(
          target,
          100,
          scrollable: profileListScrollable,
        );
        await tester.pumpAndSettle();
        expect(target, findsOneWidget);
      }
      expect(
        find.byKey(const ValueKey<String>('filter_verified')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('filter_unsupported')),
        findsOneWidget,
      );

      // Filter to Verified only
      await tester.tap(find.byKey(const ValueKey<String>('filter_verified')));
      await tester.pumpAndSettle();

      final firstVerified = viewModel.verifiedProfiles.first;
      final previewBtn = find.byKey(
        ValueKey<String>('preview_profile_${firstVerified.id}'),
      );
      await tester.scrollUntilVisible(
        previewBtn,
        200,
        scrollable: profileListScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(previewBtn);
      await tester.pumpAndSettle();

      expect(find.text(firstVerified.deviceModel), findsWidgets);
      final applyBtn = find.byKey(const ValueKey<String>('preview_apply_btn'));
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(viewModel.activeDeviceProfile?.id, firstVerified.id);

      // Scroll back up and toggle random verified-only mode
      final randomSwitch = find.byKey(
        const ValueKey<String>('random_profile_switch'),
      );
      await tester.scrollUntilVisible(
        randomSwitch,
        -200,
        scrollable: profileListScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(randomSwitch);
      await tester.pumpAndSettle();
      expect(viewModel.randomDeviceProfileEnabled, isTrue);
    },
  );
}
