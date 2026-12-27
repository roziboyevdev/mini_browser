import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Background that blurs whatever is behind it, strongest at the top and
/// fading into sharp content at the bottom.
///
/// This is `HazeProgressive.verticalGradient(startIntensity = 1f,
/// endIntensity = 0f)` with a `HazeMaterials` style from the Haze library for
/// Jetpack Compose: the same shader, easing, radius, noise and tint.
///
/// The shader measures the fade from the top of the screen, so the widget has
/// to be there too.
class ProgressiveBlur extends StatefulWidget {
  const ProgressiveBlur({super.key, required this.color, this.strength = 1});

  /// Tint, normally the color of the page.
  final Color color;

  /// Scales blur and tint, 0–1. Costs nothing at 0.
  final double strength;

  /// Loads the shader ahead of time, so that the first page already has it.
  static Future<void> preload() => _ProgressiveBlurState._load();

  @override
  State<ProgressiveBlur> createState() => _ProgressiveBlurState();
}

class _ProgressiveBlurState extends State<ProgressiveBlur> {
  /// Values of `HazeMaterials.ultraThin` and `HazeBlurDefaults`.
  static const double _blurRadius = 24;
  static const double _noise = 0.15;
  static const double _lightTint = 0.35;
  static const double _darkTint = 0.55;

  /// Haze samples its easing at this many gradient stops.
  static const int _stops = 20;

  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  static Future<void> _load() => _loading ??= () async {
    // Without Impeller only the tint remains, like Haze on old Androids.
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    _program = await ui.FragmentProgram.fromAsset(
      'shaders/progressive_blur.frag',
    );
  }();

  final List<ui.FragmentShader> _shaders = [];
  ui.ImageFilter? _filter;
  (double height, double pixelRatio, double strength)? _filterKey;

  @override
  void initState() {
    super.initState();
    if (_program == null) {
      unawaited(
        _load().then((_) {
          if (mounted) setState(() {});
        }),
      );
    }
  }

  @override
  void dispose() {
    _disposeShaders();
    super.dispose();
  }

  void _disposeShaders() {
    for (final shader in _shaders) {
      shader.dispose();
    }
    _shaders.clear();
  }

  ui.ImageFilter? _filterFor(double height, double pixelRatio) {
    final program = _program;
    if (program == null) return null;
    final key = (height, pixelRatio, widget.strength);
    if (key != _filterKey) {
      _filterKey = key;
      _disposeShaders();
      ui.ImageFilter pass(double dx, double dy, double noise) {
        // Floats 0 and 1 are the texture size, which the engine fills in.
        final shader = program.fragmentShader()
          ..setFloat(2, dx)
          ..setFloat(3, dy)
          ..setFloat(4, _blurRadius * pixelRatio * widget.strength)
          ..setFloat(5, 0)
          ..setFloat(6, height * pixelRatio)
          ..setFloat(7, noise);
        _shaders.add(shader);
        return ui.ImageFilter.shader(shader);
      }

      _filter = ui.ImageFilter.compose(
        inner: pass(1, 0, 0),
        outer: pass(0, 1, _noise * widget.strength),
      );
    }
    return _filter;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.strength <= 0) return const SizedBox.expand();
    final color = widget.color;
    final tint =
        widget.strength *
        (color.computeLuminance() >= 0.5 ? _lightTint : _darkTint);
    final scrim = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            for (var i = 0; i < _stops; i++)
              color.withValues(
                alpha: tint * (1 - Curves.easeIn.transform(i / (_stops - 1))),
              ),
          ],
        ),
      ),
      child: const SizedBox.expand(),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final filter = _filterFor(
          constraints.maxHeight,
          MediaQuery.devicePixelRatioOf(context),
        );
        if (filter == null) return scrim;
        return ClipRect(
          child: BackdropFilter(filter: filter, child: scrim),
        );
      },
    );
  }
}
