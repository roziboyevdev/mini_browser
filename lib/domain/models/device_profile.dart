import 'package:mini_browser/domain/models/user_agent_client_hints.dart';

/// Rendering engine family a discovered profile targets.
enum ProfileBrowserEngine {
  gecko('Gecko', 'gecko'),
  chromium('Chromium / Blink', 'chromium'),
  webkit('WebKit', 'webkit');

  const ProfileBrowserEngine(this.label, this.jsonValue);

  final String label;
  final String jsonValue;

  static ProfileBrowserEngine? fromJson(Object? value) {
    if (value is! String) return null;
    final normalized = value.trim().toLowerCase();
    for (final engine in values) {
      if (engine.jsonValue == normalized || engine.name == normalized) {
        return engine;
      }
    }
    return null;
  }
}

/// Device form factor derived from screen and touch specifications.
enum DeviceFormFactor {
  phone('Telefon', 'phone'),
  tablet('Planshet', 'tablet'),
  desktop('Kompyuter', 'desktop');

  const DeviceFormFactor(this.label, this.jsonValue);

  final String label;
  final String jsonValue;

  static DeviceFormFactor? fromJson(Object? value) {
    if (value is! String) return null;
    final normalized = value.trim().toLowerCase();
    for (final item in values) {
      if (item.jsonValue == normalized || item.name == normalized) {
        return item;
      }
    }
    return null;
  }
}

/// Result of automated compatibility and live-engine verification.
enum ProfileVerificationStatus {
  verified('Tasdiqlangan', 'Verified', 'verified'),
  unsupported('Qo‘llab-quvvatlanmaydi', 'Unsupported', 'unsupported'),
  incompatible('Mos emas', 'Incompatible', 'incompatible'),
  untested('Tekshirilmagan', 'Untested', 'untested');

  const ProfileVerificationStatus(
    this.uzbekLabel,
    this.badgeLabel,
    this.jsonValue,
  );

  final String uzbekLabel;
  final String badgeLabel;
  final String jsonValue;

  bool get isVerified => this == ProfileVerificationStatus.verified;

  static ProfileVerificationStatus fromJson(Object? value) {
    if (value is! String) return ProfileVerificationStatus.untested;
    final normalized = value.trim().toLowerCase();
    for (final status in values) {
      if (status.jsonValue == normalized || status.name == normalized) {
        return status;
      }
    }
    return ProfileVerificationStatus.untested;
  }
}

/// Physical and CSS viewport resolution of a device.
class ScreenResolution {
  const ScreenResolution({
    required this.widthPx,
    required this.heightPx,
    required this.viewportWidth,
    required this.viewportHeight,
  });

  final int widthPx;
  final int heightPx;
  final int viewportWidth;
  final int viewportHeight;

  String get physicalLabel => '${widthPx}x$heightPx';
  String get viewportLabel => '${viewportWidth}x$viewportHeight';

  Map<String, Object?> toJson() => {
        'widthPx': widthPx,
        'heightPx': heightPx,
        'viewportWidth': viewportWidth,
        'viewportHeight': viewportHeight,
      };

  static ScreenResolution? fromJson(Object? json) {
    if (json is! Map) return null;
    final w = json['widthPx'];
    final h = json['heightPx'];
    final vw = json['viewportWidth'];
    final vh = json['viewportHeight'];
    if (w is! int || h is! int || vw is! int || vh is! int) return null;
    if (w <= 0 || h <= 0 || vw <= 0 || vh <= 0) return null;
    return ScreenResolution(
      widthPx: w,
      heightPx: h,
      viewportWidth: vw,
      viewportHeight: vh,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScreenResolution &&
          widthPx == other.widthPx &&
          heightPx == other.heightPx &&
          viewportWidth == other.viewportWidth &&
          viewportHeight == other.viewportHeight;

  @override
  int get hashCode => Object.hash(widthPx, heightPx, viewportWidth, viewportHeight);
}

/// Touch input capabilities of a device.
class TouchCapabilities {
  const TouchCapabilities({
    required this.hasTouch,
    required this.maxTouchPoints,
    this.formFactor = DeviceFormFactor.phone,
  });

  final bool hasTouch;
  final int maxTouchPoints;
  final DeviceFormFactor formFactor;

  Map<String, Object?> toJson() => {
        'hasTouch': hasTouch,
        'maxTouchPoints': maxTouchPoints,
        'formFactor': formFactor.jsonValue,
      };

  static TouchCapabilities? fromJson(Object? json) {
    if (json is! Map) return null;
    final hasTouch = json['hasTouch'];
    final maxTouchPoints = json['maxTouchPoints'];
    if (hasTouch is! bool || maxTouchPoints is! int) return null;
    return TouchCapabilities(
      hasTouch: hasTouch,
      maxTouchPoints: maxTouchPoints,
      formFactor: DeviceFormFactor.fromJson(json['formFactor']) ??
          DeviceFormFactor.phone,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TouchCapabilities &&
          hasTouch == other.hasTouch &&
          maxTouchPoints == other.maxTouchPoints &&
          formFactor == other.formFactor;

  @override
  int get hashCode => Object.hash(hasTouch, maxTouchPoints, formFactor);
}

/// CPU, RAM, and WebGL GPU capabilities of a device.
class HardwareCapabilities {
  const HardwareCapabilities({
    required this.cpuCores,
    required this.memoryGb,
    required this.gpuVendor,
    required this.gpuRenderer,
  });

  final int cpuCores;
  final int memoryGb;
  final String gpuVendor;
  final String gpuRenderer;

  /// `navigator.deviceMemory` clamps mobile RAM reporting to powers of 2 up to 8.
  int get clampedDeviceMemoryGb {
    if (memoryGb >= 8) return 8;
    if (memoryGb >= 4) return 4;
    if (memoryGb >= 2) return 2;
    return 1;
  }

  Map<String, Object?> toJson() => {
        'cpuCores': cpuCores,
        'memoryGb': memoryGb,
        'gpuVendor': gpuVendor,
        'gpuRenderer': gpuRenderer,
      };

  static HardwareCapabilities? fromJson(Object? json) {
    if (json is! Map) return null;
    final cpuCores = json['cpuCores'];
    final memoryGb = json['memoryGb'];
    final gpuVendor = json['gpuVendor'];
    final gpuRenderer = json['gpuRenderer'];
    if (cpuCores is! int ||
        memoryGb is! int ||
        gpuVendor is! String ||
        gpuRenderer is! String) {
      return null;
    }
    return HardwareCapabilities(
      cpuCores: cpuCores,
      memoryGb: memoryGb,
      gpuVendor: gpuVendor,
      gpuRenderer: gpuRenderer,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HardwareCapabilities &&
          cpuCores == other.cpuCores &&
          memoryGb == other.memoryGb &&
          gpuVendor == other.gpuVendor &&
          gpuRenderer == other.gpuRenderer;

  @override
  int get hashCode =>
      Object.hash(cpuCores, memoryGb, gpuVendor, gpuRenderer);
}

/// Unified, catalog-backed device & browser profile model.
class DeviceProfile {
  const DeviceProfile({
    required this.id,
    required this.manufacturer,
    required this.deviceModel,
    required this.displayName,
    required this.androidVersion,
    required this.browserEngine,
    required this.browserName,
    required this.browserVersion,
    required this.screenResolution,
    required this.dpr,
    required this.touchCapabilities,
    required this.hardwareCapabilities,
    required this.profileSource,
    required this.verificationStatus,
    required this.userAgent,
    this.platformOs = 'Android',
    this.launchAndroidVersion,
    this.clientHints,
    this.verificationReason,
    this.verifiedAt,
    this.isDefault = false,
  });

  final String id;
  final String manufacturer;
  final String deviceModel;
  final String displayName;
  final int androidVersion;
  final String platformOs;
  final int? launchAndroidVersion;
  final ProfileBrowserEngine browserEngine;
  final String browserName;
  final String browserVersion;
  final ScreenResolution screenResolution;
  final double dpr;
  final TouchCapabilities touchCapabilities;
  final HardwareCapabilities hardwareCapabilities;
  final String profileSource;
  final ProfileVerificationStatus verificationStatus;
  final String? verificationReason;
  final DateTime? verifiedAt;
  final String userAgent;
  final UserAgentClientHints? clientHints;
  final bool isDefault;

  String get fullDeviceName {
    final trimmedMfg = manufacturer.trim();
    if (displayName.toLowerCase().startsWith(trimmedMfg.toLowerCase())) {
      return displayName;
    }
    return '$trimmedMfg $displayName';
  }

  String get osLabel =>
      platformOs == 'Android' ? 'Android $androidVersion' : platformOs;

  String get browserLabel => '$browserName $browserVersion';

  String get summary => '$fullDeviceName · $osLabel · $browserLabel';

  /// Deduplication key across catalog updates.
  String get signature => [
        manufacturer.toLowerCase(),
        deviceModel.toLowerCase(),
        platformOs.toLowerCase(),
        androidVersion,
        browserEngine.jsonValue,
        browserName.toLowerCase(),
        browserVersion,
      ].join('|');

  DeviceProfile copyWith({
    String? id,
    String? manufacturer,
    String? deviceModel,
    String? displayName,
    int? androidVersion,
    String? platformOs,
    int? launchAndroidVersion,
    ProfileBrowserEngine? browserEngine,
    String? browserName,
    String? browserVersion,
    ScreenResolution? screenResolution,
    double? dpr,
    TouchCapabilities? touchCapabilities,
    HardwareCapabilities? hardwareCapabilities,
    String? profileSource,
    ProfileVerificationStatus? verificationStatus,
    String? verificationReason,
    bool clearVerificationReason = false,
    DateTime? verifiedAt,
    String? userAgent,
    UserAgentClientHints? clientHints,
    bool clearClientHints = false,
    bool? isDefault,
  }) {
    return DeviceProfile(
      id: id ?? this.id,
      manufacturer: manufacturer ?? this.manufacturer,
      deviceModel: deviceModel ?? this.deviceModel,
      displayName: displayName ?? this.displayName,
      androidVersion: androidVersion ?? this.androidVersion,
      platformOs: platformOs ?? this.platformOs,
      launchAndroidVersion: launchAndroidVersion ?? this.launchAndroidVersion,
      browserEngine: browserEngine ?? this.browserEngine,
      browserName: browserName ?? this.browserName,
      browserVersion: browserVersion ?? this.browserVersion,
      screenResolution: screenResolution ?? this.screenResolution,
      dpr: dpr ?? this.dpr,
      touchCapabilities: touchCapabilities ?? this.touchCapabilities,
      hardwareCapabilities: hardwareCapabilities ?? this.hardwareCapabilities,
      profileSource: profileSource ?? this.profileSource,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      verificationReason: clearVerificationReason
          ? null
          : (verificationReason ?? this.verificationReason),
      verifiedAt: verifiedAt ?? this.verifiedAt,
      userAgent: userAgent ?? this.userAgent,
      clientHints:
          clearClientHints ? null : (clientHints ?? this.clientHints),
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'manufacturer': manufacturer,
        'deviceModel': deviceModel,
        'displayName': displayName,
        'platformOs': platformOs,
        'androidVersion': androidVersion,
        if (launchAndroidVersion != null)
          'launchAndroidVersion': launchAndroidVersion,
        'browserEngine': browserEngine.jsonValue,
        'browserName': browserName,
        'browserVersion': browserVersion,
        'screenResolution': screenResolution.toJson(),
        'dpr': dpr,
        'touchCapabilities': touchCapabilities.toJson(),
        'hardwareCapabilities': hardwareCapabilities.toJson(),
        'profileSource': profileSource,
        'verificationStatus': verificationStatus.jsonValue,
        if (verificationReason != null)
          'verificationReason': verificationReason,
        if (verifiedAt != null) 'verifiedAt': verifiedAt!.toIso8601String(),
        'userAgent': userAgent,
        if (clientHints != null) 'clientHints': clientHints!.toJson(),
        if (isDefault) 'isDefault': true,
      };

  static DeviceProfile? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final manufacturer = json['manufacturer'];
    final deviceModel = json['deviceModel'];
    final displayName = json['displayName'];
    final androidVersion = json['androidVersion'];
    final browserEngine = ProfileBrowserEngine.fromJson(json['browserEngine']);
    final browserName = json['browserName'];
    final browserVersion = json['browserVersion'];
    final screenResolution = ScreenResolution.fromJson(json['screenResolution']);
    final dprRaw = json['dpr'];
    final touchCapabilities =
        TouchCapabilities.fromJson(json['touchCapabilities']);
    final hardwareCapabilities =
        HardwareCapabilities.fromJson(json['hardwareCapabilities']);
    final profileSource = json['profileSource'];
    final userAgent = json['userAgent'];

    if (id is! String ||
        id.isEmpty ||
        manufacturer is! String ||
        deviceModel is! String ||
        displayName is! String ||
        androidVersion is! int ||
        browserEngine == null ||
        browserName is! String ||
        browserVersion is! String ||
        screenResolution == null ||
        dprRaw is! num ||
        touchCapabilities == null ||
        hardwareCapabilities == null ||
        profileSource is! String ||
        userAgent is! String ||
        userAgent.isEmpty) {
      return null;
    }

    final platformOs = json['platformOs'];
    final launchAndroid = json['launchAndroidVersion'];
    final verificationReason = json['verificationReason'];
    final verifiedAtRaw = json['verifiedAt'];
    final isDefault = json['isDefault'];

    return DeviceProfile(
      id: id,
      manufacturer: manufacturer,
      deviceModel: deviceModel,
      displayName: displayName,
      platformOs: platformOs is String && platformOs.isNotEmpty
          ? platformOs
          : 'Android',
      androidVersion: androidVersion,
      launchAndroidVersion: launchAndroid is int ? launchAndroid : null,
      browserEngine: browserEngine,
      browserName: browserName,
      browserVersion: browserVersion,
      screenResolution: screenResolution,
      dpr: dprRaw.toDouble(),
      touchCapabilities: touchCapabilities,
      hardwareCapabilities: hardwareCapabilities,
      profileSource: profileSource,
      verificationStatus:
          ProfileVerificationStatus.fromJson(json['verificationStatus']),
      verificationReason:
          verificationReason is String ? verificationReason : null,
      verifiedAt: verifiedAtRaw is String
          ? DateTime.tryParse(verifiedAtRaw)
          : null,
      userAgent: userAgent,
      clientHints: UserAgentClientHints.fromJson(json['clientHints']),
      isDefault: isDefault is bool ? isDefault : false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceProfile &&
          id == other.id &&
          manufacturer == other.manufacturer &&
          deviceModel == other.deviceModel &&
          displayName == other.displayName &&
          androidVersion == other.androidVersion &&
          platformOs == other.platformOs &&
          browserEngine == other.browserEngine &&
          browserName == other.browserName &&
          browserVersion == other.browserVersion &&
          screenResolution == other.screenResolution &&
          dpr == other.dpr &&
          touchCapabilities == other.touchCapabilities &&
          hardwareCapabilities == other.hardwareCapabilities &&
          profileSource == other.profileSource &&
          verificationStatus == other.verificationStatus &&
          verificationReason == other.verificationReason &&
          userAgent == other.userAgent &&
          clientHints == other.clientHints &&
          isDefault == other.isDefault;

  @override
  int get hashCode => Object.hash(
        id,
        manufacturer,
        deviceModel,
        displayName,
        androidVersion,
        platformOs,
        browserEngine,
        browserName,
        browserVersion,
        screenResolution,
        dpr,
        touchCapabilities,
        hardwareCapabilities,
        profileSource,
        verificationStatus,
        verificationReason,
        userAgent,
        clientHints,
        isDefault,
      );
}

/// Reason why a profile was applied or changed in a session.
enum ProfileSelectionTrigger {
  initial('Boshlang‘ich', 'initial'),
  manual('Qo‘lda tanlangan', 'manual'),
  random('Tasodifiy', 'random'),
  refresh('Yangilashda almashdi', 'refresh'),
  reset('Standartga qaytarildi', 'reset');

  const ProfileSelectionTrigger(this.label, this.jsonValue);

  final String label;
  final String jsonValue;

  static ProfileSelectionTrigger fromJson(Object? value) {
    if (value is! String) return ProfileSelectionTrigger.manual;
    for (final trigger in values) {
      if (trigger.jsonValue == value || trigger.name == value) {
        return trigger;
      }
    }
    return ProfileSelectionTrigger.manual;
  }
}

/// One entry in the profile selection & rotation audit trail.
class ProfileHistoryEntry {
  const ProfileHistoryEntry({
    required this.profileId,
    required this.profileName,
    required this.browserLabel,
    required this.verificationStatus,
    required this.trigger,
    required this.appliedAt,
    this.sessionNumber = 1,
  });

  final String profileId;
  final String profileName;
  final String browserLabel;
  final ProfileVerificationStatus verificationStatus;
  final ProfileSelectionTrigger trigger;
  final DateTime appliedAt;
  final int sessionNumber;

  Map<String, Object?> toJson() => {
        'profileId': profileId,
        'profileName': profileName,
        'browserLabel': browserLabel,
        'verificationStatus': verificationStatus.jsonValue,
        'trigger': trigger.jsonValue,
        'appliedAt': appliedAt.toIso8601String(),
        'sessionNumber': sessionNumber,
      };

  static ProfileHistoryEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final profileId = json['profileId'];
    final profileName = json['profileName'];
    final browserLabel = json['browserLabel'];
    final appliedAtRaw = json['appliedAt'];
    if (profileId is! String ||
        profileName is! String ||
        browserLabel is! String ||
        appliedAtRaw is! String) {
      return null;
    }
    final appliedAt = DateTime.tryParse(appliedAtRaw);
    if (appliedAt == null) return null;
    final sessionNum = json['sessionNumber'];
    return ProfileHistoryEntry(
      profileId: profileId,
      profileName: profileName,
      browserLabel: browserLabel,
      verificationStatus:
          ProfileVerificationStatus.fromJson(json['verificationStatus']),
      trigger: ProfileSelectionTrigger.fromJson(json['trigger']),
      appliedAt: appliedAt,
      sessionNumber: sessionNum is int ? sessionNum : 1,
    );
  }
}
