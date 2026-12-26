import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';

/// Chrome-style overflow ("three dots") menu: a row of page actions on top,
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

  PopupMenuItem<BrowserMenuOption> _item(BrowserMenuOption option) {
    return PopupMenuItem<BrowserMenuOption>(
      value: option,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(option.icon, size: 24),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              option.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reloadOrStop =
        tab.status.isBusy ? NavigationCommand.stop : NavigationCommand.reload;
    // Android relies on the system back gesture, exactly like Chrome; other
    // platforms have none, so the menu carries an explicit back action.
    final showBack = defaultTargetPlatform != TargetPlatform.android;

    return PopupMenuButton<BrowserMenuOption>(
      key: const ValueKey<String>('browser_menu_btn'),
      icon: const Icon(Icons.more_vert),
      tooltip: 'Menyu',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 248, maxWidth: 304),
      menuPadding: const EdgeInsets.symmetric(vertical: 4),
      onSelected: onSelected,
      itemBuilder: (context) => [
        _MenuActionRow(
          actions: [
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
              icon: isBookmarked ? Icons.star : Icons.star_outline,
              tooltip: isBookmarked
                  ? "Xatcho'pdan olib tashlash"
                  : "Xatcho'pga qo'shish",
              highlighted: isBookmarked,
              onPressed: tab.url != null
                  ? () => onSelected(BrowserMenuOption.toggleBookmark)
                  : null,
            ),
            _MenuAction(
              keyName: 'cmd_${reloadOrStop.name}',
              icon: reloadOrStop.icon,
              tooltip: reloadOrStop.label,
              onPressed:
                  tab.url != null ? () => onCommand(reloadOrStop) : null,
            ),
          ],
        ),
        const PopupMenuDivider(height: 9),
        _item(BrowserMenuOption.newTab),
        const PopupMenuDivider(height: 9),
        _item(BrowserMenuOption.openHistory),
        _item(BrowserMenuOption.clearData),
        _item(BrowserMenuOption.openBookmarks),
        const PopupMenuDivider(height: 9),
        _item(BrowserMenuOption.burnSession),
        _item(BrowserMenuOption.openSettings),
      ],
    );
  }
}

class _MenuAction {
  const _MenuAction({
    required this.keyName,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.highlighted = false,
  });

  final String keyName;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool highlighted;
}

/// Non-selectable first menu entry holding icon-only page actions.
class _MenuActionRow extends PopupMenuEntry<BrowserMenuOption> {
  const _MenuActionRow({required this.actions});

  final List<_MenuAction> actions;

  @override
  double get height => 48;

  @override
  bool represents(BrowserMenuOption? value) => false;

  @override
  State<_MenuActionRow> createState() => _MenuActionRowState();
}

class _MenuActionRowState extends State<_MenuActionRow> {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: widget.height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final action in widget.actions)
              IconButton(
                key: ValueKey<String>(action.keyName),
                icon: Icon(action.icon),
                color: action.highlighted ? scheme.primary : null,
                tooltip: action.tooltip,
                onPressed: action.onPressed == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        action.onPressed!();
                      },
              ),
          ],
        ),
      ),
    );
  }
}
