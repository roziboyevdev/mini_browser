// On-device automated verification of discovered Device Profiles against the
// real Android GeckoView engine + built-in gecko_profile_ext WebExtension
// using a controlled local HTTP probe server.
//
//   flutter test integration_test/device_profile_verification_test.dart -d <device-id>
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mini_browser/data/engines/gecko_browser_engine.dart';
import 'package:mini_browser/data/platform/android_external_link_bridge.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/profile_verification_evaluator.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/main.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

const String _probeHtml = '''
<!doctype html><html><head><meta charset="utf-8"><title>Probe</title></head>
<body><h1>Profile Probe</h1>
<script>
addEventListener('load', async function () {
  var n = navigator;
  var vendor = '';
  var renderer = '';
  try {
    var c = document.createElement('canvas');
    var gl = c.getContext('webgl') || c.getContext('experimental-webgl');
    if (gl) {
      var ext = gl.getExtension('WEBGL_debug_renderer_info');
      vendor = String(gl.getParameter(ext ? ext.UNMASKED_VENDOR_WEBGL : gl.VENDOR) || '');
      renderer = String(gl.getParameter(ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER) || '');
    }
  } catch (e) {}
  var globalDiff = '';
  try {
    var f = document.createElement('iframe');
    f.style.display = 'none';
    document.body.appendChild(f);
    var base = {};
    var keys = Object.getOwnPropertyNames(f.contentWindow);
    for (var i = 0; i < keys.length; i++) base[keys[i]] = 1;
    globalDiff = Object.getOwnPropertyNames(window)
      .filter(function (k) { return !base[k]; })
      .join(',');
    f.remove();
  } catch (e) {}
  var highEntropy = null;
  if (n.userAgentData && n.userAgentData.getHighEntropyValues) {
    try {
      highEntropy = await n.userAgentData.getHighEntropyValues(['model', 'platformVersion']);
    } catch (e) {}
  }
  fetch('/report', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      navigatorUserAgent: n.userAgent,
      navigatorVendor: n.vendor,
      navigatorPlatform: n.platform,
      navigatorWebdriver: n.webdriver === true,
      navigatorMaxTouchPoints: n.maxTouchPoints,
      navigatorHardwareConcurrency: n.hardwareConcurrency,
      navigatorDeviceMemory: n.deviceMemory || null,
      hasNavigatorUserAgentData: Boolean(n.userAgentData),
      userAgentDataModel: highEntropy ? highEntropy.model : null,
      userAgentDataPlatformVersion: highEntropy ? highEntropy.platformVersion : null,
      screenWidth: screen.width,
      screenHeight: screen.height,
      devicePixelRatio: window.devicePixelRatio,
      webGlVendor: vendor,
      webGlRenderer: renderer,
      windowGlobalDiff: globalDiff
    })
  });
});
</script></body></html>
''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late HttpServer server;
  late String origin;
  Map<String, String?>? lastHeaders;
  Map<String, Object?>? lastProbeBody;

  setUp(() async {
    lastHeaders = null;
    lastProbeBody = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    origin = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      final response = request.response;
      if (request.uri.path == '/probe') {
        lastHeaders = {
          'user-agent': request.headers.value('user-agent'),
          'x-requested-with': request.headers.value('x-requested-with'),
          'sec-ch-ua': request.headers.value('sec-ch-ua'),
          'sec-ch-ua-mobile': request.headers.value('sec-ch-ua-mobile'),
          'sec-ch-ua-platform': request.headers.value('sec-ch-ua-platform'),
          'sec-ch-ua-model': request.headers.value('sec-ch-ua-model'),
          'sec-ch-ua-platform-version':
              request.headers.value('sec-ch-ua-platform-version'),
        };
        response.headers.contentType = ContentType.html;
        response.add(utf8.encode(_probeHtml));
      } else if (request.uri.path == '/report') {
        final raw = await utf8.decoder.bind(request).join();
        lastProbeBody = (jsonDecode(raw) as Map).cast<String, Object?>();
      } else {
        response.statusCode = HttpStatus.notFound;
      }
      await response.close();
    });
  });

  tearDown(() => server.close(force: true));

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 120 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue, reason: 'Timed out waiting for condition');
  }

  testWidgets(
      'verifies Chrome Client Hints + Gecko + Unsupported + Incompatible + refresh rotation on real GeckoView',
      (tester) async {
    final catalogJson =
        await rootBundle.loadString('assets/device_profiles/catalog.json');
    final decoded = jsonDecode(catalogJson) as Map<String, Object?>;
    final catalog = (decoded['profiles']! as List<Object?>)
        .map(DeviceProfile.fromJson)
        .whereType<DeviceProfile>()
        .toList();

    final viewModel = BrowserViewModel(
      engineFactory: const GeckoBrowserEngineFactory(),
      urlResolver: const SmartUrlResolver(),
      bookmarkRepository: InMemoryBookmarkRepository(),
      historyRepository: InMemoryHistoryRepository(),
      settingsRepository: InMemorySettingsRepository(),
      deviceProfileRepository: InMemoryDeviceProfileCatalogRepository(
        initialCatalog: catalog,
      ),
      externalLinkLauncher: AndroidExternalLinkBridge.instance,
      supportsDeviceProfiles: true,
      random: Random(123),
    );

    await tester.pumpWidget(MiniBrowserApp(viewModel: viewModel));
    await pumpUntil(tester, () => viewModel.isInitialized);

    final chrome124 = catalog.firstWhere(
      (p) =>
          p.browserEngine == ProfileBrowserEngine.chromium &&
          p.browserVersion == '124.0.0.0' &&
          p.clientHints != null,
    );
    final geckoFirefox = catalog.firstWhere(
      (p) =>
          p.browserEngine == ProfileBrowserEngine.gecko &&
          p.browserName == 'Firefox for Android',
    );
    final unhintedChromium = catalog.firstWhere(
      (p) =>
          p.browserEngine == ProfileBrowserEngine.chromium &&
          p.clientHints == null,
    );
    final iosWebkit = catalog.firstWhere(
      (p) => p.platformOs == 'iOS',
    );

    final expectedStatuses = {
      chrome124.id: ProfileVerificationStatus.verified,
      geckoFirefox.id: ProfileVerificationStatus.verified,
      unhintedChromium.id: ProfileVerificationStatus.unsupported,
      iosWebkit.id: ProfileVerificationStatus.incompatible,
    };

    for (final profile in [chrome124, geckoFirefox, unhintedChromium, iosWebkit]) {
      lastHeaders = null;
      lastProbeBody = null;

      await viewModel.applyDeviceProfile(profile);
      await viewModel.navigateToInput('$origin/probe?p=${profile.id}');
      await pumpUntil(
        tester,
        () => lastHeaders != null && lastProbeBody != null,
      );

      if (profile.id == chrome124.id) {
        expect(lastHeaders!['x-requested-with'], isNull);
        expect(lastHeaders!['sec-ch-ua'], contains('Google Chrome'));
        expect(lastHeaders!['sec-ch-ua-mobile'], '?1');
        expect(lastHeaders!['sec-ch-ua-platform'], '"Android"');
        expect(
          lastHeaders!['sec-ch-ua-model'],
          '"${profile.deviceModel}"',
        );
        expect(
          lastHeaders!['sec-ch-ua-platform-version'],
          '"${profile.androidVersion}.0.0"',
        );
        expect(lastProbeBody!['navigatorVendor'], 'Google Inc.');
        expect(lastProbeBody!['hasNavigatorUserAgentData'], isTrue);
        expect(lastProbeBody!['userAgentDataModel'], profile.deviceModel);
        final nonNumericGlobals = (lastProbeBody!['windowGlobalDiff'] as String)
            .split(',')
            .where((k) => k.isNotEmpty && !RegExp(r'^\d+$').hasMatch(k))
            .toList();
        expect(nonNumericGlobals, isEmpty);
      }

      final measurement = ProfileProbeMeasurement.fromJson({
        ...lastProbeBody!,
        'requestUserAgent': lastHeaders!['user-agent'],
        'requestXRequestedWith': lastHeaders!['x-requested-with'],
        'requestSecChUa': lastHeaders!['sec-ch-ua'],
        'requestSecChUaMobile': lastHeaders!['sec-ch-ua-mobile'],
        'requestSecChUaPlatform': lastHeaders!['sec-ch-ua-platform'],
        'requestSecChUaModel': lastHeaders!['sec-ch-ua-model'],
        'requestSecChUaPlatformVersion':
            lastHeaders!['sec-ch-ua-platform-version'],
      })!;

      final result = ProfileVerificationEvaluator.evaluateLive(
        profile: profile,
        capabilities: viewModel.activeEngine.capabilities,
        measurement: measurement,
      );
      // ignore: avoid_print
      print('VERIFY|${profile.id}|${result.status.badgeLabel}|${result.reason}');
      expect(result.status, expectedStatuses[profile.id]);
    }

    // Test refresh rotation lifecycle on real GeckoView
    await viewModel.setRandomDeviceProfile(true);
    lastHeaders = null;
    lastProbeBody = null;
    await viewModel.navigateToInput('$origin/probe?cycle=1');
    final rotatedA = viewModel.activeDeviceProfile!;
    expect(rotatedA.verificationStatus, ProfileVerificationStatus.verified);
    await pumpUntil(tester, () => lastHeaders != null && lastProbeBody != null);
    expect(lastHeaders!['user-agent'], rotatedA.userAgent);
    expect(lastHeaders!['x-requested-with'], isNull);

    final genBeforeReload = viewModel.activeSessionGeneration;
    lastHeaders = null;
    lastProbeBody = null;
    await viewModel.executeCommand(NavigationCommand.reload);
    final rotatedB = viewModel.activeDeviceProfile!;
    expect(viewModel.activeSessionGeneration, genBeforeReload + 1);
    expect(rotatedB.verificationStatus, ProfileVerificationStatus.verified);
    expect(rotatedB.id, isNot(rotatedA.id));
    await pumpUntil(tester, () => lastHeaders != null && lastProbeBody != null);
    expect(lastHeaders!['user-agent'], rotatedB.userAgent);
    expect(lastProbeBody!['navigatorUserAgent'], rotatedB.userAgent);
  });
}
