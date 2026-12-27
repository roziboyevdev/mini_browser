import 'package:flutter/material.dart';
import 'package:mini_browser/domain/models/server_redirect_notice.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_prompt_card.dart';

/// Explains that the server, not the browser, replaced the requested page
/// with an app store link.
class ServerRedirectBanner extends StatelessWidget {
  const ServerRedirectBanner({
    super.key,
    required this.notice,
    required this.onDismiss,
  });

  final ServerRedirectNotice notice;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return BrowserPromptCard(
      key: const ValueKey<String>('server_redirect_banner'),
      icon: Icons.alt_route_rounded,
      title: 'Server sizni ilovalar do‘koniga yo‘naltirdi',
      message:
          '${notice.originalUrl.host} sahifa o‘rniga do‘kon havolasini '
          'qaytardi (HTTP redirect).',
      messageMaxLines: 4,
      actions: [
        FilledButton.tonal(
          key: const ValueKey<String>('server_redirect_dismiss_btn'),
          onPressed: onDismiss,
          child: const Text('Yopish'),
        ),
      ],
    );
  }
}
