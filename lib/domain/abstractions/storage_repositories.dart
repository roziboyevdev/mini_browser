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

/// Persistence contract for the active and saved Android device profiles.
abstract interface class DeviceProfileRepository {
  /// Profile currently applied to the browser, or `null` for the engine default.
  Future<DeviceProfile?> loadActive();

  /// Persists [profile] as the applied one; `null` restores the engine default.
  Future<void> saveActive(DeviceProfile? profile);

  /// Profiles the user saved for reuse, newest first.
  Future<List<DeviceProfile>> getSaved();

  /// Adds [profile] to the saved list, replacing an entry with the same id.
  Future<void> save(DeviceProfile profile);

  Future<void> remove(String id);

  /// Whether a new random profile is picked for every visit.
  Future<bool> loadRandomizeEachVisit();

  Future<void> saveRandomizeEachVisit(bool enabled);
}
