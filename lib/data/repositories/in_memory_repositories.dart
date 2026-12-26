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

/// In-memory [DeviceProfileRepository] used by tests and non-persistent setups.
final class InMemoryDeviceProfileRepository implements DeviceProfileRepository {
  InMemoryDeviceProfileRepository({
    this._active,
    List<DeviceProfile>? saved,
    this._randomizeEachVisit = false,
  }) : _saved = List<DeviceProfile>.from(saved ?? const []);

  DeviceProfile? _active;
  bool _randomizeEachVisit;
  final List<DeviceProfile> _saved;

  @override
  Future<DeviceProfile?> loadActive() async => _active;

  @override
  Future<void> saveActive(DeviceProfile? profile) async {
    _active = profile;
  }

  @override
  Future<List<DeviceProfile>> getSaved() async => List.unmodifiable(_saved);

  @override
  Future<void> save(DeviceProfile profile) async {
    _saved.removeWhere((existing) => existing.id == profile.id);
    _saved.insert(0, profile);
  }

  @override
  Future<void> remove(String id) async {
    _saved.removeWhere((existing) => existing.id == id);
  }

  @override
  Future<bool> loadRandomizeEachVisit() async => _randomizeEachVisit;

  @override
  Future<void> saveRandomizeEachVisit(bool enabled) async {
    _randomizeEachVisit = enabled;
  }
}
