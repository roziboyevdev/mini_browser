import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';

/// Button of an iOS-style navigation bar. Buttons next to each other belong
/// in one [GlassCapsule].
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    style: IconButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      fixedSize: const Size.square(GlassCapsule.height),
      minimumSize: const Size.square(GlassCapsule.height),
      padding: EdgeInsets.zero,
      iconSize: 22,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    tooltip: tooltip,
    icon: Icon(icon),
    onPressed: onPressed,
  );
}

/// Translucent capsule around [children] that swells under the finger.
class GlassCapsule extends StatefulWidget {
  const GlassCapsule({super.key, required this.children});

  /// Touch target and glass size of iOS navigation bar buttons.
  static const double height = 44;

  final List<Widget> children;

  @override
  State<GlassCapsule> createState() => _GlassCapsuleState();
}

class _GlassCapsuleState extends State<GlassCapsule> {
  bool _isPressed = false;

  void _setPressed(bool value) => setState(() => _isPressed = value);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: SpringBuilder(
        value: _isPressed ? 1.1 : 1,
        spring: MaterialSpring.fastSpatial,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            // Lit from above, like a piece of glass.
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                scheme.onSurface.withValues(alpha: 0.16),
                scheme.onSurface.withValues(alpha: 0.08),
              ],
            ),
            shape: StadiumBorder(
              side: BorderSide(color: scheme.onSurface.withValues(alpha: 0.12)),
            ),
          ),
          child: Padding(
            // Keeps the outer icons of a group clear of the round ends.
            padding: EdgeInsets.symmetric(
              horizontal: widget.children.length > 1 ? 4 : 0,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: widget.children,
            ),
          ),
        ),
      ),
    );
  }
}

/// Chevron that leaves the current page.
class GlassBackButton extends StatelessWidget {
  const GlassBackButton({super.key});

  @override
  Widget build(BuildContext context) => GlassCapsule(
    children: [
      GlassButton(
        icon: CupertinoIcons.back,
        tooltip: 'Orqaga',
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    ],
  );
}
