import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/widgets/expressive_progress.dart';

/// Page load indicator: a wave that grows along the bottom of the toolbar and
/// folds away when loading finishes.
class BrowserProgressBar extends StatelessWidget {
  const BrowserProgressBar({
    super.key,
    required this.status,
    required this.progress,
  });

  final BrowserLoadStatus status;
  final int progress;

  @override
  Widget build(BuildContext context) {
    final visible = status.isBusy && progress < 100;
    return IgnorePointer(
      child: SizedBox(
        height: WavyProgressIndicator.height,
        child: SpringVisibility(
          spring: MaterialSpring.slowEffects,
          transition: (shown, child) => Opacity(
            opacity: unit(shown),
            child: Transform.scale(scaleY: unit(shown), child: child),
          ),
          child: visible
              ? WavyProgressIndicator(progress: (progress / 100).clamp(0.06, 1))
              : null,
        ),
      ),
    );
  }
}
