import 'package:flutter/material.dart';
import 'package:mini_browser/domain/models/external_link_request.dart';

/// Asks before a page is allowed to leave the browser for another app, and
/// reports when no installed app can open the requested link.
class ExternalLinkBanner extends StatelessWidget {
  const ExternalLinkBanner({
    super.key,
    required this.request,
    required this.onOpen,
    required this.onDismiss,
  });

  final ExternalLinkRequest request;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final notFound = request.appNotFound;

    return Material(
      key: const ValueKey<String>('external_link_banner'),
      elevation: 3,
      shadowColor: scheme.shadow,
      surfaceTintColor: Colors.transparent,
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  notFound ? Icons.error_outline : Icons.open_in_new,
                  color: notFound ? scheme.error : scheme.primary,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notFound
                            ? 'Bu havolani ochadigan ilova topilmadi'
                            : 'Sahifa boshqa ilovani ochmoqchi',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        request.targetLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  key: const ValueKey<String>('external_link_dismiss_btn'),
                  onPressed: onDismiss,
                  child: Text(notFound ? 'Yopish' : 'Bekor qilish'),
                ),
                if (!notFound)
                  TextButton(
                    key: const ValueKey<String>('external_link_open_btn'),
                    onPressed: onOpen,
                    child: const Text('Ochish'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
