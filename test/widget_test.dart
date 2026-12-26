import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/abstractions/browser_engine.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

/// Test double implementing [BrowserEngine] without platform WebView channels.
final class FakeBrowserEngine implements BrowserEngine {
  FakeBrowserEngine(this.tabId);

  final String tabId;
  final StreamController<BrowserNavigationEvent> _events =
      StreamController<BrowserNavigationEvent>.broadcast();

  final List<Uri> loadedUris = [];
  bool javaScriptEnabled = true;
  int clearCount = 0;
  bool disposed = false;

  @override
  Stream<BrowserNavigationEvent> get events => _events.stream;

  void emit(BrowserNavigationEvent event) {
    if (!disposed) {
      _events.add(event);
    }
  }

  @override
  Future<void> loadUrl(Uri uri) async {
    loadedUris.add(uri);
    emit(PageStartedEvent(uri));
    emit(const ProgressChangedEvent(60));
    emit(
      NavigationHistoryStateEvent(
        canGoBack: loadedUris.length > 1,
        canGoForward: false,
      ),
    );
    emit(PageFinishedEvent(url: uri, title: 'Title for ${uri.host}'));
  }

  @override
  Future<void> goBack() async {}

  @override
  Future<void> goForward() async {}

  @override
  Future<void> reload() async {
    if (loadedUris.isNotEmpty) {
      await loadUrl(loadedUris.last);
    }
  }

  @override
  Future<void> stopLoading() async {}

  @override
  Future<void> setJavaScriptEnabled(bool enabled) async {
    javaScriptEnabled = enabled;
  }

  @override
  Future<void> clearBrowsingData() async {
    clearCount += 1;
  }

  @override
  Widget buildView({Key? key}) {
    return Container(
      key: key,
      alignment: Alignment.center,
      child: Text('FakeWebView($tabId)'),
    );
  }

  @override
  void dispose() {
    disposed = true;
    unawaited(_events.close());
  }
}

final class FakeBrowserEngineFactory implements BrowserEngineFactory {
  final Map<String, FakeBrowserEngine> engines = {};

  @override
  BrowserEngine createEngine(
    String tabId, {
    required bool javaScriptEnabled,
  }) {
    final engine = FakeBrowserEngine(tabId)
      ..javaScriptEnabled = javaScriptEnabled;
    engines[tabId] = engine;
    return engine;
  }
}

void main() {
  BrowserViewModel createViewModel(FakeBrowserEngineFactory factory) {
    return BrowserViewModel(
      engineFactory: factory,
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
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
