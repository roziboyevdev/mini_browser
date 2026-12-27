import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:mini_browser/domain/abstractions/storage_repositories.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/domain/models/device_profile.dart';

/// In-memory [BookmarkRepository] pre-populated with helpful starter links.
final class InMemoryBookmarkRepository implements BookmarkRepository {
  InMemoryBookmarkRepository({List<BookmarkItem>? initialBookmarks})
      : _items = List<BookmarkItem>.from(
          initialBookmarks ?? _defaultBookmarks(),
        );

  final List<BookmarkItem> _items;

  static List<BookmarkItem> _defaultBookmarks() {
    final now = DateTime.now();
    return [
      BookmarkItem(
        id: 'bm-google',
        title: 'Google',
        url: 'https://www.google.com',
        createdAt: now,
      ),
      BookmarkItem(
        id: 'bm-flutter',
        title: 'Flutter',
        url: 'https://flutter.dev',
        createdAt: now,
      ),
      BookmarkItem(
        id: 'bm-dart',
        title: 'Dart',
        url: 'https://dart.dev',
        createdAt: now,
      ),
      BookmarkItem(
        id: 'bm-wiki',
        title: 'Wikipedia',
        url: 'https://www.wikipedia.org',
        createdAt: now,
      ),
    ];
  }

  @override
  Future<List<BookmarkItem>> getAll() async => List.unmodifiable(_items);

  @override
  Future<void> add(BookmarkItem item) async {
    _items.removeWhere((existing) => existing.url == item.url);
    _items.insert(0, item);
  }

  @override
  Future<void> removeByUrl(String url) async {
    _items.removeWhere((item) => item.url == url);
  }

  @override
  Future<bool> isBookmarked(String url) async {
    return _items.any((item) => item.url == url);
  }
}

/// In-memory [HistoryRepository] storing visited pages newest-first.
final class InMemoryHistoryRepository implements HistoryRepository {
  final List<HistoryEntry> _entries = [];

  @override
  Future<List<HistoryEntry>> getAll() async => List.unmodifiable(_entries);

  @override
  Future<void> record(HistoryEntry entry) async {
    _entries.insert(0, entry);
    if (_entries.length > 200) {
      _entries.removeRange(200, _entries.length);
    }
  }

  @override
  Future<void> clear() async {
    _entries.clear();
  }
}

/// In-memory [SettingsRepository] holding active browser preferences.
final class InMemorySettingsRepository implements SettingsRepository {
  BrowserSettings _settings = const BrowserSettings();

  @override
  Future<BrowserSettings> load() async => _settings;

  @override
  Future<void> save(BrowserSettings settings) async {
    _settings = settings;
  }
}

/// In-memory [DeviceProfileCatalogRepository] that loads the bundled JSON
/// catalog into RAM when [bundle] is provided and persists nothing to disk.
final class InMemoryDeviceProfileCatalogRepository
    implements DeviceProfileCatalogRepository {
  InMemoryDeviceProfileCatalogRepository({
    List<DeviceProfile> initialCatalog = const [],
    String? activeProfileId,
    bool randomizeEachVisit = false,
    List<ProfileHistoryEntry> initialHistory = const [],
    AssetBundle? bundle,
    this.catalogAssetPath = 'assets/device_profiles/catalog.json',
  })  : _bundled = List<DeviceProfile>.from(initialCatalog),
        _catalog = List<DeviceProfile>.from(initialCatalog),
        _history = List<ProfileHistoryEntry>.from(initialHistory) {
    _bundle = bundle;
    _activeProfileId = activeProfileId;
    _randomizeEachVisit = randomizeEachVisit;
  }

  final String catalogAssetPath;
  AssetBundle? _bundle;
  final List<DeviceProfile> _bundled;
  List<DeviceProfile> _catalog;
  String? _activeProfileId;
  bool _randomizeEachVisit = false;
  List<ProfileHistoryEntry> _history;

  @override
  Future<List<DeviceProfile>> loadCatalog() async {
    if (_catalog.isNotEmpty) return List.unmodifiable(_catalog);
    return resetCatalogToBundled();
  }

  @override
  Future<void> saveCatalog(List<DeviceProfile> profiles) async {
    _catalog = List<DeviceProfile>.from(profiles);
  }

  @override
  Future<List<DeviceProfile>> resetCatalogToBundled() async {
    if (_bundled.isNotEmpty) {
      _catalog = List<DeviceProfile>.from(_bundled);
      return List.unmodifiable(_catalog);
    }
    final bundle = _bundle;
    if (bundle == null) return const [];
    try {
      final raw = await bundle.loadString(catalogAssetPath);
      final decoded = jsonDecode(raw);
      final rawProfiles = switch (decoded) {
        {'profiles': final List<Object?> items} => items,
        final List<Object?> items => items,
        _ => const <Object?>[],
      };
      _catalog = rawProfiles
          .map(DeviceProfile.fromJson)
          .whereType<DeviceProfile>()
          .toList(growable: false);
      return List.unmodifiable(_catalog);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<String?> loadActiveProfileId() async => _activeProfileId;

  @override
  Future<void> saveActiveProfileId(String? profileId) async {
    _activeProfileId = profileId;
  }

  @override
  Future<bool> loadRandomizeEachVisit() async => _randomizeEachVisit;

  @override
  Future<void> saveRandomizeEachVisit(bool enabled) async {
    _randomizeEachVisit = enabled;
  }

  @override
  Future<List<ProfileHistoryEntry>> loadHistory() async =>
      List.unmodifiable(_history);

  @override
  Future<void> saveHistory(List<ProfileHistoryEntry> entries) async {
    _history = List<ProfileHistoryEntry>.from(entries);
  }
}
