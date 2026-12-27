import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';

/// Site badge used wherever a favicon would go: shortcut tiles, history and
/// bookmark rows, and tab cards. Every site keeps its own expressive shape
/// and tone, derived from [label].
///
/// Renders [icon] when given, otherwise the first letter of [label].
class SiteAvatar extends StatelessWidget {
  const SiteAvatar({
    super.key,
    required this.label,
    this.size = 40,
    this.icon,
    this.shape,
    this.backgroundColor,
    this.foregroundColor,
  });

  /// Page title or host the monogram is derived from.
  final String label;
  final double size;
  final IconData? icon;
  final MaterialShape? shape;
  final Color? backgroundColor;
  final Color? foregroundColor;

  static String _withoutWww(String label) {
    final text = label.trim().toLowerCase();
    return text.startsWith('www.') ? text.substring(4) : text;
  }

  static String monogramOf(String label) {
    final text = _withoutWww(label);
    return text.isEmpty ? '?' : text.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final seed = _withoutWww(label);
    final tones = [
      (scheme.primaryContainer, scheme.onPrimaryContainer),
      (scheme.secondaryContainer, scheme.onSecondaryContainer),
      (scheme.surfaceContainerHighest, scheme.primary),
    ];
    final (background, foreground) = tones[seed.length % tones.length];

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: backgroundColor ?? background,
        shape: MaterialShapeBorder(shape ?? MaterialShape.badgeFor(seed)),
      ),
      child: icon != null
          ? Icon(icon, size: size * 0.5, color: foregroundColor ?? foreground)
          : Text(
              monogramOf(label),
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: foregroundColor ?? foreground,
                fontSize: size * 0.42,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
    );
  }
}
