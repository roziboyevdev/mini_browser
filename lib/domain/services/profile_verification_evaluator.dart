import 'package:mini_browser/domain/models/browser_engine_capabilities.dart';
import 'package:mini_browser/domain/models/device_profile.dart';

/// Live measurements observed from a controlled local test server & probe page.
class ProfileProbeMeasurement {
  const ProfileProbeMeasurement({
    required this.requestUserAgent,
    required this.requestXRequestedWith,
    required this.requestSecChUa,
    required this.requestSecChUaMobile,
    required this.requestSecChUaPlatform,
    required this.navigatorUserAgent,
    required this.navigatorPlatform,
    required this.navigatorWebdriver,
    required this.navigatorMaxTouchPoints,
    required this.navigatorHardwareConcurrency,
    required this.navigatorDeviceMemory,
    required this.hasNavigatorUserAgentData,
    required this.screenWidth,
    required this.screenHeight,
    required this.devicePixelRatio,
    required this.webGlVendor,
    required this.webGlRenderer,
    this.requestSecChUaModel,
    this.requestSecChUaPlatformVersion,
    this.windowGlobalDiff,
  });

  final String? requestUserAgent;
  final String? requestXRequestedWith;
  final String? requestSecChUa;
  final String? requestSecChUaMobile;
  final String? requestSecChUaPlatform;
  final String? requestSecChUaModel;
  final String? requestSecChUaPlatformVersion;

  final String? navigatorUserAgent;
  final String? navigatorPlatform;
  final bool? navigatorWebdriver;
  final int? navigatorMaxTouchPoints;
  final int? navigatorHardwareConcurrency;
  final num? navigatorDeviceMemory;
  final bool hasNavigatorUserAgentData;

  final int? screenWidth;
  final int? screenHeight;
  final double? devicePixelRatio;

  final String? webGlVendor;
  final String? webGlRenderer;
  final String? windowGlobalDiff;

  static ProfileProbeMeasurement? fromJson(Object? json) {
    if (json is! Map) return null;
    return ProfileProbeMeasurement(
      requestUserAgent: json['requestUserAgent'] as String?,
      requestXRequestedWith: json['requestXRequestedWith'] as String?,
      requestSecChUa: json['requestSecChUa'] as String?,
      requestSecChUaMobile: json['requestSecChUaMobile'] as String?,
      requestSecChUaPlatform: json['requestSecChUaPlatform'] as String?,
      requestSecChUaModel: json['requestSecChUaModel'] as String?,
      requestSecChUaPlatformVersion:
          json['requestSecChUaPlatformVersion'] as String?,
      navigatorUserAgent: json['navigatorUserAgent'] as String?,
      navigatorPlatform: json['navigatorPlatform'] as String?,
      navigatorWebdriver: json['navigatorWebdriver'] as bool?,
      navigatorMaxTouchPoints:
          (json['navigatorMaxTouchPoints'] as num?)?.toInt(),
      navigatorHardwareConcurrency:
          (json['navigatorHardwareConcurrency'] as num?)?.toInt(),
      navigatorDeviceMemory: json['navigatorDeviceMemory'] as num?,
      hasNavigatorUserAgentData:
          json['hasNavigatorUserAgentData'] as bool? ?? false,
      screenWidth: (json['screenWidth'] as num?)?.toInt(),
      screenHeight: (json['screenHeight'] as num?)?.toInt(),
      devicePixelRatio: (json['devicePixelRatio'] as num?)?.toDouble(),
      webGlVendor: json['webGlVendor'] as String?,
      webGlRenderer: json['webGlRenderer'] as String?,
      windowGlobalDiff: json['windowGlobalDiff'] as String?,
    );
  }
}

/// Outcome of each of the 7 automated verification checks.
class ProfileCheckBreakdown {
  const ProfileCheckBreakdown({
    required this.userAgentOk,
    required this.clientHintsOk,
    required this.navigatorOk,
    required this.screenOk,
    required this.webGlOk,
    required this.engineCompatibilityOk,
    required this.requestHeadersOk,
  });

  final bool userAgentOk;
  final bool clientHintsOk;
  final bool navigatorOk;
  final bool screenOk;
  final bool webGlOk;
  final bool engineCompatibilityOk;
  final bool requestHeadersOk;

  bool get allPassed =>
      userAgentOk &&
      clientHintsOk &&
      navigatorOk &&
      screenOk &&
      webGlOk &&
      engineCompatibilityOk &&
      requestHeadersOk;

  Map<String, bool> toMap() => {
        'userAgent': userAgentOk,
        'clientHints': clientHintsOk,
        'navigator': navigatorOk,
        'screen': screenOk,
        'webGl': webGlOk,
        'engineCompatibility': engineCompatibilityOk,
        'requestHeaders': requestHeadersOk,
      };
}

/// Evaluated verification result for a single [DeviceProfile].
class ProfileVerificationResult {
  const ProfileVerificationResult({
    required this.status,
    required this.reason,
    required this.checks,
    required this.evaluatedAt,
  });

  final ProfileVerificationStatus status;
  final String reason;
  final ProfileCheckBreakdown checks;
  final DateTime evaluatedAt;

  DeviceProfile applyTo(DeviceProfile profile) => profile.copyWith(
        verificationStatus: status,
        verificationReason: reason,
        verifiedAt: evaluatedAt,
      );
}

/// Evaluates whether a [DeviceProfile] works on the active [BrowserEngine]
/// based on engine capabilities and real controlled-server measurements.
abstract final class ProfileVerificationEvaluator {
  static bool _isEngineSupported(
    DeviceProfile profile,
    BrowserEngineCapabilities capabilities,
  ) {
    if (profile.platformOs.toLowerCase() !=
        capabilities.platformOs.toLowerCase()) {
      return false;
    }
    if (profile.touchCapabilities.formFactor == DeviceFormFactor.desktop) {
      return false;
    }
    switch (profile.browserEngine) {
      case ProfileBrowserEngine.gecko:
        return capabilities.engineFamily == ProfileBrowserEngine.gecko;
      case ProfileBrowserEngine.chromium:
        return capabilities.supportsClientHintsOverride &&
            profile.clientHints != null;
      case ProfileBrowserEngine.webkit:
        return capabilities.engineFamily == ProfileBrowserEngine.webkit;
    }
  }

  /// Evaluates [profile] against live [measurement] collected on an engine
  /// exposing [capabilities].
  static ProfileVerificationResult evaluateLive({
    required DeviceProfile profile,
    required BrowserEngineCapabilities capabilities,
    required ProfileProbeMeasurement measurement,
    DateTime? now,
  }) {
    final evaluatedAt = (now ?? DateTime.now()).toUtc();
    final reasons = <String>[];

    // 1. Browser engine compatibility (OS + form factor + supported engine)
    final osMatches = profile.platformOs.toLowerCase() ==
        capabilities.platformOs.toLowerCase();
    final isMobileOrTablet =
        profile.touchCapabilities.formFactor != DeviceFormFactor.desktop;
    final engineCompatibilityOk = _isEngineSupported(profile, capabilities);

    if (!osMatches) {
      reasons.add(
        'OS mos emas: profil ${profile.platformOs}, dvigatel ${capabilities.platformOs}',
      );
    } else if (!isMobileOrTablet) {
      reasons.add('Desktop profil mobil dvigatel bilan mos emas');
    } else if (!engineCompatibilityOk) {
      reasons.add(
        '${profile.browserName} (${profile.browserEngine.label}) joriy '
        '${capabilities.engineFamily.label} dvigatelida qo‘llab-quvvatlanmaydi',
      );
    }

    // 2. User-Agent check (both navigator.userAgent and request header)
    final userAgentOk = capabilities.supportsUserAgentOverride &&
        measurement.navigatorUserAgent == profile.userAgent &&
        measurement.requestUserAgent == profile.userAgent;
    if (!userAgentOk) {
      reasons.add('User-Agent dvigatelda to‘liq qo‘llanmadi');
    }

    // 3. Client Hints check
    final expectsClientHints =
        profile.browserEngine == ProfileBrowserEngine.chromium &&
            profile.clientHints != null;
    final clientHintsOk = !expectsClientHints ||
        (capabilities.supportsClientHintsOverride &&
            (measurement.requestSecChUa ?? '').contains('Google Chrome') &&
            (measurement.requestSecChUaMobile ?? '').isNotEmpty &&
            (measurement.requestSecChUaPlatform ?? '').contains('Android') &&
            (measurement.requestSecChUaModel ?? '').isNotEmpty &&
            (measurement.requestSecChUaPlatformVersion ?? '').isNotEmpty &&
            measurement.hasNavigatorUserAgentData);
    if (!clientHintsOk) {
      reasons.add(
        'Sec-CH-UA* sarlavhalari yoki navigator.userAgentData to‘liq yuborilmadi',
      );
    }

    // 4. Navigator properties check
    final navigatorPlatform = (measurement.navigatorPlatform ?? '').toLowerCase();
    final platformPlausible = profile.platformOs == 'Android'
        ? (navigatorPlatform.contains('linux') ||
            navigatorPlatform.contains('android') ||
            navigatorPlatform.contains('arm'))
        : false;
    final customGlobals = (measurement.windowGlobalDiff ?? '')
        .split(',')
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty && !RegExp(r'^\d+$').hasMatch(k))
        .toList();
    final windowClean = customGlobals.isEmpty;
    final navigatorOk = platformPlausible &&
        measurement.navigatorWebdriver != true &&
        (measurement.navigatorMaxTouchPoints ?? 0) > 0 &&
        (measurement.navigatorHardwareConcurrency ?? 0) >= 2 &&
        windowClean;
    if (!navigatorOk) {
      reasons.add(
        windowClean
            ? 'Navigator xossalari mos kelmadi'
            : 'window obyektida begona global kalitlar aniqlandi',
      );
    }

    // 5. Screen properties check
    final screenOk = (measurement.screenWidth ?? 0) > 0 &&
        (measurement.screenHeight ?? 0) > 0 &&
        (measurement.devicePixelRatio ?? 0) >= 1.0 &&
        profile.screenResolution.widthPx > 0 &&
        profile.dpr >= 1.0;
    if (!screenOk) {
      reasons.add('Ekran yoki DPR ko‘rsatkichlari yaroqsiz');
    }

    // 6. WebGL capabilities check
    final webGlOk = (measurement.webGlVendor ?? '').trim().isNotEmpty &&
        (measurement.webGlRenderer ?? '').trim().isNotEmpty;
    if (!webGlOk) {
      reasons.add('WebGL GPU ma’lumotlari olinmadi');
    }

    // 7. Request headers check (UA matches, no WebView X-Requested-With)
    final requestHeadersOk =
        measurement.requestUserAgent == profile.userAgent &&
            (measurement.requestXRequestedWith == null ||
                measurement.requestXRequestedWith!.isEmpty) &&
            clientHintsOk;
    if (!requestHeadersOk && clientHintsOk) {
      reasons.add('HTTP so‘rov sarlavhalarida nomuvofiqlik aniqlandi');
    }

    final checks = ProfileCheckBreakdown(
      userAgentOk: userAgentOk,
      clientHintsOk: clientHintsOk,
      navigatorOk: navigatorOk,
      screenOk: screenOk,
      webGlOk: webGlOk,
      engineCompatibilityOk: engineCompatibilityOk,
      requestHeadersOk: requestHeadersOk,
    );

    final ProfileVerificationStatus status;
    if (!osMatches || !isMobileOrTablet) {
      status = ProfileVerificationStatus.incompatible;
    } else if (checks.allPassed) {
      status = ProfileVerificationStatus.verified;
    } else if (!engineCompatibilityOk || !clientHintsOk) {
      status = ProfileVerificationStatus.unsupported;
    } else {
      status = ProfileVerificationStatus.incompatible;
    }

    final reason = reasons.isEmpty
        ? 'Barcha 7 ta tekshiruvdan muvaffaqiyatli o‘tdi'
        : reasons.join('; ');

    return ProfileVerificationResult(
      status: status,
      reason: reason,
      checks: checks,
      evaluatedAt: evaluatedAt,
    );
  }

  /// Evaluates [profile] statically against [capabilities] when no live probe
  /// server is running.
  static ProfileVerificationResult evaluateAgainstCapabilities({
    required DeviceProfile profile,
    required BrowserEngineCapabilities capabilities,
    DateTime? now,
  }) {
    final evaluatedAt = (now ?? DateTime.now()).toUtc();
    final osMatches = profile.platformOs.toLowerCase() ==
        capabilities.platformOs.toLowerCase();
    final isMobileOrTablet =
        profile.touchCapabilities.formFactor != DeviceFormFactor.desktop;
    final engineCompatibilityOk = _isEngineSupported(profile, capabilities);
    final expectsClientHints =
        profile.browserEngine == ProfileBrowserEngine.chromium;
    final clientHintsOk = !expectsClientHints ||
        (capabilities.supportsClientHintsOverride &&
            profile.clientHints != null);
    final userAgentOk = capabilities.supportsUserAgentOverride &&
        profile.userAgent.trim().isNotEmpty;
    final screenOk = profile.screenResolution.widthPx > 0 &&
        profile.screenResolution.heightPx > 0 &&
        profile.dpr >= 1.0;
    final hwOk = profile.hardwareCapabilities.cpuCores >= 2 &&
        profile.hardwareCapabilities.memoryGb >= 2 &&
        profile.hardwareCapabilities.gpuRenderer.isNotEmpty;

    final checks = ProfileCheckBreakdown(
      userAgentOk: userAgentOk,
      clientHintsOk: clientHintsOk,
      navigatorOk: osMatches && hwOk,
      screenOk: screenOk,
      webGlOk: profile.hardwareCapabilities.gpuVendor.isNotEmpty &&
          profile.hardwareCapabilities.gpuRenderer.isNotEmpty,
      engineCompatibilityOk: engineCompatibilityOk,
      requestHeadersOk: userAgentOk && clientHintsOk,
    );

    if (!osMatches || !isMobileOrTablet || !screenOk || !hwOk) {
      return ProfileVerificationResult(
        status: ProfileVerificationStatus.incompatible,
        reason: !osMatches
            ? 'OS mos emas: ${profile.platformOs} (joriy: ${capabilities.platformOs})'
            : 'Qurilma/platforma parametrlari joriy muhitga mos emas',
        checks: checks,
        evaluatedAt: evaluatedAt,
      );
    }

    if (!engineCompatibilityOk || !clientHintsOk) {
      return ProfileVerificationResult(
        status: ProfileVerificationStatus.unsupported,
        reason: !clientHintsOk
            ? '${profile.browserName} uchun Client Hints (Sec-CH-UA*) mavjud emas yoki qo‘llab-quvvatlanmaydi'
            : '${profile.browserName} (${profile.browserEngine.label}) joriy ${capabilities.engineFamily.label} dvigatelida qo‘llab-quvvatlanmaydi',
        checks: checks,
        evaluatedAt: evaluatedAt,
      );
    }

    return ProfileVerificationResult(
      status: ProfileVerificationStatus.verified,
      reason: profile.clientHints != null
          ? 'Android Chrome User-Agent, Sec-CH-UA* Client Hints va navigator.userAgentData mos (X-Requested-With siz)'
          : '${capabilities.engineFamily.label} dvigatelida User-Agent, sarlavhalar va parametrlar mos',
      checks: checks,
      evaluatedAt: evaluatedAt,
    );
  }
}
