import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/glass_app_bar.dart';

/// Full-screen page under a [GlassAppBar]. Its large bold title scrolls away
/// with [slivers], hands over to the small one in the bar, and stretches when
/// the page is pulled down.
class ExpressivePage extends StatefulWidget {
  const ExpressivePage({
    super.key,
    required this.title,
    required this.slivers,
    this.actions = const [],
  });

  final String title;
  final List<Widget> slivers;

  /// Buttons at the end of the bar.
  final List<Widget> actions;

  @override
  State<ExpressivePage> createState() => _ExpressivePageState();
}

class _ExpressivePageState extends State<ExpressivePage> {
  /// Scroll distance after which the large title is behind the bar.
  static const double _titleHandover = 36;

  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    final largeTitle = Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: ListenableBuilder(
        listenable: _scroll,
        builder: (context, child) => Transform.scale(
          alignment: Alignment.bottomLeft,
          scale: 1 + (-_offset).clamp(0, 120) / 1200,
          child: child,
        ),
        child: Text(
          widget.title,
          style: theme.textTheme.headlineLarge?.copyWith(
            color: scheme.onSurface,
            fontSize: 34,
            height: 41 / 34,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: BrowserTheme.groupedBackground(scheme),
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              // Tells scrolling code which part the floating bar hides, so that
              // focused fields never stop behind it.
              PinnedHeaderSliver(
                child: SizedBox(height: GlassAppBar.extentOf(context)),
              ),
              SliverToBoxAdapter(child: largeTitle),
              ...widget.slivers,
              SliverToBoxAdapter(child: SizedBox(height: 28 + bottomInset)),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: GlassAppBar(
              title: widget.title,
              actions: widget.actions,
              scroll: _scroll,
              titleShownAfter: _titleHandover,
            ),
          ),
        ],
      ),
    );
  }
}
