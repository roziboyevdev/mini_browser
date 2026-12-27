import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';

/// Large icon in an expressive shape for dialogs, banners, and empty pages.
/// It springs in while turning and morphing from a circle into [shape].
class HeroShape extends StatelessWidget {
  const HeroShape({
    super.key,
    required this.icon,
    this.shape = MaterialShape.cookie9,
    this.size = 72,
    this.backgroundColor,
    this.foregroundColor,
  });

  final IconData icon;
  final MaterialShape shape;
  final double size;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SpringBuilder(
      value: 1,
      initialValue: 0,
      spring: MaterialSpring.slowSpatial,
      builder: (context, value, child) => Transform.scale(
        scale: 0.5 + 0.5 * value,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: backgroundColor ?? scheme.primaryContainer,
            shape: MaterialShapeBorder(
              MaterialShape.circle,
              target: shape,
              morph: value,
              rotation: (value - 1) * 1.6,
            ),
          ),
          child: child,
        ),
      ),
      child: SizedBox.square(
        dimension: size,
        child: Icon(
          icon,
          size: size * 0.46,
          color: foregroundColor ?? scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

/// Centered placeholder for a page that has nothing to show yet.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.shape = MaterialShape.cookie9,
  });

  final IconData icon;
  final String title;
  final String message;
  final MaterialShape shape;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          HeroShape(icon: icon, shape: shape, size: 120),
          const SizedBox(height: 28),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
