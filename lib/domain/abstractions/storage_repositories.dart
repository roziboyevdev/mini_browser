import 'package:mini_browser/domain/models/browser_models.dart';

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
