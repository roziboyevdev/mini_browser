import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/data/engines/gecko_browser_engine.dart';
import 'package:mini_browser/data/engines/webview_browser_engine.dart';
import 'package:mini_browser/data/platform/android_external_link_bridge.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/progressive_blur.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/browser_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(ProgressiveBlur.preload());
  final viewModel = BrowserViewModel(
    // Android renders with the bundled Gecko engine. Apple platforms only
    // allow WebKit, which webview_flutter wraps.
    engineFactory: defaultTargetPlatform == TargetPlatform.android
        ? const GeckoBrowserEngineFactory()
        : const WebViewFlutterEngineFactory(),
    supportsDeviceProfiles: defaultTargetPlatform == TargetPlatform.android,
    urlResolver: const SmartUrlResolver(),
    bookmarkRepository: InMemoryBookmarkRepository(),
    historyRepository: InMemoryHistoryRepository(),
    settingsRepository: InMemorySettingsRepository(),
    // Everything stays strictly in memory: nothing is saved to disk.
    deviceProfileRepository: InMemoryDeviceProfileCatalogRepository(
      bundle: rootBundle,
      randomizeEachVisit: true,
    ),
    externalLinkLauncher: AndroidExternalLinkBridge.instance,
  );

  runApp(MiniBrowserApp(viewModel: viewModel));
}

/// Root widget configuring Material 3 Expressive theming and injecting [BrowserViewModel].
class MiniBrowserApp extends StatefulWidget {
  const MiniBrowserApp({super.key, required this.viewModel});

  final BrowserViewModel viewModel;

  @override
  State<MiniBrowserApp> createState() => _MiniBrowserAppState();
}

class _MiniBrowserAppState extends State<MiniBrowserApp> {
  @override
  void dispose() {
    widget.viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mini Browser',
      debugShowCheckedModeBanner: false,
      theme: BrowserTheme.light(),
      darkTheme: BrowserTheme.dark(),
      // Dark blue is the look of the app, whatever the phone is set to.
      themeMode: ThemeMode.dark,
      home: BrowserScreen(viewModel: widget.viewModel),
    );
  }
}
