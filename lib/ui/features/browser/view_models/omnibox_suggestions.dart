import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';

/// Where an [OmniboxSuggestion] comes from.
enum OmniboxSuggestionKind {
  search(Icons.search_rounded),
  address(Icons.public_rounded),
  openTab(Icons.tab_rounded),
  bookmark(Icons.star_rounded),
  history(Icons.history_rounded);

  const OmniboxSuggestionKind(this.icon);

  final IconData icon;
}

/// One row offered below the expanded omnibox.
@immutable
class OmniboxSuggestion {
  const OmniboxSuggestion({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.target,
  });

  final OmniboxSuggestionKind kind;
  final String title;
  final String subtitle;

  /// Tab id for [OmniboxSuggestionKind.openTab], otherwise the text to load.
  final String target;
}

/// Suggests what to open for [query] using only data already on the device:
/// nothing typed is sent anywhere before the user submits it.
///
/// [resolved] is where [query] itself would lead.
List<OmniboxSuggestion> buildOmniboxSuggestions({
  required String query,
  required Uri? resolved,
  required SearchEngine searchEngine,
  required List<BrowserTab> tabs,
  required String activeTabId,
  required List<BookmarkItem> bookmarks,
  required List<HistoryEntry> history,
  int limit = 10,
}) {
  final needle = query.trim().toLowerCase();
  final suggestions = <OmniboxSuggestion>[];

  if (needle.isNotEmpty) {
    final isSearch =
        resolved == null ||
        resolved == searchEngine.buildSearchUri(query.trim());
    suggestions.add(
      OmniboxSuggestion(
        kind: isSearch
            ? OmniboxSuggestionKind.search
            : OmniboxSuggestionKind.address,
        title: query.trim(),
        subtitle: isSearch
            ? '${searchEngine.displayName} orqali qidirish'
            : 'Manzilni ochish',
        target: query.trim(),
      ),
    );
  }

  bool matches(String title, String url) =>
      title.toLowerCase().contains(needle) ||
      url.toLowerCase().contains(needle);

  // The same page often differs only in the slash after its host.
  final seen = <String>{};
  bool isNew(String url) =>
      seen.add(url.endsWith('/') ? url.substring(0, url.length - 1) : url);

  for (final tab in tabs) {
    // Reopening the page already on screen is no suggestion.
    if (tab.id == activeTabId && tab.url != null) isNew('${tab.url}');
  }
  for (final tab in tabs) {
    final url = tab.url?.toString();
    if (url == null || tab.id == activeTabId) continue;
    if (!matches(tab.displayTitle, url) || !isNew(url)) continue;
    suggestions.add(
      OmniboxSuggestion(
        kind: OmniboxSuggestionKind.openTab,
        title: tab.displayTitle,
        subtitle: 'Ochiq oyna · ${tab.displayHost}',
        target: tab.id,
      ),
    );
  }
  for (final item in bookmarks) {
    if (!matches(item.title, item.url) || !isNew(item.url)) continue;
    suggestions.add(
      OmniboxSuggestion(
        kind: OmniboxSuggestionKind.bookmark,
        title: item.title,
        subtitle: item.host,
        target: item.url,
      ),
    );
  }
  for (final entry in history) {
    if (!matches(entry.title, entry.url) || !isNew(entry.url)) continue;
    suggestions.add(
      OmniboxSuggestion(
        kind: OmniboxSuggestionKind.history,
        title: entry.title,
        subtitle: entry.host,
        target: entry.url,
      ),
    );
  }
  return suggestions.take(limit).toList(growable: false);
}
