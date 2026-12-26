import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/site_avatar.dart';

/// Chrome-style New Tab Page rendered when a tab is in
/// [BrowserLoadStatus.idle]: wordmark, search box, shortcut tiles, and a card
/// of recent visits.
class BrowserStartPage extends StatelessWidget {
  const BrowserStartPage({
    super.key,
    required this.searchEngine,
    required this.privacyMode,
    required this.bookmarks,
    required this.history,
    required this.onNavigate,
    required this.onOpenSettings,
    required this.onFocusSearch,
  });

  final SearchEngine searchEngine;
  final PrivacyMode privacyMode;
  final List<BookmarkItem> bookmarks;
  final List<HistoryEntry> history;
  final ValueChanged<String> onNavigate;
  final VoidCallback onOpenSettings;

  /// Tapping the search box hands focus to the toolbar omnibox, as in Chrome.
  final VoidCallback onFocusSearch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shortcuts = bookmarks.take(8).toList();
    final recent = history.take(5).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 56),
              Text(
                'Mini Browser',
                textAlign: TextAlign.center,
                style: theme.textTheme.displaySmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 32),
              _SearchBox(
                hint: '${searchEngine.displayName} orqali qidiring yoki URL '
                    'kiriting',
                onTap: onFocusSearch,
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: Icon(privacyMode.icon),
                    label: Text(privacyMode.label),
                    onPressed: onOpenSettings,
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.search),
                    label: Text(searchEngine.displayName),
                    onPressed: onOpenSettings,
                  ),
                ],
              ),
              if (shortcuts.isNotEmpty) ...[
                const SizedBox(height: 32),
                _ShortcutGrid(shortcuts: shortcuts, onNavigate: onNavigate),
              ],
              if (recent.isNotEmpty) ...[
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 12),
                  child: Text(
                    "So'nggi tashriflar",
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Material(
                  color: scheme.surfaceContainerLow,
                  borderRadius:
                      BorderRadius.circular(BrowserTheme.cardRadius),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final entry in recent)
                        ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 16),
                          leading: SiteAvatar(label: entry.host, size: 36),
                          title: Text(
                            entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            entry.host,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => onNavigate(entry.url),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.hint, required this.onTap});

  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      key: const ValueKey<String>('start_page_search_box'),
      color: BrowserTheme.omniboxColor(scheme),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Icon(Icons.search, color: scheme.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chrome's "most visited" tiles: round site badges with a caption, four per
/// row on phones.
class _ShortcutGrid extends StatelessWidget {
  const _ShortcutGrid({required this.shortcuts, required this.onNavigate});

  final List<BookmarkItem> shortcuts;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = constraints.maxWidth / 4;
        return Wrap(
          runSpacing: 12,
          children: [
            for (final bookmark in shortcuts)
              SizedBox(
                width: tileWidth,
                child: _ShortcutTile(
                  title: bookmark.title,
                  host: bookmark.host,
                  onTap: () => onNavigate(bookmark.url),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.title,
    required this.host,
    required this.onTap,
  });

  final String title;
  final String host;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final caption = title.trim().isNotEmpty ? title.trim() : host;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SiteAvatar(
              label: host.isNotEmpty ? host : caption,
              size: 48,
              backgroundColor: scheme.surfaceContainer,
            ),
            const SizedBox(height: 8),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
