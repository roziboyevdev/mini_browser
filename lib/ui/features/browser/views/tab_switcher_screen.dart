import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/glass_app_bar.dart';
import 'package:mini_browser/ui/core/widgets/site_avatar.dart';

/// Full-screen tab grid for switching, creating, and closing tabs. The active
/// tab is highlighted with the accent color; a tab also closes when it is
/// swiped sideways.
class TabSwitcherScreen extends StatefulWidget {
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
  State<TabSwitcherScreen> createState() => _TabSwitcherScreenState();
}

class _TabSwitcherScreenState extends State<TabSwitcherScreen> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: BrowserTheme.groupedBackground(scheme),
      floatingActionButton: SpringBuilder(
        value: 1,
        initialValue: 0,
        spring: MaterialSpring.fastSpatial,
        builder: (context, scale, child) =>
            Transform.scale(scale: math.max(0, scale), child: child),
        child: FloatingActionButton.extended(
          key: const ValueKey<String>('new_tab_sheet_btn'),
          onPressed: () {
            Navigator.of(context).pop();
            widget.onCreateTab();
          },
          icon: const Icon(Icons.add_rounded, size: 28),
          label: const Text('Yangi oyna'),
        ),
      ),
      body: Stack(
        children: [
          SafeArea(
            top: false,
            bottom: false,
            child: _TabGrid(
              scroll: _scroll,
              tabs: widget.tabs,
              activeTabId: widget.activeTabId,
              onCloseTab: (id) {
                HapticFeedback.lightImpact();
                widget.onCloseTab(id);
              },
              onSelectTab: (id) {
                Navigator.of(context).pop();
                widget.onSelectTab(id);
              },
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: GlassAppBar(
              title: '${widget.tabs.length} ta oyna',
              scroll: _scroll,
            ),
          ),
        ],
      ),
    );
  }
}

/// Grid whose cards spring in, shrink away when closed, and glide into the
/// gaps others leave.
class _TabGrid extends StatefulWidget {
  const _TabGrid({
    required this.scroll,
    required this.tabs,
    required this.activeTabId,
    required this.onSelectTab,
    required this.onCloseTab,
  });

  final ScrollController scroll;
  final List<BrowserTab> tabs;
  final String activeTabId;
  final ValueChanged<String> onSelectTab;
  final ValueChanged<String> onCloseTab;

  @override
  State<_TabGrid> createState() => _TabGridState();
}

class _TabGridState extends State<_TabGrid> {
  static const double _gap = 12;

  /// Closed tabs still shrinking away, with the slot they occupied.
  final Map<String, (BrowserTab, int)> _leaving = {};

  /// Tabs swiped off the screen, which need no farewell.
  final Set<String> _swiped = {};

  @override
  void didUpdateWidget(_TabGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    final open = {for (final tab in widget.tabs) tab.id};
    for (final (index, tab) in oldWidget.tabs.indexed) {
      if (!open.contains(tab.id) && !_swiped.contains(tab.id)) {
        _leaving[tab.id] = (tab, index);
      }
    }
  }

  Widget _buildCard(BrowserTab tab) => _TabCard(
    tab: tab,
    isActive: tab.id == widget.activeTabId,
    onClose: () => widget.onCloseTab(tab.id),
    onTap: () => widget.onSelectTab(tab.id),
  );

  @override
  Widget build(BuildContext context) {
    final top = GlassAppBar.extentOf(context);
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - 2 * _gap;
        final columns = math.max(2, (width / 240).ceil());
        final cardWidth = (width - _gap * (columns - 1)) / columns;
        final cardHeight = cardWidth / 0.82;
        final tabs = [
          for (final tab in widget.tabs)
            if (!_swiped.contains(tab.id)) tab,
        ];

        Widget place(int index, String id, Widget child) => AnimatedPositioned(
          key: ValueKey<String>('tab_card_$id'),
          duration: MaterialSpring.defaultSpatial.duration,
          curve: MaterialSpring.defaultSpatial,
          left: index % columns * (cardWidth + _gap),
          top: index ~/ columns * (cardHeight + _gap),
          width: cardWidth,
          height: cardHeight,
          child: child,
        );

        return SingleChildScrollView(
          controller: widget.scroll,
          padding: EdgeInsets.fromLTRB(_gap, top + 4, _gap, bottom + 104),
          child: SizedBox(
            height: (tabs.length / columns).ceil() * (cardHeight + _gap),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final MapEntry(key: id, value: (tab, index))
                    in _leaving.entries)
                  place(
                    index,
                    id,
                    _SpringCard(
                      isShown: false,
                      order: 0,
                      onGone: () => setState(() => _leaving.remove(id)),
                      child: _buildCard(tab),
                    ),
                  ),
                for (final (index, tab) in tabs.indexed)
                  place(
                    index,
                    tab.id,
                    _SpringCard(
                      isShown: true,
                      order: index,
                      child: Dismissible(
                        key: ValueKey<String>('tab_swipe_${tab.id}'),
                        resizeDuration: null,
                        onDismissed: (_) {
                          setState(() => _swiped.add(tab.id));
                          widget.onCloseTab(tab.id);
                        },
                        child: _buildCard(tab),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SpringCard extends StatelessWidget {
  const _SpringCard({
    required this.isShown,
    required this.order,
    required this.child,
    this.onGone,
  });

  final bool isShown;
  final int order;
  final VoidCallback? onGone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SpringBuilder(
      value: isShown ? 1 : 0,
      // Later cards start further back, which staggers them.
      initialValue: -0.12 * math.min(order, 6),
      spring: isShown
          ? MaterialSpring.defaultSpatial
          : MaterialSpring.defaultEffects,
      onSettled: (value) {
        if (value == 0) onGone?.call();
      },
      builder: (context, value, child) => Opacity(
        opacity: unit(value),
        child: Transform.scale(scale: 0.6 + 0.4 * value, child: child),
      ),
      child: IgnorePointer(ignoring: !isShown, child: child),
    );
  }
}

class _TabCard extends StatelessWidget {
  const _TabCard({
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
    final frame = isActive ? scheme.primary : scheme.surfaceContainerHigh;
    final onFrame = isActive ? scheme.onPrimary : scheme.onSurface;
    final host = tab.url?.host ?? '';

    return Material(
      color: frame,
      borderRadius: BorderRadius.circular(isActive ? 32 : 24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 46,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Icon(
                    tab.isHomePage
                        ? Icons.search_rounded
                        : Icons.public_rounded,
                    size: 18,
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
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: onFrame,
                    tooltip: 'Yopish',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 46,
                      height: 46,
                    ),
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(5, 0, 5, 5),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(isActive ? 27 : 19),
                ),
                padding: const EdgeInsets.all(12),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SiteAvatar(
                      label: host,
                      icon: tab.isHomePage || host.isEmpty
                          ? Icons.search_rounded
                          : null,
                      size: 64,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tab.isHomePage ? 'Yangi sahifa' : tab.displayHost,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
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
