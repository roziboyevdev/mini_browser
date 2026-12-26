import 'package:flutter/foundation.dart';

/// One entry of the `Sec-CH-UA` brand list, e.g. `"Google Chrome";v="130"`.
@immutable
class UserAgentBrand {
  const UserAgentBrand({
    required this.brand,
    required this.majorVersion,
    required this.fullVersion,
  });

  final String brand;
  final String majorVersion;
  final String fullVersion;

  Map<String, Object?> toMap() => {
        'brand': brand,
        'majorVersion': majorVersion,
        'fullVersion': fullVersion,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserAgentBrand &&
          brand == other.brand &&
          majorVersion == other.majorVersion &&
          fullVersion == other.fullVersion;

  @override
  int get hashCode => Object.hash(brand, majorVersion, fullVersion);
}

/// User-Agent Client Hints matching a `User-Agent` override: the data behind
/// the `Sec-CH-UA*` request headers and `navigator.userAgentData`.
@immutable
class UserAgentClientHints {
  const UserAgentClientHints({
    required this.brands,
    required this.fullVersion,
    required this.platform,
    required this.platformVersion,
    required this.model,
    required this.mobile,
  });

  /// Brand list in the exact order it is sent.
  final List<UserAgentBrand> brands;
  final String fullVersion;
  final String platform;
  final String platformVersion;

  /// Device model reported as a high-entropy hint; empty when unknown.
  final String model;
  final bool mobile;

  /// Value of the `Sec-CH-UA` request header these hints produce.
  String get secChUa => brands
      .map((entry) => '"${entry.brand}";v="${entry.majorVersion}"')
      .join(', ');

  Map<String, Object?> toMap() => {
        'brands': brands.map((entry) => entry.toMap()).toList(),
        'fullVersion': fullVersion,
        'platform': platform,
        'platformVersion': platformVersion,
        'model': model,
        'mobile': mobile,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserAgentClientHints &&
          listEquals(brands, other.brands) &&
          fullVersion == other.fullVersion &&
          platform == other.platform &&
          platformVersion == other.platformVersion &&
          model == other.model &&
          mobile == other.mobile;

  @override
  int get hashCode => Object.hash(
        Object.hashAll(brands),
        fullVersion,
        platform,
        platformVersion,
        model,
        mobile,
      );
}
