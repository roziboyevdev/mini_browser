import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

import 'support/fake_browser_engine.dart';

void main() {
  BrowserViewModel createViewModel(FakeBrowserEngineFactory factory) {
    return BrowserViewModel(
      engineFactory: factory,
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
      deviceProfileRepository: InMemoryDeviceProfileRepository(),
      externalLinkLauncher: FakeExternalLinkLauncher(),
    );
  }

  testWidgets('navigates via omnibox, updates bookmark, and switches tabs', (
    WidgetTester tester,
  ) async {
    final factory = FakeBrowserEngineFactory();
    final viewModel = createViewModel(factory);

    await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
    await tester.pumpAndSettle();

    expect(find.text('Mini Browser'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(viewModel.settings.privacyMode, PrivacyMode.ephemeral);
    expect(factory.engines['tab-1']?.clearCount, 1);

    final addressInput = find.byKey(const ValueKey<String>('address_input'));
    await tester.enterText(addressInput, 'example.com');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();

    expect(
      factory.engines['tab-1']?.loadedUris.last,
      Uri.parse('https://example.com'),
    );
    expect(find.text('FakeWebView(tab-1)'), findsOneWidget);
    expect(viewModel.history, isEmpty);

    await tester.tap(find.byKey(const ValueKey<String>('burn_session_btn')));
    await tester.pumpAndSettle();
    expect(factory.engines['tab-1']?.clearCount, 2);
    expect(viewModel.activeTab.isHomePage, isTrue);

    await viewModel.updatePrivacyMode(PrivacyMode.standard);
    await viewModel.navigateToInput('example.com');
    await tester.pumpAndSettle();
    expect(viewModel.history.length, 1);

    // The bookmark star lives in the overflow menu's action row, as in Chrome.
    await tester.tap(find.byKey(const ValueKey<String>('browser_menu_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('bookmark_toggle_btn')));
    await tester.pumpAndSettle();
    expect(viewModel.isActiveTabBookmarked, isTrue);

    await tester.tap(find.byKey(const ValueKey<String>('tab_switcher_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('new_tab_sheet_btn')));
    await tester.pumpAndSettle();

    expect(viewModel.tabCount, 2);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Mini Browser'), findsOneWidget);
  });

  testWidgets('first tap on the omnibox keeps the keyboard connected', (
    WidgetTester tester,
  ) async {
    final factory = FakeBrowserEngineFactory();
    await tester.pumpWidget(
      MiniBrowserApp(viewModel: createViewModel(factory)),
    );
    await tester.pumpAndSettle();

    // Focusing hides the buttons around the field; the field itself must
    // survive that, or its text input connection is lost.
    final field = find.byKey(const ValueKey<String>('address_input'));
    final stateBefore = tester.state(field);
    await tester.tap(field);
    await tester.pumpAndSettle();

    expect(tester.state(field), same(stateBefore));
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('displays error overlay and recovers on retry', (
    WidgetTester tester,
  ) async {
    final factory = FakeBrowserEngineFactory();
    final viewModel = createViewModel(factory);

    await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
    await tester.pumpAndSettle();

    await viewModel.navigateToInput('https://example.org');
    await tester.pumpAndSettle();

    factory.engines['tab-1']?.emit(const NavigationErrorEvent('Timeout'));
    await tester.pumpAndSettle();

    expect(find.text('Sahifa yuklanmadi'), findsOneWidget);
    expect(find.text('Timeout'), findsOneWidget);

    await tester.tap(find.text('Qayta urinish'));
    await tester.pumpAndSettle();

    expect(find.text('Sahifa yuklanmadi'), findsNothing);
    expect(viewModel.activeTab.status, BrowserLoadStatus.loaded);
  });
}
