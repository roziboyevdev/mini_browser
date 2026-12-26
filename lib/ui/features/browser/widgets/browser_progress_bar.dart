import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';

/// Chrome-style page load indicator: a thin accent line that grows along the
/// bottom edge of the toolbar and fades out when loading finishes.
class BrowserProgressBar extends StatelessWidget {
  const BrowserProgressBar({
    super.key,
    required this.status,
    required this.progress,
  });

  static const double height = 3;

  final BrowserLoadStatus status;
  final int progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visible = status.isBusy && progress > 0 && progress < 100;
    final fraction = visible ? (progress / 100).clamp(0.05, 1.0) : 0.0;

    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 180),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: ColoredBox(
            color: scheme.primary.withValues(alpha: 0.2),
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: AlignmentDirectional.centerStart,
              widthFactor: fraction,
              heightFactor: 1,
              child: ColoredBox(color: scheme.primary),
            ),
          ),
        ),
      ),
    );
  }
}
