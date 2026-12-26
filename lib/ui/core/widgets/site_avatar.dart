import 'package:flutter/material.dart';

/// Circular site badge used wherever Chrome would show a favicon: shortcut
/// tiles, history and bookmark rows, and tab cards.
///
/// Renders [icon] when given, otherwise the first letter of [label].
class SiteAvatar extends StatelessWidget {
  const SiteAvatar({
    super.key,
    required this.label,
    this.size = 40,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
  });

  /// Page title or host the monogram is derived from.
  final String label;
  final double size;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;

  static String monogramOf(String label) {
    var text = label.trim();
    if (text.toLowerCase().startsWith('www.')) text = text.substring(4);
    return text.isEmpty ? '?' : text.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = foregroundColor ?? scheme.onSurfaceVariant;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor ?? scheme.surfaceContainerHigh,
        shape: BoxShape.circle,
      ),
      child: icon != null
          ? Icon(icon, size: size * 0.5, color: foreground)
          : Text(
              monogramOf(label),
              style: TextStyle(
                color: foreground,
                fontSize: size * 0.42,
                fontWeight: FontWeight.w500,
                height: 1,
              ),
            ),
    );
  }
}
