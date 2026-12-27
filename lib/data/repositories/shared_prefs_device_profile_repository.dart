import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:mini_browser/domain/abstractions/storage_repositories.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the dynamic device profile catalog, active selection, random mode,
/// and profile history in [SharedPreferences], seeding initially from the
/// bundled JSON catalog asset (`assets/device_profiles/catalog.json`).
final class SharedPrefsDeviceProfileCatalogRepository
    implements DeviceProfileCatalogRepository {
  SharedPrefsDeviceProfileCatalogRepository({
    this.catalogAssetPath = defaultCatalogAssetPath,
    AssetBundle? bundle,
    Future<SharedPreferences> Function()? preferencesLoader,
  }) : _bundle = bundle ?? rootBundle,
       _preferencesLoader = preferencesLoader ?? SharedPreferences.getInstance;

  static const String defaultCatalogAssetPath =
      'assets/device_profiles/catalog.json';

  static const String _catalogKey = 'device_profile_catalog_v2';
  static const String _activeIdKey = 'device_profile_active_id_v2';
  static const String _randomModeKey = 'device_profile_random_v2';
  static const String _historyKey = 'device_profile_history_v2';

  final String catalogAssetPath;
  final AssetBundle _bundle;
  final Future<SharedPreferences> Function() _preferencesLoader;

  @override
  Future<List<DeviceProfile>> loadCatalog() async {
    final prefs = await _preferencesLoader();
    final raw = prefs.getString(_catalogKey);
    if (raw != null && raw.isNotEmpty) {
      final parsed = _decodeCatalog(raw);
      if (parsed.isNotEmpty) return parsed;
    }
    return resetCatalogToBundled();
  }

  @override
  Future<void> saveCatalog(List<DeviceProfile> profiles) async {
    final prefs = await _preferencesLoader();
    await prefs.setString(
      _catalogKey,
      jsonEncode({
        'schemaVersion': 1,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
        'profiles': [for (final p in profiles) p.toJson()],
      }),
    );
  }

  @override
  Future<List<DeviceProfile>> resetCatalogToBundled() async {
    try {
      final assetJson = await _bundle.loadString(catalogAssetPath);
      final parsed = _decodeCatalog(assetJson);
      if (parsed.isNotEmpty) {
        await saveCatalog(parsed);
      }
      return parsed;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<String?> loadActiveProfileId() async {
    final prefs = await _preferencesLoader();
    return prefs.getString(_activeIdKey);
  }

  @override
  Future<void> saveActiveProfileId(String? profileId) async {
    final prefs = await _preferencesLoader();
    if (profileId == null || profileId.isEmpty) {
      await prefs.remove(_activeIdKey);
    } else {
      await prefs.setString(_activeIdKey, profileId);
    }
  }

  @override
  Future<bool> loadRandomizeEachVisit() async {
    final prefs = await _preferencesLoader();
    return prefs.getBool(_randomModeKey) ?? false;
  }

  @override
  Future<void> saveRandomizeEachVisit(bool enabled) async {
    final prefs = await _preferencesLoader();
    await prefs.setBool(_randomModeKey, enabled);
  }

  @override
  Future<List<ProfileHistoryEntry>> loadHistory() async {
    final prefs = await _preferencesLoader();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(ProfileHistoryEntry.fromJson)
          .whereType<ProfileHistoryEntry>()
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveHistory(List<ProfileHistoryEntry> entries) async {
    final prefs = await _preferencesLoader();
    final capped = entries.take(100).toList(growable: false);
    await prefs.setString(
      _historyKey,
      jsonEncode([for (final entry in capped) entry.toJson()]),
    );
  }

  List<DeviceProfile> _decodeCatalog(String raw) {
    try {
      final decoded = jsonDecode(raw);
      final rawProfiles = switch (decoded) {
        {'profiles': final List<Object?> items} => items,
        final List<Object?> items => items,
        _ => const <Object?>[],
      };
      return rawProfiles
          .map(DeviceProfile.fromJson)
          .whereType<DeviceProfile>()
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}
