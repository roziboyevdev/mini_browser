import 'package:flutter/material.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';

/// Section caption shown above a [SettingsGroup].
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 24, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Segmented list of related rows: large outer corners, small corners where
/// rows meet, and a thin gap showing the page between them.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children, this.selectedIndex});

  final List<Widget> children;

  /// Row highlighted as the current choice, if the group is one.
  final int? selectedIndex;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++)
          SegmentedRow(
            index: i,
            count: children.length,
            selected: i == selectedIndex,
            child: children[i],
          ),
      ],
    );
  }
}

/// One row of a segmented list. Its corners spring open while it is pressed
/// or selected. Usable on its own to build long groups lazily.
class SegmentedRow extends StatefulWidget {
  const SegmentedRow({
    super.key,
    required this.index,
    required this.count,
    required this.child,
    this.selected = false,
  });

  final int index;
  final int count;
  final bool selected;
  final Widget child;

  @override
  State<SegmentedRow> createState() => _SegmentedRowState();
}

class _SegmentedRowState extends State<SegmentedRow> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed != pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isFirst = widget.index == 0;
    final isLast = widget.index == widget.count - 1;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 3),
      child: Listener(
        onPointerDown: (_) => _setPressed(true),
        onPointerUp: (_) => _setPressed(false),
        onPointerCancel: (_) => _setPressed(false),
        child: SpringBuilder(
          value: widget.selected || _pressed ? 1 : 0,
          spring: MaterialSpring.fastSpatial,
          builder: (context, open, child) {
            const outer = Radius.circular(BrowserTheme.cardRadius);
            final joined = Radius.circular(
              (BrowserTheme.joinRadius +
                      (BrowserTheme.cardRadius - BrowserTheme.joinRadius) *
                          open)
                  .clamp(0, 40),
            );
            return Material(
              color: Color.lerp(
                BrowserTheme.groupedCard(scheme),
                scheme.secondaryContainer,
                widget.selected ? unit(open) : 0,
              ),
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.vertical(
                top: isFirst ? outer : joined,
                bottom: isLast ? outer : joined,
              ),
              child: child,
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// Round tonal badge for the leading icon of a settings row.
class SettingsIcon extends StatelessWidget {
  const SettingsIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 20,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      child: Icon(icon, size: 22),
    );
  }
}
