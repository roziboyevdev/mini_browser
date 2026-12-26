import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';

/// Home/Start page rendered when a tab is in [BrowserLoadStatus.idle].
class BrowserStartPage extends StatelessWidget {
  const BrowserStartPage({
    super.key,
    required this.searchEngine,
    required this.privacyMode,
    required this.bookmarks,
    required this.history,
    required this.onNavigate,
    required this.onOpenSettings,
  });

  final SearchEngine searchEngine;
  final PrivacyMode privacyMode;
  final List<BookmarkItem> bookmarks;
  final List<HistoryEntry> history;
  final ValueChanged<String> onNavigate;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Icon(
                Icons.explore_rounded,
                size: 52,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                'Mini Browser',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: Icon(privacyMode.icon, size: 16),
                    label: Text(privacyMode.label),
                    onPressed: onOpenSettings,
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.search_rounded, size: 16),
                    label: Text('Qidiruv: ${searchEngine.displayName}'),
                    onPressed: onOpenSettings,
                  ),
                ],
              ),
              const SizedBox(height: 28),
              if (bookmarks.isNotEmpty) ...[
                Text(
                  "Tezkor xatcho'plar",
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: bookmarks
                      .take(8)
                      .map(
                        (bookmark) => _QuickTile(
                          title: bookmark.title,
                          subtitle: bookmark.host,
                          onTap: () => onNavigate(bookmark.url),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (history.isNotEmpty) ...[
                const SizedBox(height: 28),
                Text(
                  "So'nggi tashriflar",
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  elevation: 0,
                  color: colorScheme.surfaceContainerLow,
                  child: Column(
                    children: history
                        .take(5)
                        .map(
                          (entry) => ListTile(
                            dense: true,
                            leading: const Icon(Icons.history_rounded, size: 20),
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
                        )
                        .toList(),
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

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final letter = title.isNotEmpty ? title[0].toUpperCase() : '?';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 112,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        child: Column(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              child: Text(
                letter,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
