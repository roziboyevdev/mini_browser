import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// A spring of the Material 3 Expressive motion scheme, usable both as a
/// [Curve] (dialogs, menus, routes) and as a [SpringDescription] for physics
/// driven, interruptible animations (see [SpringBuilder]).
///
/// "Spatial" springs move and resize things and may overshoot; "effects"
/// springs fade and recolor and never do.
class MaterialSpring extends Curve {
  const MaterialSpring({required this.stiffness, required this.dampingRatio});

  static const MaterialSpring fastSpatial = MaterialSpring(
    stiffness: 800,
    dampingRatio: 0.6,
  );
  static const MaterialSpring defaultSpatial = MaterialSpring(
    stiffness: 380,
    dampingRatio: 0.8,
  );
  static const MaterialSpring slowSpatial = MaterialSpring(
    stiffness: 200,
    dampingRatio: 0.8,
  );
  static const MaterialSpring fastEffects = MaterialSpring(
    stiffness: 3800,
    dampingRatio: 1,
  );
  static const MaterialSpring defaultEffects = MaterialSpring(
    stiffness: 1600,
    dampingRatio: 1,
  );
  static const MaterialSpring slowEffects = MaterialSpring(
    stiffness: 800,
    dampingRatio: 1,
  );

  final double stiffness;
  final double dampingRatio;

  SpringDescription get description => SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: stiffness,
    ratio: dampingRatio,
  );

  double get _frequency => math.sqrt(stiffness);

  /// Seconds until the spring stays within 0.1% of its target. The critically
  /// damped constant solves `(1 + x)·e^-x = 0.001`.
  double get _settleSeconds =>
      (dampingRatio < 1 ? math.log(1000) / dampingRatio : 9.234) / _frequency;

  /// How long an animation using this spring as its curve has to run.
  Duration get duration =>
      Duration(microseconds: (_settleSeconds * 1e6).round());

  /// Position of a spring released at 0 towards 1 after [seconds].
  double valueAt(double seconds) {
    final w = _frequency;
    if (dampingRatio >= 1) {
      return 1 - math.exp(-w * seconds) * (1 + w * seconds);
    }
    final decay = dampingRatio * w;
    final damped = w * math.sqrt(1 - dampingRatio * dampingRatio);
    return 1 -
        math.exp(-decay * seconds) *
            (math.cos(damped * seconds) +
                decay / damped * math.sin(damped * seconds));
  }

  @override
  double transformInternal(double t) => valueAt(t * _settleSeconds);
}

/// Whether the system asks apps to skip animations.
bool get reduceMotion => WidgetsBinding
    .instance
    .platformDispatcher
    .accessibilityFeatures
    .disableAnimations;

extension SpringAnimation on AnimationController {
  /// Springs towards [target], keeping the current velocity, so a gesture can
  /// reverse the motion midway without a jump. Needs an unbounded controller.
  TickerFuture springTo(
    double target, {
    MaterialSpring spring = MaterialSpring.defaultSpatial,
  }) {
    if (reduceMotion) {
      value = target;
      return TickerFuture.complete();
    }
    return animateWith(
      SpringSimulation(
        spring.description,
        value,
        target,
        velocity,
        snapToEnd: true,
      ),
    );
  }
}

/// Implicitly animates towards [value] with spring physics.
///
/// [builder] may receive values slightly beyond the target while a spatial
/// spring overshoots.
class SpringBuilder extends StatefulWidget {
  const SpringBuilder({
    super.key,
    required this.value,
    required this.builder,
    this.initialValue,
    this.spring = MaterialSpring.defaultSpatial,
    this.onSettled,
    this.child,
  });

  final double value;

  /// Where the first animation starts; without it the first frame shows
  /// [value] at rest.
  final double? initialValue;
  final MaterialSpring spring;
  final ValueWidgetBuilder<double> builder;

  /// Called with the target each time the spring comes to rest on it.
  final ValueChanged<double>? onSettled;
  final Widget? child;

  @override
  State<SpringBuilder> createState() => _SpringBuilderState();
}

class _SpringBuilderState extends State<SpringBuilder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.initialValue ?? widget.value,
  );

  @override
  void initState() {
    super.initState();
    if (_controller.value != widget.value) _animate();
  }

  @override
  void didUpdateWidget(SpringBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _animate();
  }

  void _animate() {
    final target = widget.value;
    _controller.springTo(target, spring: widget.spring).then<void>((_) {
      if (mounted && widget.value == target) widget.onSettled?.call(target);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) =>
          widget.builder(context, _controller.value, child),
      child: widget.child,
    );
  }
}

/// Springs [child] in when it becomes non-null and back out when it becomes
/// null, keeping the last child on screen until it is gone.
class SpringVisibility extends StatefulWidget {
  const SpringVisibility({
    super.key,
    required this.child,
    required this.transition,
    this.spring = MaterialSpring.defaultSpatial,
    this.animateFirst = true,
  });

  final Widget? child;
  final MaterialSpring spring;

  /// Whether a child present from the start springs in as well.
  final bool animateFirst;

  /// Applies the progress (0 hidden, 1 shown, may overshoot) to the child.
  final Widget Function(double progress, Widget child) transition;

  @override
  State<SpringVisibility> createState() => _SpringVisibilityState();
}

class _SpringVisibilityState extends State<SpringVisibility> {
  Widget? _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.child;
  }

  @override
  void didUpdateWidget(SpringVisibility oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.child != null) _shown = widget.child;
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.shrink();
    final isLeaving = widget.child == null;
    return SpringBuilder(
      value: isLeaving ? 0 : 1,
      initialValue: widget.animateFirst ? 0 : null,
      spring: widget.spring,
      onSettled: (value) {
        if (value == 0) setState(() => _shown = null);
      },
      builder: (context, value, child) => widget.transition(value, child!),
      child: IgnorePointer(ignoring: isLeaving, child: shown),
    );
  }
}

/// Clamps a spring value for properties that must not overshoot.
double unit(double value) => value.clamp(0.0, 1.0);

/// Progress of [value] between [begin] and [end], clamped to 0–1.
double interval(double value, double begin, double end) =>
    unit((value - begin) / (end - begin));
