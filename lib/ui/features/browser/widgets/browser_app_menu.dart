import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/widgets/expressive_button_group.dart';
import 'package:mini_browser/ui/core/widgets/expressive_menu.dart';

/// Overflow ("three dots") menu: a button group of page actions on top,
/// followed by grouped destinations.
class BrowserAppMenu extends StatelessWidget {
  const BrowserAppMenu({
    super.key,
    required this.tab,
    required this.isBookmarked,
    required this.onSelected,
    required this.onCommand,
  });

  final BrowserTab tab;
  final bool isBookmarked;
  final ValueChanged<BrowserMenuOption> onSelected;
  final ValueChanged<NavigationCommand> onCommand;

  static const List<List<BrowserMenuOption>> _groups = [
    [BrowserMenuOption.newTab],
    [
      BrowserMenuOption.openHistory,
      BrowserMenuOption.clearData,
      BrowserMenuOption.openBookmarks,
    ],
    [BrowserMenuOption.burnSession, BrowserMenuOption.openSettings],
  ];

  Future<void> _open(BuildContext context) async {
    final option = await showExpressiveMenu<BrowserMenuOption>(
      anchor: context,
      header: _buildActions(),
      groups: [
        for (final group in _groups)
          [
            for (final option in group)
              ExpressiveMenuItem(
                value: option,
                icon: option.icon,
                label: option.label,
              ),
          ],
      ],
    );
    if (option != null) onSelected(option);
  }

  Widget _buildActions() {
    final reloadOrStop = tab.status.isBusy
        ? NavigationCommand.stop
        : NavigationCommand.reload;
    // Android relies on the system back gesture; other platforms have none,
    // so the menu carries an explicit back action.
    final showBack = defaultTargetPlatform != TargetPlatform.android;

    return ExpressiveButtonGroup(
      spacing: 4,
      children: [
        if (showBack)
          _MenuAction(
            keyName: 'cmd_back',
            icon: NavigationCommand.back.icon,
            tooltip: NavigationCommand.back.label,
            onPressed: tab.canGoBack
                ? () => onCommand(NavigationCommand.back)
                : null,
          ),
        _MenuAction(
          keyName: 'cmd_forward',
          icon: NavigationCommand.forward.icon,
          tooltip: NavigationCommand.forward.label,
          onPressed: tab.canGoForward
              ? () => onCommand(NavigationCommand.forward)
              : null,
        ),
        _MenuAction(
          keyName: 'bookmark_toggle_btn',
          icon: isBookmarked ? Icons.star_rounded : Icons.star_outline_rounded,
          tooltip: isBookmarked
              ? "Xatcho'pdan olib tashlash"
              : "Xatcho'pga qo'shish",
          isSelected: isBookmarked,
          onPressed: tab.url != null
              ? () => onSelected(BrowserMenuOption.toggleBookmark)
              : null,
        ),
        _MenuAction(
          keyName: 'cmd_${reloadOrStop.name}',
          icon: reloadOrStop.icon,
          tooltip: reloadOrStop.label,
          onPressed: tab.url != null ? () => onCommand(reloadOrStop) : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey<String>('browser_menu_btn'),
      icon: const Icon(Icons.more_vert),
      tooltip: 'Menyu',
      padding: EdgeInsets.zero,
      onPressed: () => unawaited(_open(context)),
    );
  }
}

/// Icon-only page action inside the menu. Closes the menu when used.
class _MenuAction extends StatelessWidget {
  const _MenuAction({
    required this.keyName,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.isSelected = false,
  });

  final String keyName;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      key: ValueKey<String>(keyName),
      icon: Icon(icon),
      tooltip: tooltip,
      style: IconButton.styleFrom(
        fixedSize: const Size.fromHeight(52),
        backgroundColor: isSelected
            ? scheme.primary
            : scheme.secondaryContainer,
        foregroundColor: isSelected
            ? scheme.onPrimary
            : scheme.onSecondaryContainer,
        disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.06),
      ),
      onPressed: onPressed == null
          ? null
          : () {
              Navigator.of(context).pop();
              onPressed!();
            },
    );
  }
}
