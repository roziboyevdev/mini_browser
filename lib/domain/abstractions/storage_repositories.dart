import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/domain/models/device_profile.dart';

/// Persistence contract for saved bookmarks.
abstract interface class BookmarkRepository {
  Future<List<BookmarkItem>> getAll();
  Future<void> add(BookmarkItem item);
  Future<void> removeByUrl(String url);
  Future<bool> isBookmarked(String url);
}

/// Persistence contract for visited URL history.
abstract interface class HistoryRepository {
  Future<List<HistoryEntry>> getAll();
  Future<void> record(HistoryEntry entry);
  Future<void> clear();
}

/// Persistence contract for browser user preferences.
abstract interface class SettingsRepository {
  Future<BrowserSettings> load();
  Future<void> save(BrowserSettings settings);
}

/// Persistence contract for the dynamic device profile catalog, active
/// selection, random-on-refresh setting, and profile switch history.
abstract interface class DeviceProfileCatalogRepository {
  Future<List<DeviceProfile>> loadCatalog();
  Future<void> saveCatalog(List<DeviceProfile> profiles);
  Future<List<DeviceProfile>> resetCatalogToBundled();

  Future<String?> loadActiveProfileId();
  Future<void> saveActiveProfileId(String? profileId);

  Future<bool> loadRandomizeEachVisit();
  Future<void> saveRandomizeEachVisit(bool enabled);

  Future<List<ProfileHistoryEntry>> loadHistory();
  Future<void> saveHistory(List<ProfileHistoryEntry> entries);
}
