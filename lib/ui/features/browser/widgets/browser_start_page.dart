import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/expressive_button_group.dart';
import 'package:mini_browser/ui/core/widgets/settings_group.dart';
import 'package:mini_browser/ui/core/widgets/site_avatar.dart';

/// New tab page rendered when a tab is in [BrowserLoadStatus.idle]: brand
/// mark, room for the omnibox, current modes, shortcut tiles, and recent
/// visits.
///
/// The search box itself is the omnibox, which floats above this page at
/// [searchBoxTop].
class BrowserStartPage extends StatelessWidget {
  const BrowserStartPage({
    super.key,
    required this.scrollController,
    required this.searchEngine,
    required this.privacyMode,
    required this.bookmarks,
    required this.history,
    required this.onNavigate,
    required this.onOpenSettings,
  });

  static const double maxWidth = 560;
  static const double searchBoxHeight = 64;

  static const double _topGap = 28;
  static const double _markSize = 96;
  static const double _wordmarkHeight = 48;
  static const double _wordmarkGap = 14;
  static const double _searchGap = 28;

  /// Offset of the search box from the top of the page content.
  static const double searchBoxTop =
      _topGap + _markSize + _wordmarkGap + _wordmarkHeight + _searchGap;

  final ScrollController scrollController;
  final SearchEngine searchEngine;
  final PrivacyMode privacyMode;
  final List<BookmarkItem> bookmarks;
  final List<HistoryEntry> history;
  final ValueChanged<String> onNavigate;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shortcuts = bookmarks.take(8).toList();
    final recent = history.take(5).toList();

    return SingleChildScrollView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: _topGap),
              const Center(child: _BrandMark(size: _markSize)),
              const SizedBox(height: _wordmarkGap),
              SizedBox(
                height: _wordmarkHeight,
                child: FittedBox(
                  child: Text(
                    'Mini Browser',
                    style: theme.textTheme.displaySmall,
                  ),
                ),
              ),
              const SizedBox(height: _searchGap + searchBoxHeight + 12),
              ExpressiveButtonGroup(
                spacing: 6,
                children: [
                  _ModeTile(
                    icon: privacyMode.icon,
                    label: privacyMode.label,
                    isLeading: true,
                    onTap: onOpenSettings,
                  ),
                  _ModeTile(
                    icon: Icons.search_rounded,
                    label: searchEngine.displayName,
                    isLeading: false,
                    onTap: onOpenSettings,
                  ),
                ],
              ),
              if (shortcuts.isNotEmpty) ...[
                const SizedBox(height: 28),
                _ShortcutGrid(shortcuts: shortcuts, onNavigate: onNavigate),
              ],
              if (recent.isNotEmpty) ...[
                const SettingsSectionHeader("So'nggi tashriflar"),
                SettingsGroup(
                  children: [
                    for (final entry in recent)
                      ListTile(
                        leading: SiteAvatar(label: entry.host),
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
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The app's mark: a compass in an expressive shape. A tap spins it into the
/// next shape.
class _BrandMark extends StatefulWidget {
  const _BrandMark({required this.size});

  final double size;

  @override
  State<_BrandMark> createState() => _BrandMarkState();
}

class _BrandMarkState extends State<_BrandMark> {
  static const List<MaterialShape> _shapes = [
    MaterialShape.circle,
    MaterialShape.cookie9,
    MaterialShape.sunny,
    MaterialShape.clover,
    MaterialShape.softBurst,
    MaterialShape.cookie4,
  ];

  int _step = 1;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => _step += 1);
        },
        child: SpringBuilder(
          value: _step.toDouble(),
          initialValue: 0,
          spring: MaterialSpring.slowSpatial,
          builder: (context, value, _) {
            final from = math.max(0, _step - 1);
            final turn = value * math.pi / 2;
            return Transform.scale(
              scale: math.min(1, 0.4 + value * 0.6),
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: ShapeDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [scheme.primary, scheme.secondary],
                  ),
                  shape: MaterialShapeBorder(
                    _shapes[from % _shapes.length],
                    target: _shapes[_step % _shapes.length],
                    morph: value - from,
                    rotation: turn,
                  ),
                ),
                child: Transform.rotate(
                  angle: turn * 4,
                  child: Icon(
                    Icons.explore_rounded,
                    size: widget.size * 0.56,
                    color: scheme.onPrimary,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Current privacy mode or search engine; opens the settings to change it.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.label,
    required this.isLeading,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isLeading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const outer = Radius.circular(28);
    const inner = Radius.circular(BrowserTheme.joinRadius + 2);
    final foreground = isLeading
        ? scheme.onPrimaryContainer
        : scheme.onSecondaryContainer;

    return Material(
      color: isLeading ? scheme.primaryContainer : scheme.secondaryContainer,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.horizontal(
        left: isLeading ? outer : inner,
        right: isLeading ? inner : outer,
      ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: foreground),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: foreground,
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

/// Bookmarked sites: expressive badges with a caption, four per row on
/// phones, springing in one after another.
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
            for (final (index, bookmark) in shortcuts.indexed)
              SizedBox(
                key: ValueKey<String>(bookmark.url),
                width: tileWidth,
                child: SpringBuilder(
                  value: 1,
                  // Later tiles start further back, which staggers them.
                  initialValue: -0.35 * index,
                  spring: MaterialSpring.slowSpatial,
                  builder: (context, value, child) => Opacity(
                    opacity: unit(value),
                    child: Transform.scale(
                      scale: math.max(0, value),
                      child: child,
                    ),
                  ),
                  child: _ShortcutTile(
                    title: bookmark.title,
                    host: bookmark.host,
                    onTap: () => onNavigate(bookmark.url),
                  ),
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
    final caption = title.trim().isNotEmpty ? title.trim() : host;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(BrowserTheme.cardRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SiteAvatar(label: host.isNotEmpty ? host : caption, size: 60),
            const SizedBox(height: 10),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
