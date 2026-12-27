import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/server_redirect_notice.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

import 'support/fake_browser_engine.dart';

final Uri _page = Uri.parse('https://example.com/r/1');
final Uri _store = Uri.parse(
  'https://play.google.com/store/apps/details?id=com.example.app',
);

void main() {
  late FakeBrowserEngineFactory factory;

  BrowserViewModel createViewModel() {
    factory = FakeBrowserEngineFactory();
    return BrowserViewModel(
      engineFactory: factory,
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
      externalLinkLauncher: FakeExternalLinkLauncher(),
    );
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  /// Replays what the engine reports when the server answers 302 → store.
  void emitStoreRedirect(FakeBrowserEngine engine) {
    engine
      ..emit(PageStartedEvent(_page))
      ..emit(ServerRedirectEvent(from: _page, to: _store))
      ..emit(PageStartedEvent(_store))
      ..emit(PageFinishedEvent(url: _store, title: 'Google Play'));
  }

  group('ServerRedirectNotice.appliesTo', () {
    test('covers web and app links of a store', () {
      for (final to in [
        '$_store',
        'market://details?id=com.example.app',
        'intent://details?id=a.b#Intent;scheme=market;'
            'package=com.android.vending;end',
        'https://apps.apple.com/app/id1',
      ]) {
        expect(
          ServerRedirectNotice.appliesTo(from: _page, to: Uri.parse(to)),
          isTrue,
          reason: to,
        );
      }
    });

    test('stays silent for ordinary redirects and inside the store', () {
      for (final (from, to) in [
        ('http://example.com', 'https://example.com'),
        ('https://example.com', 'https://accounts.google.com/signin'),
        ('https://example.com', 'https://example.com/play.google.com'),
        ('https://example.com', 'tel:0000'),
        ('https://play.google.com/store', '$_store'),
      ]) {
        expect(
          ServerRedirectNotice.appliesTo(
            from: Uri.parse(from),
            to: Uri.parse(to),
          ),
          isFalse,
          reason: '$from → $to',
        );
      }
    });
  });

  group('BrowserViewModel server redirects', () {
    test('explains a store redirect and still follows it', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      emitStoreRedirect(factory.engines['tab-1']!);
      await settle();

      expect(viewModel.activeRedirectNotice?.originalUrl, _page);
      expect(viewModel.activeRedirectNotice?.targetUrl, _store);
      expect(viewModel.activeTab.url, _store);
      expect(viewModel.activeTab.status, BrowserLoadStatus.loaded);
      viewModel.dispose();
    });

    test('says nothing about an ordinary redirect or a plain page', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      final next = Uri.parse('https://example.com/r/2');
      factory.engines['tab-1']!
        ..emit(PageStartedEvent(_page))
        ..emit(ServerRedirectEvent(from: _page, to: next))
        ..emit(PageStartedEvent(next));
      await settle();
      expect(viewModel.activeRedirectNotice, isNull);

      await viewModel.navigateToInput('$_store');
      await settle();
      expect(viewModel.activeRedirectNotice, isNull);
      viewModel.dispose();
    });

    test('belongs to its tab and ends when the tab moves on', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      final engine = factory.engines['tab-1']!;
      emitStoreRedirect(engine);
      await settle();

      await viewModel.createTab();
      expect(viewModel.activeRedirectNotice, isNull);
      viewModel.switchTab('tab-1');
      expect(viewModel.activeRedirectNotice, isNotNull);

      // Following a link away from the store.
      engine.emit(PageStartedEvent(Uri.parse('https://example.org')));
      await settle();
      expect(viewModel.activeRedirectNotice, isNull);

      // Going home.
      emitStoreRedirect(engine);
      await settle();
      await viewModel.executeCommand(NavigationCommand.home);
      expect(viewModel.activeRedirectNotice, isNull);
      viewModel.dispose();
    });
  });

  testWidgets('banner names the site and closes', (WidgetTester tester) async {
    final viewModel = createViewModel();
    await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
    await tester.pumpAndSettle();
    final engine = factory.engines['tab-1']!;
    final banner = find.byKey(const ValueKey<String>('server_redirect_banner'));

    emitStoreRedirect(engine);
    // The store page asks to open its app at the same time.
    engine.emit(const ExternalLinkRequestedEvent('market://details?id=a.b'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(banner, findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('external_link_banner')),
      findsOneWidget,
    );
    expect(find.textContaining('example.com sahifa o‘rniga'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('server_redirect_dismiss_btn')),
    );
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
  });
}
