import 'package:flutter/material.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/site_avatar.dart';

/// Chrome-style full-screen tab grid for switching, creating, and closing
/// tabs. The active tab is highlighted with the accent color.
class TabSwitcherScreen extends StatelessWidget {
  const TabSwitcherScreen({
    super.key,
    required this.tabs,
    required this.activeTabId,
    required this.onSelectTab,
    required this.onCloseTab,
    required this.onCreateTab,
  });

  final List<BrowserTab> tabs;
  final String activeTabId;
  final ValueChanged<String> onSelectTab;
  final ValueChanged<String> onCloseTab;
  final VoidCallback onCreateTab;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: BrowserTheme.groupedBackground(scheme),
      appBar: AppBar(
        backgroundColor: BrowserTheme.groupedBackground(scheme),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Orqaga',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('${tabs.length} ta oyna'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey<String>('new_tab_sheet_btn'),
        onPressed: () {
          Navigator.of(context).pop();
          onCreateTab();
        },
        icon: const Icon(Icons.add),
        label: const Text('Yangi oyna'),
      ),
      body: SafeArea(
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
          ),
          itemCount: tabs.length,
          itemBuilder: (context, index) {
            final tab = tabs[index];
            return _TabCard(
              key: ValueKey<String>('tab_card_${tab.id}'),
              tab: tab,
              isActive: tab.id == activeTabId,
              onClose: () => onCloseTab(tab.id),
              onTap: () {
                Navigator.of(context).pop();
                onSelectTab(tab.id);
              },
            );
          },
        ),
      ),
    );
  }
}

class _TabCard extends StatelessWidget {
  const _TabCard({
    super.key,
    required this.tab,
    required this.isActive,
    required this.onTap,
    required this.onClose,
  });

  final BrowserTab tab;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final frame = isActive ? scheme.primary : scheme.surfaceContainerHighest;
    final onFrame = isActive ? scheme.onPrimary : scheme.onSurface;

    return Material(
      color: frame,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Icon(
                    tab.isHomePage ? Icons.search : Icons.public,
                    size: 16,
                    color: onFrame,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tab.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: onFrame,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    color: onFrame,
                    tooltip: 'Yopish',
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints.tightFor(width: 40, height: 40),
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(12),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SiteAvatar(
                      label: tab.url?.host ?? '',
                      icon: tab.isHomePage || (tab.url?.host ?? '').isEmpty
                          ? Icons.search
                          : null,
                      size: 48,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tab.isHomePage ? 'Yangi sahifa' : tab.displayHost,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
