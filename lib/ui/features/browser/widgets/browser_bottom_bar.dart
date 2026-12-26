import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';

/// Bottom navigation bar driven by [NavigationCommand] and active [BrowserTab] state.
class BrowserBottomBar extends StatelessWidget {
  const BrowserBottomBar({
    super.key,
    required this.tab,
    required this.tabCount,
    required this.onCommand,
    required this.onOpenTabSwitcher,
  });

  final BrowserTab tab;
  final int tabCount;
  final ValueChanged<NavigationCommand> onCommand;
  final VoidCallback onOpenTabSwitcher;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reloadOrStop =
        tab.status.isBusy ? NavigationCommand.stop : NavigationCommand.reload;

    return SafeArea(
      top: false,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _CommandButton(
              command: NavigationCommand.back,
              enabled: tab.canGoBack,
              onPressed: () => onCommand(NavigationCommand.back),
            ),
            _CommandButton(
              command: NavigationCommand.forward,
              enabled: tab.canGoForward,
              onPressed: () => onCommand(NavigationCommand.forward),
            ),
            _CommandButton(
              command: reloadOrStop,
              enabled: tab.url != null,
              onPressed: () => onCommand(reloadOrStop),
            ),
            _CommandButton(
              command: NavigationCommand.home,
              enabled: !tab.isHomePage,
              onPressed: () => onCommand(NavigationCommand.home),
            ),
            InkWell(
              key: const ValueKey<String>('tab_switcher_btn'),
              onTap: onOpenTabSwitcher,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: colorScheme.onSurface,
                      width: 1.8,
                    ),
                  ),
                  child: Text(
                    '$tabCount',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommandButton extends StatelessWidget {
  const _CommandButton({
    required this.command,
    required this.enabled,
    required this.onPressed,
  });

  final NavigationCommand command;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: ValueKey<String>('cmd_${command.name}'),
      tooltip: command.label,
      icon: Icon(command.icon),
      onPressed: enabled ? onPressed : null,
    );
  }
}
