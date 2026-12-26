import 'package:flutter/material.dart';
import 'package:mini_browser/data/engines/webview_browser_engine.dart';
import 'package:mini_browser/data/platform/android_external_link_bridge.dart';
import 'package:mini_browser/data/repositories/in_memory_repositories.dart';
import 'package:mini_browser/data/repositories/shared_prefs_device_profile_repository.dart';
import 'package:mini_browser/domain/services/url_resolver.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/browser_screen.dart';

void main() {
  final viewModel = BrowserViewModel(
    engineFactory: const WebViewFlutterEngineFactory(),
    urlResolver: const SmartUrlResolver(),
    bookmarkRepository: InMemoryBookmarkRepository(),
    historyRepository: InMemoryHistoryRepository(),
    settingsRepository: InMemorySettingsRepository(),
    deviceProfileRepository: SharedPrefsDeviceProfileRepository(),
    externalLinkLauncher: AndroidExternalLinkBridge.instance,
  );

  runApp(MiniBrowserApp(viewModel: viewModel));
}

/// Root widget configuring Material 3 theming and injecting [BrowserViewModel].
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
      themeMode: ThemeMode.system,
      home: BrowserScreen(viewModel: widget.viewModel),
    );
  }
}
