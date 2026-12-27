import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/data/platform/android_external_link_bridge.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/abstractions/external_link_launcher.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/events/browser_navigation_event.dart';
import 'package:mini_browser/domain/models/external_link_request.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

import 'support/fake_browser_engine.dart';

const String _playIntent =
    'intent://play.google.com/store/apps/details?id=com.example.app'
    '&pcampaignid=web_auto_redirect#Intent;scheme=https;'
    'package=com.android.vending;end';

void main() {
  late FakeBrowserEngineFactory factory;
  late FakeExternalLinkLauncher launcher;

  BrowserViewModel createViewModel() {
    factory = FakeBrowserEngineFactory();
    launcher = FakeExternalLinkLauncher();
    return BrowserViewModel(
      engineFactory: factory,
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
      externalLinkLauncher: launcher,
    );
  }

  /// Lets broadcast engine events reach the view model.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('ExternalLinkRequest.targetLabel', () {
    test('names the target package or host of an intent link', () {
      expect(
        const ExternalLinkRequest(tabId: 't', url: _playIntent).targetLabel,
        'com.android.vending',
      );
      expect(
        const ExternalLinkRequest(
          tabId: 't',
          url: 'intent://example.com/path#Intent;scheme=https;end',
        ).targetLabel,
        'example.com',
      );
    });

    test('tells app links from pages the browser can show', () {
      for (final link in [_playIntent, 'market://details?id=a.b', 'tel:0000']) {
        expect(ExternalLinkRequest.isExternal(Uri.parse(link)), isTrue);
      }
      for (final page in [
        'https://example.com',
        'HTTP://example.com',
        'about:blank',
        'data:text/html,hi',
      ]) {
        expect(ExternalLinkRequest.isExternal(Uri.parse(page)), isFalse);
      }
    });

    test('shows other links as they are', () {
      expect(
        const ExternalLinkRequest(
          tabId: 't',
          url: 'tel:+998000000000',
        ).targetLabel,
        'tel:+998000000000',
      );
    });
  });

  group('AndroidExternalLinkBridge.parseOutcome', () {
    test('decodes native replies', () {
      expect(
        AndroidExternalLinkBridge.parseOutcome({'outcome': 'launched'}),
        isA<ExternalLinkLaunched>(),
      );
      final fallback = AndroidExternalLinkBridge.parseOutcome({
        'outcome': 'fallback',
        'fallbackUrl': 'https://example.com/app',
      });
      expect(
        (fallback as ExternalLinkFallback).url,
        Uri.parse('https://example.com/app'),
      );
    });

    test('treats missing data and non-web fallbacks as not found', () {
      for (final reply in <Map<String, Object?>?>[
        null,
        {},
        {'outcome': 'notFound'},
        {'outcome': 'fallback'},
        {'outcome': 'fallback', 'fallbackUrl': 'intent://evil#Intent;end'},
        {'outcome': 'fallback', 'fallbackUrl': 'javascript:alert(1)'},
      ]) {
        expect(
          AndroidExternalLinkBridge.parseOutcome(reply),
          isA<ExternalLinkNotFound>(),
          reason: '$reply',
        );
      }
    });
  });

  group('BrowserViewModel external links', () {
    test('asks first and launches nothing until the user agrees', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      await viewModel.navigateToInput('play.google.com');

      factory.engines['tab-1']!.emit(
        const ExternalLinkRequestedEvent(_playIntent),
      );
      await settle();

      expect(viewModel.activeExternalLinkRequest?.url, _playIntent);
      expect(launcher.openedUrls, isEmpty);
      // The page that asked stays loaded.
      expect(viewModel.activeTab.url, Uri.parse('https://play.google.com'));
      expect(viewModel.activeTab.status, BrowserLoadStatus.loaded);

      await viewModel.openExternalLink();

      expect(launcher.openedUrls, [_playIntent]);
      expect(viewModel.activeExternalLinkRequest, isNull);
      viewModel.dispose();
    });

    test('a cancelled navigation no longer shows as loading', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      final engine = factory.engines['tab-1']!;

      // A redirect to an app link arrives while the page is still loading.
      engine.emit(PageStartedEvent(Uri.parse('https://example.com/r/1')));
      engine.emit(const ExternalLinkRequestedEvent('market://details?id=a.b'));
      await settle();

      expect(viewModel.activeTab.status, BrowserLoadStatus.loaded);
      expect(viewModel.activeExternalLinkRequest, isNotNull);
      viewModel.dispose();
    });

    test(
      'a redirect to an app link keeps showing the page still on screen',
      () async {
        final viewModel = createViewModel();
        await viewModel.initialize();
        await viewModel.navigateToInput('example.com');
        final engine = factory.engines['tab-1']!;

        engine.emit(PageStartedEvent(Uri.parse('https://short.link/r/1')));
        engine.emit(
          ExternalLinkRequestedEvent(
            'tel:0000',
            pageUrl: Uri.parse('https://example.com'),
          ),
        );
        await settle();

        expect(viewModel.activeTab.url, Uri.parse('https://example.com'));
        expect(viewModel.activeTab.status, BrowserLoadStatus.loaded);
        viewModel.dispose();
      },
    );

    test('dismissing drops the request without launching', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      factory.engines['tab-1']!.emit(
        const ExternalLinkRequestedEvent('tel:+998000000000'),
      );
      await settle();

      viewModel.dismissExternalLink();
      await viewModel.openExternalLink();

      expect(viewModel.activeExternalLinkRequest, isNull);
      expect(launcher.openedUrls, isEmpty);
      viewModel.dispose();
    });

    test(
      'loads the web fallback in the same tab when no app is installed',
      () async {
        final viewModel = createViewModel();
        await viewModel.initialize();
        launcher.outcome = ExternalLinkFallback(
          Uri.parse('https://example.com/get-app'),
        );
        factory.engines['tab-1']!.emit(
          const ExternalLinkRequestedEvent(_playIntent),
        );
        await settle();

        await viewModel.openExternalLink();

        expect(factory.engines['tab-1']!.loadedUris, [
          Uri.parse('https://example.com/get-app'),
        ]);
        expect(viewModel.activeExternalLinkRequest, isNull);
        viewModel.dispose();
      },
    );

    test('reports a missing app and does not retry it', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      launcher.outcome = const ExternalLinkNotFound();
      factory.engines['tab-1']!.emit(
        const ExternalLinkRequestedEvent(_playIntent),
      );
      await settle();

      await viewModel.openExternalLink();
      expect(viewModel.activeExternalLinkRequest?.appNotFound, isTrue);

      await viewModel.openExternalLink();
      expect(launcher.openedUrls.length, 1);
      viewModel.dispose();
    });

    test('belongs to its tab and ends with that page', () async {
      final viewModel = createViewModel();
      await viewModel.initialize();
      factory.engines['tab-1']!.emit(
        const ExternalLinkRequestedEvent(_playIntent),
      );
      await settle();

      // Hidden while another tab is in front, back when returning.
      await viewModel.createTab();
      expect(viewModel.activeExternalLinkRequest, isNull);
      viewModel.switchTab('tab-1');
      expect(viewModel.activeExternalLinkRequest, isNotNull);

      // Navigating that tab elsewhere discards the stale request.
      await viewModel.navigateToInput('example.com');
      await settle();
      expect(viewModel.activeExternalLinkRequest, isNull);

      // So does closing the tab that asked.
      factory.engines['tab-1']!.emit(
        const ExternalLinkRequestedEvent(_playIntent),
      );
      await settle();
      await viewModel.closeTab('tab-1');
      viewModel.switchTab('tab-2');
      expect(viewModel.activeExternalLinkRequest, isNull);
      viewModel.dispose();
    });
  });

  group('external link banner', () {
    testWidgets('confirms before opening and reports a missing app', (
      WidgetTester tester,
    ) async {
      final viewModel = createViewModel();
      await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
      await tester.pumpAndSettle();
      await viewModel.navigateToInput('play.google.com');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('external_link_banner')),
        findsNothing,
      );

      launcher.outcome = const ExternalLinkNotFound();
      factory.engines['tab-1']!.emit(
        const ExternalLinkRequestedEvent(_playIntent),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sahifa boshqa ilovani ochmoqchi'), findsOneWidget);
      expect(find.text('com.android.vending'), findsOneWidget);
      expect(launcher.openedUrls, isEmpty);

      await tester.tap(
        find.byKey(const ValueKey<String>('external_link_open_btn')),
      );
      await tester.pumpAndSettle();

      expect(launcher.openedUrls, [_playIntent]);
      expect(
        find.text('Bu havolani ochadigan ilova topilmadi'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('external_link_open_btn')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('external_link_dismiss_btn')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('external_link_banner')),
        findsNothing,
      );
    });
  });
}
