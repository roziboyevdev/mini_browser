import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';

/// Material container transform: the page grows out of the widget it was
/// opened from and shrinks back into it.
class ContainerTransformRoute<T> extends PageRouteBuilder<T> {
  ContainerTransformRoute({
    required this.origin,
    required WidgetBuilder builder,
  }) : super(
         transitionDuration: MaterialSpring.defaultSpatial.duration,
         reverseTransitionDuration: const Duration(milliseconds: 280),
         pageBuilder: (context, _, _) => builder(context),
       );

  /// Bounds of the opening widget in global coordinates.
  final Rect origin;

  /// Bounds of the widget [context] belongs to.
  static Rect boundsOf(BuildContext context) {
    final box = context.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final value = animation.value;
        final isClosing = animation.status == AnimationStatus.reverse;
        final progress = isClosing
            ? Curves.easeInOutCubicEmphasized.transform(value)
            : MaterialSpring.defaultSpatial.transform(value);
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: BrowserTheme.scrim(scheme).withValues(alpha: 0.6 * value),
            ),
            ClipRRect(
              clipper: _ContainerClipper(origin: origin, progress: progress),
              child: Opacity(
                opacity: isClosing
                    ? interval(progress, 0, 0.35)
                    : interval(value, 0, 0.2),
                child: child,
              ),
            ),
          ],
        );
      },
      child: child,
    );
  }
}

class _ContainerClipper extends CustomClipper<RRect> {
  const _ContainerClipper({required this.origin, required this.progress});

  final Rect origin;
  final double progress;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
    Rect.lerp(origin, Offset.zero & size, progress)!,
    Radius.circular(BrowserTheme.dialogRadius * (1 - unit(progress))),
  );

  @override
  bool shouldReclip(_ContainerClipper oldClipper) =>
      oldClipper.progress != progress || oldClipper.origin != origin;
}
