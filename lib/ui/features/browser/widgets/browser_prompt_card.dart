import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/expressive_button_group.dart';
import 'package:mini_browser/ui/core/widgets/hero_shape.dart';

/// Floating card at the bottom of the page: icon, title, short explanation,
/// and a row of buttons.
class BrowserPromptCard extends StatelessWidget {
  const BrowserPromptCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
    this.isError = false,
    this.messageMaxLines = 2,
  });

  final IconData icon;
  final String title;
  final String message;
  final List<Widget> actions;
  final bool isError;
  final int messageMaxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      elevation: 6,
      shadowColor: scheme.shadow,
      surfaceTintColor: Colors.transparent,
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(BrowserTheme.dialogRadius - 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HeroShape(
                  // A new icon, such as the error one, springs in again.
                  key: ValueKey<IconData>(icon),
                  icon: icon,
                  size: 52,
                  shape: isError ? MaterialShape.sunny : MaterialShape.cookie9,
                  backgroundColor: isError ? scheme.errorContainer : null,
                  foregroundColor: isError ? scheme.onErrorContainer : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        maxLines: messageMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ExpressiveButtonGroup(children: actions),
          ],
        ),
      ),
    );
  }
}
