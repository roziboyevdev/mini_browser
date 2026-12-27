import 'package:mini_browser/domain/models/device_profile.dart';

/// Describes what identity and environment features an engine natively supports.
class BrowserEngineCapabilities {
  const BrowserEngineCapabilities({
    required this.engineFamily,
    required this.platformOs,
    required this.supportsUserAgentOverride,
    required this.supportsClientHintsOverride,
    required this.supportsSessionRecreation,
    this.supportsScreenOverride = false,
    this.supportsWebGlOverride = false,
  });

  /// Android GeckoView + built-in `gecko_profile_ext` WebExtension capabilities.
  static const BrowserEngineCapabilities geckoAndroid =
      BrowserEngineCapabilities(
    engineFamily: ProfileBrowserEngine.gecko,
    platformOs: 'Android',
    supportsUserAgentOverride: true,
    supportsClientHintsOverride: true,
    supportsSessionRecreation: true,
  );

  /// Apple WebKit capabilities (`webview_flutter` on iOS/macOS).
  static const BrowserEngineCapabilities webKitApple =
      BrowserEngineCapabilities(
    engineFamily: ProfileBrowserEngine.webkit,
    platformOs: 'iOS',
    supportsUserAgentOverride: true,
    supportsClientHintsOverride: false,
    supportsSessionRecreation: false,
  );

  final ProfileBrowserEngine engineFamily;
  final String platformOs;
  final bool supportsUserAgentOverride;
  final bool supportsClientHintsOverride;
  final bool supportsSessionRecreation;
  final bool supportsScreenOverride;
  final bool supportsWebGlOverride;
}
