/// One entry in the `Sec-CH-UA` / `navigator.userAgentData.brands` list.
class UserAgentBrand {
  const UserAgentBrand({
    required this.brand,
    required this.majorVersion,
    required this.fullVersion,
  });

  final String brand;
  final String majorVersion;
  final String fullVersion;

  Map<String, Object?> toJson() => {
        'brand': brand,
        'majorVersion': majorVersion,
        'fullVersion': fullVersion,
      };

  static UserAgentBrand? fromJson(Object? json) {
    if (json is! Map) return null;
    final brand = json['brand'];
    final major = json['majorVersion'];
    final full = json['fullVersion'];
    if (brand is! String || major is! String || full is! String) return null;
    return UserAgentBrand(
      brand: brand,
      majorVersion: major,
      fullVersion: full,
    );
  }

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

/// Client Hints metadata (`Sec-CH-UA*` and `navigator.userAgentData`).
class UserAgentClientHints {
  const UserAgentClientHints({
    required this.brands,
    required this.fullVersion,
    required this.platform,
    required this.platformVersion,
    required this.model,
    required this.mobile,
  });

  final List<UserAgentBrand> brands;
  final String fullVersion;
  final String platform;
  final String platformVersion;
  final String model;
  final bool mobile;

  Map<String, Object?> toJson() => {
        'brands': [for (final brand in brands) brand.toJson()],
        'fullVersion': fullVersion,
        'platform': platform,
        'platformVersion': platformVersion,
        'model': model,
        'mobile': mobile,
      };

  static UserAgentClientHints? fromJson(Object? json) {
    if (json is! Map) return null;
    final rawBrands = json['brands'];
    final fullVersion = json['fullVersion'];
    final platform = json['platform'];
    final platformVersion = json['platformVersion'];
    final model = json['model'];
    final mobile = json['mobile'];
    if (rawBrands is! List ||
        fullVersion is! String ||
        platform is! String ||
        platformVersion is! String ||
        model is! String ||
        mobile is! bool) {
      return null;
    }
    final brands = rawBrands
        .map(UserAgentBrand.fromJson)
        .whereType<UserAgentBrand>()
        .toList(growable: false);
    if (brands.isEmpty) return null;
    return UserAgentClientHints(
      brands: List.unmodifiable(brands),
      fullVersion: fullVersion,
      platform: platform,
      platformVersion: platformVersion,
      model: model,
      mobile: mobile,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserAgentClientHints &&
          _brandsEqual(brands, other.brands) &&
          fullVersion == other.fullVersion &&
          platform == other.platform &&
          platformVersion == other.platformVersion &&
          model == other.model &&
          mobile == other.mobile;

  static bool _brandsEqual(List<UserAgentBrand> a, List<UserAgentBrand> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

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
