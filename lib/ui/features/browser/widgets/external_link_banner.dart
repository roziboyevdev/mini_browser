import 'package:flutter/material.dart';
import 'package:mini_browser/domain/models/external_link_request.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_prompt_card.dart';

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
    final notFound = request.appNotFound;

    return BrowserPromptCard(
      key: const ValueKey<String>('external_link_banner'),
      icon: notFound ? Icons.error_outline_rounded : Icons.open_in_new_rounded,
      isError: notFound,
      title: notFound
          ? 'Bu havolani ochadigan ilova topilmadi'
          : 'Sahifa boshqa ilovani ochmoqchi',
      message: request.targetLabel,
      actions: [
        FilledButton.tonal(
          key: const ValueKey<String>('external_link_dismiss_btn'),
          onPressed: onDismiss,
          child: Text(notFound ? 'Yopish' : 'Bekor qilish'),
        ),
        if (!notFound)
          FilledButton(
            key: const ValueKey<String>('external_link_open_btn'),
            onPressed: onOpen,
            child: const Text('Ochish'),
          ),
      ],
    );
  }
}
