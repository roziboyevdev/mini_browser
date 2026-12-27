import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';

/// Loading indicator of Material 3 Expressive: one shape that keeps turning
/// and springing into the next.
class ExpressiveLoadingIndicator extends StatefulWidget {
  const ExpressiveLoadingIndicator({super.key, this.size = 48});

  final double size;

  @override
  State<ExpressiveLoadingIndicator> createState() =>
      _ExpressiveLoadingIndicatorState();
}

class _ExpressiveLoadingIndicatorState extends State<ExpressiveLoadingIndicator>
    with SingleTickerProviderStateMixin {
  static const List<MaterialShape> _shapes = [
    MaterialShape.softBurst,
    MaterialShape.cookie9,
    MaterialShape.pentagon,
    MaterialShape.pill,
    MaterialShape.sunny,
    MaterialShape.cookie4,
    MaterialShape.oval,
  ];
  static const double _secondsPerShape = 0.65;
  static const MaterialSpring _spring = MaterialSpring(
    stiffness: 200,
    dampingRatio: 0.6,
  );

  final ValueNotifier<double> _seconds = ValueNotifier(0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _seconds.value =
          elapsed.inMicroseconds / Duration.microsecondsPerSecond,
    )..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: 'Yuklanmoqda',
      child: SizedBox.square(
        dimension: widget.size,
        child: ValueListenableBuilder<double>(
          valueListenable: _seconds,
          builder: (context, seconds, _) {
            final step = seconds ~/ _secondsPerShape;
            final morph = _spring.valueAt(seconds % _secondsPerShape);
            return DecoratedBox(
              decoration: ShapeDecoration(
                color: color,
                shape: MaterialShapeBorder(
                  _shapes[step % _shapes.length],
                  target: _shapes[(step + 1) % _shapes.length],
                  morph: morph,
                  rotation: (step + morph) * math.pi / 2 + seconds * 1.35,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Linear progress whose active part is a travelling wave, followed by a gap
/// and the remaining track. Both ends run off the sides of the widget, so in
/// a full-width bar the wave flows in from the edge of the screen.
class WavyProgressIndicator extends StatefulWidget {
  const WavyProgressIndicator({super.key, required this.progress});

  static const double height = 10;

  /// Finished fraction, 0–1.
  final double progress;

  @override
  State<WavyProgressIndicator> createState() => _WavyProgressIndicatorState();
}

class _WavyProgressIndicatorState extends State<WavyProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SpringBuilder(
      value: widget.progress,
      initialValue: 0,
      spring: const MaterialSpring(stiffness: 120, dampingRatio: 1),
      builder: (context, progress, _) => CustomPaint(
        size: const Size(double.infinity, WavyProgressIndicator.height),
        painter: _WavePainter(
          progress: unit(progress),
          phase: _phase,
          color: scheme.primary,
          trackColor: scheme.secondaryContainer,
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.progress,
    required this.phase,
    required this.color,
    required this.trackColor,
  }) : super(repaint: phase);

  final double progress;
  final Animation<double> phase;
  final Color color;
  final Color trackColor;

  static const double _stroke = 4;
  static const double _gap = 4;
  static const double _wavelength = 40;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final middle = size.height / 2;
    // Far enough outside to hide the round line ends.
    const start = -_stroke;
    final end = size.width + _stroke;
    final head = start + (end - start) * progress;

    final trackStart = head + _gap + _stroke;
    if (trackStart < end) {
      canvas.drawLine(
        Offset(trackStart, middle),
        Offset(end, middle),
        paint..color = trackColor,
      );
    }

    // The wave flattens at both ends of the journey.
    final amplitude =
        (size.height - _stroke) /
        2 *
        interval(progress, 0, 0.1) *
        (1 - interval(progress, 0.9, 1));
    double y(double x) =>
        middle +
        amplitude * math.sin(2 * math.pi * (x / _wavelength - phase.value));
    final wave = Path()..moveTo(start, y(start));
    for (var x = start + 2; x < head; x += 2) {
      wave.lineTo(x, y(x));
    }
    wave.lineTo(head, y(head));
    canvas.drawPath(wave, paint..color = color);
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}
