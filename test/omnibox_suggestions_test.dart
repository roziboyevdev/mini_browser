import 'package:flutter_test/flutter_test.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/features/browser/view_models/omnibox_suggestions.dart';

void main() {
  final now = DateTime(2026);
  BookmarkItem bookmark(String title, String url) =>
      BookmarkItem(id: url, title: title, url: url, createdAt: now);
  HistoryEntry visit(String title, String url) =>
      HistoryEntry(id: url, title: title, url: url, visitedAt: now);

  List<OmniboxSuggestion> build(
    String query, {
    Uri? resolved,
    List<BrowserTab> tabs = const [],
    List<BookmarkItem> bookmarks = const [],
    List<HistoryEntry> history = const [],
  }) => buildOmniboxSuggestions(
    query: query,
    resolved: resolved,
    searchEngine: SearchEngine.google,
    tabs: tabs,
    activeTabId: 'active',
    bookmarks: bookmarks,
    history: history,
  );

  test('typed text comes first, as a search or as an address', () {
    final search = build(
      ' dart tili ',
      resolved: SearchEngine.google.buildSearchUri('dart tili'),
    );
    expect(search.single.kind, OmniboxSuggestionKind.search);
    expect(search.single.target, 'dart tili');

    final address = build('dart.dev', resolved: Uri.parse('https://dart.dev'));
    expect(address.single.kind, OmniboxSuggestionKind.address);
  });

  test('a page is offered once and the active page not at all', () {
    final suggestions = build(
      '',
      tabs: [
        BrowserTab(id: 'active', url: Uri.parse('https://dart.dev/')),
        BrowserTab(id: 'other', url: Uri.parse('https://flutter.dev/')),
      ],
      bookmarks: [
        bookmark('Dart', 'https://dart.dev'),
        bookmark('Flutter', 'https://flutter.dev'),
        bookmark('Google', 'https://www.google.com'),
      ],
      history: [visit('Google', 'https://www.google.com/')],
    );
    expect(suggestions.map((s) => (s.kind, s.target)), [
      (OmniboxSuggestionKind.openTab, 'other'),
      (OmniboxSuggestionKind.bookmark, 'https://www.google.com'),
    ]);
  });

  test('matches titles and addresses regardless of case', () {
    final suggestions = build(
      'FLUT',
      bookmarks: [
        bookmark('Flutter', 'https://example.com'),
        bookmark('Hujjatlar', 'https://docs.flutter.dev'),
        bookmark('Dart', 'https://dart.dev'),
      ],
    );
    expect(suggestions.skip(1).map((s) => s.title), ['Flutter', 'Hujjatlar']);
  });
}
