import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_app_menu.dart';

/// Buttons of the top toolbar: home, one shortcut action, the tab counter,
/// and the overflow menu. The space between them belongs to the omnibox,
/// which floats above the toolbar.
class BrowserToolbar extends StatelessWidget {
  const BrowserToolbar({
    super.key,
    required this.tab,
    required this.tabCount,
    required this.isBookmarked,
    required this.privacyMode,
    required this.onCommand,
    required this.onBurnSession,
    required this.onOpenTabSwitcher,
    required this.onMenuSelected,
  });

  static const double _buttonWidth = 44;

  /// Width taken by the buttons before and after the omnibox pill.
  static const double leadingWidth = 4 + _buttonWidth + 4;
  static const double trailingWidth = 4 + 3 * _buttonWidth + 4;

  /// Vertical place of the omnibox pill. The rest of the toolbar below it is
  /// left for the page load indicator.
  static const double pillTop = 5;
  static const double pillHeight = 48;

  final BrowserTab tab;
  final int tabCount;
  final bool isBookmarked;
  final PrivacyMode privacyMode;
  final ValueChanged<NavigationCommand> onCommand;
  final VoidCallback onBurnSession;

  /// Receives the context of the tab button, which the tab grid grows out of.
  final ValueChanged<BuildContext> onOpenTabSwitcher;
  final ValueChanged<BrowserMenuOption> onMenuSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: BrowserTheme.toolbarHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, pillTop, 4, 0),
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: pillHeight,
            child: Row(
              children: [
                // The start page is home already.
                SpringBuilder(
                  value: tab.isHomePage ? 0 : 1,
                  builder: (context, shown, child) => Opacity(
                    opacity: unit(shown),
                    child: Transform.scale(
                      scale: math.max(0, shown),
                      child: child,
                    ),
                  ),
                  child: _ToolbarButton(
                    key: const ValueKey<String>('cmd_home'),
                    icon: NavigationCommand.home.icon,
                    tooltip: NavigationCommand.home.label,
                    onPressed: tab.isHomePage
                        ? null
                        : () => onCommand(NavigationCommand.home),
                  ),
                ),
                const Spacer(),
                if (privacyMode.isEphemeral)
                  _ToolbarButton(
                    key: const ValueKey<String>('burn_session_btn'),
                    icon: Icons.local_fire_department_rounded,
                    tooltip: 'Cookie va sessiyani tozalash',
                    onPressed: onBurnSession,
                  )
                else
                  _ToolbarButton(
                    key: const ValueKey<String>('new_tab_btn'),
                    icon: Icons.add_rounded,
                    tooltip: 'Yangi oyna',
                    onPressed: () => onMenuSelected(BrowserMenuOption.newTab),
                  ),
                Builder(
                  builder: (context) => _TabCountButton(
                    count: tabCount,
                    onPressed: () => onOpenTabSwitcher(context),
                  ),
                ),
                SizedBox(
                  width: _buttonWidth,
                  child: BrowserAppMenu(
                    tab: tab,
                    isBookmarked: isBookmarked,
                    onSelected: onMenuSelected,
                    onCommand: onCommand,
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

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(
        width: BrowserToolbar._buttonWidth,
        height: BrowserToolbar.pillHeight,
      ),
      onPressed: onPressed,
    );
  }
}

/// Tab switcher button: the open-tab count inside a rounded square that hops
/// whenever the count changes.
class _TabCountButton extends StatelessWidget {
  const _TabCountButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    return IconButton(
      key: const ValueKey<String>('tab_switcher_btn'),
      tooltip: 'Oynalar',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(
        width: BrowserToolbar._buttonWidth,
        height: BrowserToolbar.pillHeight,
      ),
      onPressed: onPressed,
      icon: SpringBuilder(
        key: ValueKey<int>(count),
        value: 1,
        initialValue: 0.6,
        spring: MaterialSpring.fastSpatial,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Container(
          width: 23,
          height: 23,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color, width: 2),
          ),
          child: Text(
            count > 99 ? '99+' : '$count',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: color,
              fontSize: count > 99 ? 8 : (count > 9 ? 10.5 : 12),
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
