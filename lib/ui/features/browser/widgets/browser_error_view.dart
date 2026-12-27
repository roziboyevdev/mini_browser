import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';
import 'package:mini_browser/ui/core/widgets/expressive_button_group.dart';
import 'package:mini_browser/ui/core/widgets/hero_shape.dart';

/// Shown when a page load fails: a hero shape, the reason, and what to do.
class BrowserErrorView extends StatelessWidget {
  const BrowserErrorView({
    super.key,
    required this.errorMessage,
    required this.onRetry,
    required this.onGoHome,
  });

  final String errorMessage;
  final VoidCallback onRetry;
  final VoidCallback onGoHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size.fromHeight(56)),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
    );

    return ColoredBox(
      color: scheme.surface,
      child: Align(
        alignment: const Alignment(0, -0.3),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: HeroShape(
                    icon: Icons.cloud_off_rounded,
                    shape: MaterialShape.sunny,
                    size: 136,
                    backgroundColor: scheme.errorContainer,
                    foregroundColor: scheme.onErrorContainer,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Sahifa yuklanmadi',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  errorMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 36),
                ExpressiveButtonGroup(
                  children: [
                    FilledButton.tonal(
                      style: buttonStyle,
                      onPressed: onGoHome,
                      child: const Text('Bosh sahifa'),
                    ),
                    FilledButton(
                      style: buttonStyle,
                      onPressed: onRetry,
                      child: const Text('Qayta urinish'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
