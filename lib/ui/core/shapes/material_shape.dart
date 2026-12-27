import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// Shapes of the Material 3 Expressive shape library, each described by its
/// outline in polar form so that any one can morph into any other.
enum MaterialShape {
  circle,
  cookie4,
  cookie6,
  cookie7,
  cookie9,
  cookie12,
  clover,
  sunny,
  softBurst,
  pentagon,
  gem,
  pill,
  oval;

  /// Compact shapes that leave enough room for a letter or an icon.
  static const List<MaterialShape> badges = [
    cookie9,
    cookie4,
    sunny,
    cookie6,
    cookie12,
    clover,
    cookie7,
    pentagon,
  ];

  /// The badge that always belongs to [seed], for example a host name.
  static MaterialShape badgeFor(String seed) =>
      badges[seed.codeUnits.fold(0, (sum, unit) => sum + unit) % badges.length];

  /// Distance from the center to the outline at [angle], 1 at most.
  double radiusAt(double angle) => switch (this) {
    circle => 1,
    cookie4 => _wave(angle, 4, 0.09),
    cookie6 => _wave(angle, 6, 0.065),
    cookie7 => _wave(angle, 7, 0.055),
    cookie9 => _wave(angle, 9, 0.045),
    cookie12 => _wave(angle, 12, 0.035),
    clover => _wave(angle, 4, 0.15),
    sunny => _wave(angle, 8, 0.065),
    softBurst => _wave(angle, 10, 0.09),
    pentagon => _polygon(angle, 5),
    gem => _polygon(angle, 6),
    pill => _capsule(angle + math.pi / 4),
    oval => _ellipse(angle + math.pi / 4),
  };

  static double _wave(double angle, int lobes, double depth) =>
      1 - depth + depth * math.cos(lobes * angle);

  /// Rounded regular polygon as a smooth maximum over its sides.
  static double _polygon(double angle, int sides) {
    const sharpness = 14;
    double at(double angle) {
      var sum = 0.0;
      for (var i = 0; i < sides; i++) {
        final side = math.cos(angle - 2 * math.pi * i / sides);
        if (side > 0) sum += math.pow(side, sharpness);
      }
      return math.pow(sum, -1 / sharpness).toDouble();
    }

    return at(angle) / at(math.pi / sides);
  }

  static double _capsule(double angle) {
    const half = 0.36;
    const radius = 1 - half;
    final x = math.cos(angle).abs();
    final y = math.sin(angle).abs();
    if (y > 0 && radius * x / y <= half) return radius / y;
    return half * x + math.sqrt(radius * radius - half * half * y * y);
  }

  static double _ellipse(double angle) {
    const minor = 0.74;
    final x = math.cos(angle);
    final y = math.sin(angle) / minor;
    return 1 / math.sqrt(x * x + y * y);
  }
}

/// Border outlining a [MaterialShape], optionally part-way through a morph
/// into [target] and turned by [rotation] radians.
class MaterialShapeBorder extends OutlinedBorder {
  const MaterialShapeBorder(
    this.shape, {
    this.target,
    this.morph = 0,
    this.rotation = 0,
    super.side,
  });

  final MaterialShape shape;
  final MaterialShape? target;
  final double morph;
  final double rotation;

  static const int _steps = 96;

  Path _path(Rect rect) {
    final center = rect.center;
    final size = rect.shortestSide / 2;
    Offset point(int step) {
      final angle = 2 * math.pi * (step % _steps) / _steps;
      final radius = target == null
          ? shape.radiusAt(angle)
          : lerpDouble(shape.radiusAt(angle), target!.radiusAt(angle), morph)!;
      return center + Offset.fromDirection(angle + rotation, radius * size);
    }

    final points = [for (var i = 0; i < _steps; i++) point(i)];
    final start = Offset.lerp(points.last, points.first, 0.5)!;
    final path = Path()..moveTo(start.dx, start.dy);
    for (var i = 0; i < _steps; i++) {
      final next = Offset.lerp(points[i], points[(i + 1) % _steps], 0.5)!;
      path.quadraticBezierTo(points[i].dx, points[i].dy, next.dx, next.dy);
    }
    return path..close();
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.strokeInset));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  MaterialShapeBorder copyWith({BorderSide? side}) => MaterialShapeBorder(
    shape,
    target: target,
    morph: morph,
    rotation: rotation,
    side: side ?? this.side,
  );

  @override
  MaterialShapeBorder scale(double t) => copyWith(side: side.scale(t));

  @override
  bool operator ==(Object other) =>
      other is MaterialShapeBorder &&
      other.shape == shape &&
      other.target == target &&
      other.morph == morph &&
      other.rotation == rotation &&
      other.side == side;

  @override
  int get hashCode => Object.hash(shape, target, morph, rotation, side);
}
