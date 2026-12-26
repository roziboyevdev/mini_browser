import 'dart:convert';

import 'package:mini_browser/domain/abstractions/storage_repositories.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [DeviceProfileRepository] persisting profiles as JSON in shared preferences,
/// so the applied profile survives app restarts.
final class SharedPrefsDeviceProfileRepository
    implements DeviceProfileRepository {
  SharedPrefsDeviceProfileRepository({this._preferences});

  static const String _activeKey = 'device_profile.active';
  static const String _savedKey = 'device_profile.saved';
  static const String _randomizeKey = 'device_profile.randomize_each_visit';

  SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async =>
      _preferences ??= await SharedPreferences.getInstance();

  @override
  Future<DeviceProfile?> loadActive() async {
    final raw = (await _prefs).getString(_activeKey);
    if (raw == null) return null;
    return DeviceProfile.fromJson(_tryDecode(raw));
  }

  @override
  Future<void> saveActive(DeviceProfile? profile) async {
    final prefs = await _prefs;
    if (profile == null) {
      await prefs.remove(_activeKey);
    } else {
      await prefs.setString(_activeKey, jsonEncode(profile.toJson()));
    }
  }

  @override
  Future<List<DeviceProfile>> getSaved() async {
    final raw = (await _prefs).getString(_savedKey);
    if (raw == null) return const [];
    final decoded = _tryDecode(raw);
    if (decoded is! List) return const [];
    return List.unmodifiable(
      decoded.map(DeviceProfile.fromJson).whereType<DeviceProfile>(),
    );
  }

  @override
  Future<void> save(DeviceProfile profile) async {
    final saved = [
      profile,
      ...(await getSaved()).where((existing) => existing.id != profile.id),
    ];
    await _writeSaved(saved);
  }

  @override
  Future<void> remove(String id) async {
    final saved = (await getSaved()).where((existing) => existing.id != id);
    await _writeSaved(saved.toList());
  }

  @override
  Future<bool> loadRandomizeEachVisit() async =>
      (await _prefs).getBool(_randomizeKey) ?? false;

  @override
  Future<void> saveRandomizeEachVisit(bool enabled) async {
    await (await _prefs).setBool(_randomizeKey, enabled);
  }

  Future<void> _writeSaved(List<DeviceProfile> profiles) async {
    await (await _prefs).setString(
      _savedKey,
      jsonEncode(profiles.map((profile) => profile.toJson()).toList()),
    );
  }

  Object? _tryDecode(String raw) {
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }
}
