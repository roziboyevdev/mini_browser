import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/glass_button.dart';
import 'package:mini_browser/ui/core/widgets/progressive_blur.dart';

/// iOS-style navigation bar that floats over the top of a page: glass buttons
/// and a centered title above a [ProgressiveBlur] instead of a solid bar.
class GlassAppBar extends StatelessWidget {
  const GlassAppBar({
    super.key,
    required this.title,
    this.actions = const [],
    required this.scroll,
    this.titleShownAfter,
  });

  final String title;

  /// Buttons at the end of the bar, sharing one [GlassCapsule].
  final List<Widget> actions;

  /// Scroll position of the page, which brings up the blur.
  final ScrollController scroll;

  /// Scroll distance that hides the page's own large title, after which the
  /// title of the bar takes over. Without a large title it is always there.
  final double? titleShownAfter;

  /// Space around the buttons.
  static const EdgeInsets padding = EdgeInsets.fromLTRB(16, 6, 16, 10);

  /// How far the blur reaches below the bar to fade out.
  static const double _fade = 28;

  /// Scroll distance over which the blur grows to full strength.
  static const double _blurInDistance = 24;

  double get _offset => scroll.hasClients ? scroll.offset : 0;

  /// Height the bar covers, status bar included. Pages start below it.
  static double extentOf(BuildContext context) =>
      MediaQuery.viewPaddingOf(context).top +
      padding.vertical +
      GlassCapsule.height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final insets = MediaQuery.viewPaddingOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: BrowserTheme.systemOverlayStyle(scheme),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: ListenableBuilder(
                listenable: scroll,
                builder: (context, _) => ProgressiveBlur(
                  color: BrowserTheme.groupedBackground(scheme),
                  strength: unit(_offset / _blurInDistance),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: _fade),
            child: Padding(
              padding:
                  padding +
                  EdgeInsets.only(
                    left: insets.left,
                    top: insets.top,
                    right: insets.right,
                  ),
              child: SizedBox(
                height: GlassCapsule.height,
                child: NavigationToolbar(
                  middleSpacing: 12,
                  leading: const Align(
                    widthFactor: 1,
                    child: GlassBackButton(),
                  ),
                  middle: ListenableBuilder(
                    listenable: scroll,
                    builder: (context, child) => SpringBuilder(
                      value:
                          _offset >=
                              (titleShownAfter ?? double.negativeInfinity)
                          ? 1
                          : 0,
                      spring: MaterialSpring.defaultEffects,
                      builder: (context, shown, child) => Opacity(
                        opacity: unit(shown),
                        child: Transform.translate(
                          offset: Offset(0, 8 * (1 - shown)),
                          child: child,
                        ),
                      ),
                      child: child,
                    ),
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  trailing: actions.isEmpty
                      ? null
                      : GlassCapsule(children: actions),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
