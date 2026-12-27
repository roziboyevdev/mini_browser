import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/expressive_button_group.dart';
import 'package:mini_browser/ui/core/widgets/hero_shape.dart';

/// Opens [builder] as a dialog that springs up from below and drops away
/// quickly when closed.
Future<T?> showExpressiveDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _ExpressiveDialogRoute<T>(
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: builder,
      barrierColor: BrowserTheme.scrim(Theme.of(context).colorScheme),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

/// Asks to confirm an action that cannot be undone.
Future<bool> confirmDestructiveAction({
  required BuildContext context,
  required IconData icon,
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final confirmed = await showExpressiveDialog<bool>(
    context: context,
    builder: (context) => ExpressiveDialog(
      icon: icon,
      shape: MaterialShape.softBurst,
      isDestructive: true,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      onConfirm: () => Navigator.of(context).pop(true),
    ),
  );
  return confirmed ?? false;
}

/// Confirms wiping cache, cookies, and history, which cannot be undone.
Future<bool> confirmClearBrowsingData(BuildContext context) =>
    confirmDestructiveAction(
      context: context,
      icon: Icons.delete_sweep_rounded,
      title: 'Maʼlumotlar o‘chirilsinmi?',
      message:
          'Kesh, cookie va tashriflar tarixi butunlay o‘chadi. '
          'Saytlardagi hisoblaringizdan chiqib ketasiz.',
      confirmLabel: 'Tozalash',
    );

class _ExpressiveDialogRoute<T> extends RawDialogRoute<T> {
  _ExpressiveDialogRoute({
    required CapturedThemes themes,
    required WidgetBuilder builder,
    required super.barrierColor,
    required super.barrierLabel,
  }) : super(
         transitionDuration: MaterialSpring.defaultSpatial.duration,
         pageBuilder: (context, _, _) => themes.wrap(Builder(builder: builder)),
         transitionBuilder: _buildTransition,
       );

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 180);

  static Widget _buildTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> _,
    Widget child,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final isClosing = animation.status == AnimationStatus.reverse;
        final progress = isClosing
            ? Curves.easeInCubic.transform(animation.value)
            : MaterialSpring.defaultSpatial.transform(animation.value);
        return Opacity(
          opacity: isClosing
              ? animation.value
              : interval(animation.value, 0, 0.25),
          child: Transform.translate(
            offset: Offset(0, (isClosing ? 24 : 96) * (1 - progress)),
            child: Transform.scale(
              scale: isClosing ? 0.92 + 0.08 * progress : 0.7 + 0.3 * progress,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// Dialog with a hero shape, an emphasized headline, and a full-width pair of
/// large buttons.
class ExpressiveDialog extends StatelessWidget {
  const ExpressiveDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    this.confirmKey,
    this.content,
    this.shape = MaterialShape.cookie9,
    this.isDestructive = false,
  });

  final IconData icon;
  final MaterialShape shape;
  final String title;
  final String message;
  final Widget? content;
  final String confirmLabel;
  final VoidCallback onConfirm;
  final Key? confirmKey;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const buttonSize = WidgetStatePropertyAll(Size.fromHeight(56));
    const buttonPadding = WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 8),
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 420),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: HeroShape(
                icon: icon,
                shape: shape,
                size: 84,
                backgroundColor: isDestructive ? scheme.errorContainer : null,
                foregroundColor: isDestructive ? scheme.onErrorContainer : null,
              ),
            ),
            const SizedBox(height: 20),
            Semantics(
              namesRoute: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (content != null) ...[const SizedBox(height: 20), content!],
            const SizedBox(height: 28),
            ExpressiveButtonGroup(
              children: [
                FilledButton.tonal(
                  style: const ButtonStyle(
                    minimumSize: buttonSize,
                    padding: buttonPadding,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const _ButtonLabel('Bekor qilish'),
                ),
                FilledButton(
                  key: confirmKey,
                  style: ButtonStyle(
                    minimumSize: buttonSize,
                    padding: buttonPadding,
                    backgroundColor: isDestructive
                        ? WidgetStatePropertyAll(scheme.error)
                        : null,
                    foregroundColor: isDestructive
                        ? WidgetStatePropertyAll(scheme.onError)
                        : null,
                  ),
                  onPressed: onConfirm,
                  child: _ButtonLabel(confirmLabel),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ButtonLabel extends StatelessWidget {
  const _ButtonLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.fade);
}
