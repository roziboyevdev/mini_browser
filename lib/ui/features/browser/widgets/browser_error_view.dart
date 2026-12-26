import 'package:flutter/material.dart';

/// Chrome-style error page shown when a page load fails: muted icon, plain
/// headline, the reason in secondary text, and a single primary action.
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

    return ColoredBox(
      color: scheme.surface,
      child: Align(
        alignment: const Alignment(0, -0.35),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Icon(
                    Icons.cloud_off_outlined,
                    size: 64,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'Sahifa yuklanmadi',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  errorMessage,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: onRetry,
                      child: const Text('Qayta urinish'),
                    ),
                    TextButton(
                      onPressed: onGoHome,
                      child: const Text('Bosh sahifa'),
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
