import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';

/// Row of buttons sharing the full width. The pressed one springs wider and
/// squeezes its neighbors, as in a Material 3 Expressive button group.
class ExpressiveButtonGroup extends StatefulWidget {
  const ExpressiveButtonGroup({
    super.key,
    required this.children,
    this.spacing = 8,
  });

  final List<Widget> children;
  final double spacing;

  @override
  State<ExpressiveButtonGroup> createState() => _ExpressiveButtonGroupState();
}

class _ExpressiveButtonGroupState extends State<ExpressiveButtonGroup> {
  int? _pressed;

  void _setPressed(int? index) {
    if (_pressed != index) setState(() => _pressed = index);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: widget.spacing,
      children: [
        for (final (index, child) in widget.children.indexed)
          SpringBuilder(
            value: _pressed == index ? 1.22 : 1,
            spring: MaterialSpring.fastSpatial,
            builder: (context, flex, child) =>
                Expanded(flex: (flex * 1000).round(), child: child!),
            child: Listener(
              onPointerDown: (_) => _setPressed(index),
              onPointerUp: (_) => _setPressed(null),
              onPointerCancel: (_) => _setPressed(null),
              child: child,
            ),
          ),
      ],
    );
  }
}
