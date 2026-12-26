import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';

/// Smooth animated progress indicator bound to [BrowserLoadStatus].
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
    final visible = status.isBusy && progress > 0 && progress < 100;
    return AnimatedOpacity(
      opacity: visible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 180),
      child: SizedBox(
        height: 2.5,
        child: LinearProgressIndicator(
          value: visible ? (progress / 100).clamp(0.05, 1.0) : 0.0,
          minHeight: 2.5,
        ),
      ),
    );
  }
}
