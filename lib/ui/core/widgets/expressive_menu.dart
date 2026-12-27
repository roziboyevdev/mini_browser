import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';

/// One choice of an [ExpressiveMenuGroup].
class ExpressiveMenuItem<T> {
  const ExpressiveMenuItem({
    required this.value,
    required this.icon,
    required this.label,
  });

  final T value;
  final IconData icon;
  final String label;
}

/// Menu whose groups are separate containers. It grows out of the widget
/// [anchor] belongs to, aligned to that widget's end edge, and completes with
/// the chosen value.
Future<T?> showExpressiveMenu<T>({
  required BuildContext anchor,
  required List<List<ExpressiveMenuItem<T>>> groups,
  Widget? header,
}) {
  final navigator = Navigator.of(anchor);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final button = anchor.findRenderObject()! as RenderBox;
  final origin = button.localToGlobal(Offset.zero, ancestor: overlay);
  return navigator.push(
    _ExpressiveMenuRoute<T>(
      top: origin.dy,
      right: overlay.size.width - origin.dx - button.size.width,
      header: header,
      groups: groups,
      barrierLabel: MaterialLocalizations.of(anchor).menuDismissLabel,
      themes: InheritedTheme.capture(from: anchor, to: navigator.context),
    ),
  );
}

class _ExpressiveMenuRoute<T> extends PopupRoute<T> {
  _ExpressiveMenuRoute({
    required this.top,
    required this.right,
    required this.header,
    required this.groups,
    required this.barrierLabel,
    required this.themes,
  });

  final double top;
  final double right;
  final Widget? header;
  final List<List<ExpressiveMenuItem<T>>> groups;
  final CapturedThemes themes;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => Colors.black26;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => MaterialSpring.fastSpatial.duration;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 140);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final media = MediaQuery.of(context);
    return themes.wrap(
      Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          math.max(top, media.padding.top + 4),
          math.max(right, 8),
          media.padding.bottom + 12,
        ),
        child: Align(
          alignment: Alignment.topRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 324),
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                final value = animation.value;
                final isClosing = animation.status == AnimationStatus.reverse;
                final scale = isClosing
                    ? 0.85 + 0.15 * value
                    : 0.4 + 0.6 * MaterialSpring.fastSpatial.transform(value);
                return Opacity(
                  opacity: isClosing ? value : interval(value, 0, 0.3),
                  child: Transform.scale(
                    alignment: Alignment.topRight,
                    scale: scale,
                    child: child,
                  ),
                );
              },
              child: SingleChildScrollView(
                clipBehavior: Clip.none,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 4,
                  children: [
                    if (header != null) _container(context, 0, header!),
                    for (final (index, group) in groups.indexed)
                      _container(
                        context,
                        index + (header == null ? 0 : 1),
                        _MenuGroup<T>(items: group),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _container(BuildContext context, int index, Widget child) {
    final count = groups.length + (header == null ? 0 : 1);
    const outer = Radius.circular(BrowserTheme.cardRadius);
    const inner = Radius.circular(BrowserTheme.joinRadius + 2);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.vertical(
        top: index == 0 ? outer : inner,
        bottom: index == count - 1 ? outer : inner,
      ),
      child: Padding(padding: const EdgeInsets.all(4), child: child),
    );
  }
}

class _MenuGroup<T> extends StatelessWidget {
  const _MenuGroup({required this.items});

  final List<ExpressiveMenuItem<T>> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  BrowserTheme.cardRadius - 4,
                ),
                onTap: () => Navigator.of(context).pop(item.value),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 50),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(item.icon, size: 24),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            item.label,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
