// On-device check of how the app's real browser engine handles server
// responses: Gecko on Android.
//
//   flutter test integration_test/server_response_test.dart -d <device-id>
//
// An HTTP server inside the test answers with a fixture page (200) and with
// redirects (302), so the results do not depend on any outside site. The page
// measures its own layout and posts it back to the server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mini_browser/data/engines/gecko_browser_engine.dart';
import 'package:mini_browser/data/platform/android_external_link_bridge.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

const List<String> _choices = [
  'Нафақа ёшига етмаган фуқаро',
  'Нафақа ёшидаги фуқаро',
  'ИИВ ходими',
];

final String _surveyHtml = '''
<!doctype html><html lang="uz"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>APK qo'riqchi</title></head><body>
<h1>APK qo'riqchi</h1><p>Ўзингизга мос бандни танланг</p>
${[for (final c in _choices) '<p><a class="choice" href="/ok">$c</a></p>'].join()}
<script>
addEventListener('load', function () {
  fetch('/report', { method: 'POST', body: JSON.stringify({
    title: document.title,
    heading: document.querySelector('h1').innerText,
    // Only what takes up space inside the viewport.
    choices: Array.from(document.querySelectorAll('.choice')).filter(function (e) {
      var r = e.getBoundingClientRect();
      return r.width > 0 && r.height > 0 && r.bottom <= innerHeight;
    }).map(function (e) { return e.innerText; }),
    userAgent: navigator.userAgent
  }) });
});
</script></body></html>''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late HttpServer server;
  late String origin;
  Map<String, Object?>? report;
  late Map<String, String?> requestHeaders;
  late BrowserViewModel viewModel;

  setUp(() async {
    report = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    origin = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      final response = request.response;
      switch (request.uri.path) {
        case '/survey':
          requestHeaders = {
            for (final name in ['user-agent', 'x-requested-with'])
              name: request.headers.value(name),
          };
          response.headers.contentType = ContentType.html;
          response.add(utf8.encode(_surveyHtml));
        case '/report':
          final body = await utf8.decoder.bind(request).join();
          report = (jsonDecode(body) as Map).cast<String, Object?>();
        case '/to-survey':
          await response.redirect(Uri.parse('/survey'));
          return;
        case '/to-store':
          await response.redirect(Uri.parse('market://details?id=a.b'));
          return;
        case '/chain':
          await response.redirect(Uri.parse('/to-store'));
          return;
        default:
          response.statusCode = HttpStatus.notFound;
      }
      await response.close();
    });
    viewModel = BrowserViewModel(
      engineFactory: const GeckoBrowserEngineFactory(),
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
      externalLinkLauncher: AndroidExternalLinkBridge.instance,
    );
  });

  tearDown(() => server.close(force: true));

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Late events must not undo the state either.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue, reason: 'state not reached: ${viewModel.activeTab}');
  }

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
    await pumpUntil(tester, () => viewModel.isInitialized);
  }

  final banner = find.byKey(const ValueKey<String>('server_redirect_banner'));

  bool loaded(String path) =>
      viewModel.activeTab.status == BrowserLoadStatus.loaded &&
      viewModel.activeTab.url == Uri.parse('$origin$path') &&
      viewModel.activeTab.title == "APK qo'riqchi";

  for (final path in ['/survey', '/to-survey']) {
    testWidgets('renders the 200 HTML page requested through $path', (
      tester,
    ) async {
      await start(tester);
      await viewModel.navigateToInput('$origin$path');
      await pumpUntil(tester, () => loaded('/survey'));

      await pumpUntil(tester, () => report != null);

      expect(report!['title'], "APK qo'riqchi");
      expect(report!['heading'], "APK qo'riqchi");
      expect(report!['choices'], _choices);
      // The bundled engine speaks for itself, not for Android's WebView.
      expect(report!['userAgent'], contains('Gecko/'));
      expect(requestHeaders['user-agent'], report!['userAgent']);
      expect(requestHeaders['x-requested-with'], isNull);
      expect(banner, findsNothing);
    });
  }

  for (final path in ['/to-store', '/chain']) {
    testWidgets('explains the 302 to a store requested through $path', (
      tester,
    ) async {
      await start(tester);
      await viewModel.navigateToInput('$origin$path');
      await pumpUntil(tester, () => viewModel.activeRedirectNotice != null);

      expect(
        viewModel.activeRedirectNotice?.originalUrl,
        Uri.parse('$origin$path'),
      );
      expect(banner, findsOneWidget);
      expect(viewModel.activeTab.status, BrowserLoadStatus.loaded);

      // The next page that loads normally carries no stale explanation.
      await viewModel.navigateToInput('$origin/survey');
      await pumpUntil(tester, () => loaded('/survey'));
      expect(banner, findsNothing);
    });
  }
}
