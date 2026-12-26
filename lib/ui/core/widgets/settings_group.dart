import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';

/// Section caption shown above a [SettingsGroup].
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Rounded container that groups related rows, following the contained list
/// style of current Chrome and Android settings. Rows are separated by a thin
/// gap that lets the page background show through.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rowColor = BrowserTheme.groupedCard(scheme);

    return ClipRRect(
      borderRadius: BorderRadius.circular(BrowserTheme.cardRadius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 2),
            Material(color: rowColor, child: children[i]),
          ],
        ],
      ),
    );
  }
}
