import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_app_menu.dart';

/// Chrome-style top toolbar: home button, pill-shaped omnibox, one shortcut
/// action, the tab counter, and the overflow menu.
///
/// While the omnibox is focused the surrounding buttons step aside so the
/// field can use the full width, as in Chrome.
class BrowserToolbar extends StatefulWidget {
  const BrowserToolbar({
    super.key,
    required this.tab,
    required this.tabCount,
    required this.isBookmarked,
    required this.searchEngine,
    required this.privacyMode,
    required this.focusNode,
    required this.onSubmitted,
    required this.onCommand,
    required this.onBurnSession,
    required this.onOpenTabSwitcher,
    required this.onMenuSelected,
  });

  final BrowserTab tab;
  final int tabCount;
  final bool isBookmarked;
  final SearchEngine searchEngine;
  final PrivacyMode privacyMode;

  /// Focus of the omnibox field, owned by the screen so that other surfaces
  /// (the start-page search box) can hand focus to it.
  final FocusNode focusNode;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<NavigationCommand> onCommand;
  final VoidCallback onBurnSession;
  final VoidCallback onOpenTabSwitcher;
  final ValueChanged<BrowserMenuOption> onMenuSelected;

  @override
  State<BrowserToolbar> createState() => _BrowserToolbarState();
}

class _BrowserToolbarState extends State<BrowserToolbar> {
  late final _UrlEditingController _controller;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _controller = _UrlEditingController();
    _showRestingAddress();
    widget.focusNode.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant BrowserToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChanged);
      widget.focusNode.addListener(_handleFocusChanged);
    }
    final addressChanged = oldWidget.tab.id != widget.tab.id ||
        oldWidget.tab.displayAddress != widget.tab.displayAddress;
    if (!_isEditing && addressChanged) {
      _showRestingAddress();
    }
  }

  /// Chrome hides the scheme and `www.` while the omnibox is at rest and
  /// de-emphasizes everything after the host.
  void _showRestingAddress() {
    final url = widget.tab.url;
    if (url == null || url.host.isEmpty) {
      _controller
        ..emphasizedLength = null
        ..text = widget.tab.displayAddress;
      return;
    }
    var host = url.host;
    if (host.startsWith('www.')) host = host.substring(4);
    if (url.hasPort) host = '$host:${url.port}';
    final buffer = StringBuffer(host);
    if (url.path != '/') buffer.write(url.path);
    if (url.hasQuery) buffer.write('?${url.query}');
    if (url.hasFragment) buffer.write('#${url.fragment}');
    _controller
      ..emphasizedLength = host.length
      ..text = buffer.toString();
  }

  void _handleFocusChanged() {
    final hasFocus = widget.focusNode.hasFocus;
    if (hasFocus == _isEditing) return;
    setState(() {
      _isEditing = hasFocus;
      if (hasFocus) {
        _controller
          ..emphasizedLength = null
          ..text = widget.tab.displayAddress
          ..selection = TextSelection(
            baseOffset: 0,
            extentOffset: widget.tab.displayAddress.length,
          );
      } else {
        _showRestingAddress();
      }
    });
  }

  void _submit() {
    final value = _controller.text.trim();
    widget.focusNode.unfocus();
    if (value.isNotEmpty) {
      widget.onSubmitted(value);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    _controller.deemphasizedColor = scheme.onSurfaceVariant;

    return SizedBox(
      height: BrowserTheme.toolbarHeight,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: _isEditing ? 12 : 4),
        child: Row(
          children: [
            if (!_isEditing)
              _ToolbarButton(
                key: const ValueKey<String>('cmd_home'),
                icon: NavigationCommand.home.icon,
                tooltip: NavigationCommand.home.label,
                onPressed: widget.tab.isHomePage
                    ? null
                    : () => widget.onCommand(NavigationCommand.home),
              ),
            // Keyed so the field keeps its state (and the open keyboard) when
            // the buttons around it are removed on focus.
            Expanded(
              key: const ValueKey<String>('omnibox'),
              child: _buildOmnibox(theme),
            ),
            if (!_isEditing) ...[
              const SizedBox(width: 4),
              if (widget.privacyMode.isEphemeral)
                _ToolbarButton(
                  key: const ValueKey<String>('burn_session_btn'),
                  icon: Icons.local_fire_department_outlined,
                  tooltip: 'Cookie va sessiyani tozalash',
                  onPressed: widget.onBurnSession,
                )
              else
                _ToolbarButton(
                  key: const ValueKey<String>('new_tab_btn'),
                  icon: Icons.add,
                  tooltip: 'Yangi oyna',
                  onPressed: () =>
                      widget.onMenuSelected(BrowserMenuOption.newTab),
                ),
              _TabCountButton(
                count: widget.tabCount,
                onPressed: widget.onOpenTabSwitcher,
              ),
              SizedBox(
                width: 44,
                child: BrowserAppMenu(
                  tab: widget.tab,
                  isBookmarked: widget.isBookmarked,
                  onSelected: widget.onMenuSelected,
                  onCommand: widget.onCommand,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOmnibox(ThemeData theme) {
    final scheme = theme.colorScheme;
    final security = widget.tab.security;
    final showPrivacyBadge =
        widget.privacyMode.isEphemeral && widget.tab.isHomePage;

    return Container(
      height: 44,
      decoration: ShapeDecoration(
        color: BrowserTheme.omniboxColor(scheme),
        shape: const StadiumBorder(),
      ),
      padding: const EdgeInsets.only(left: 14, right: 4),
      child: Row(
        children: [
          Tooltip(
            message: widget.privacyMode.isEphemeral
                ? '${security.label} • ${widget.privacyMode.label}'
                : security.label,
            child: Icon(
              showPrivacyBadge ? widget.privacyMode.icon : security.icon,
              size: 20,
              color: showPrivacyBadge
                  ? scheme.primary
                  : BrowserTheme.securityColor(security, scheme),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: const ValueKey<String>('address_input'),
              controller: _controller,
              focusNode: widget.focusNode,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              autocorrect: false,
              enableSuggestions: false,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurface,
              ),
              cursorColor: scheme.primary,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                // The resting pill is narrow, so it gets the short hint.
                hintText: _isEditing
                    ? '${widget.searchEngine.displayName} orqali qidiring '
                        'yoki URL kiriting'
                    : 'Qidiruv yoki URL',
                hintStyle: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                hintMaxLines: 1,
              ),
              onSubmitted: (_) => _submit(),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) {
              if (!_isEditing || value.text.isEmpty) {
                return const SizedBox(width: 12);
              }
              return IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: 'Tozalash',
                visualDensity: VisualDensity.compact,
                onPressed: _controller.clear,
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Text controller that renders the part after the host in a muted color
/// while the omnibox shows its resting (non-editing) address.
class _UrlEditingController extends TextEditingController {
  /// Number of leading characters (the host) kept at full emphasis, or `null`
  /// to render the whole text uniformly.
  int? emphasizedLength;
  Color? deemphasizedColor;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final split = emphasizedLength;
    if (split == null || split <= 0 || split >= text.length) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: text.substring(0, split)),
        TextSpan(
          text: text.substring(split),
          style: TextStyle(color: deemphasizedColor),
        ),
      ],
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 48),
      onPressed: onPressed,
    );
  }
}

/// Chrome's tab switcher button: the open-tab count inside a rounded square.
class _TabCountButton extends StatelessWidget {
  const _TabCountButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    return IconButton(
      key: const ValueKey<String>('tab_switcher_btn'),
      tooltip: 'Oynalar',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 48),
      onPressed: onPressed,
      icon: Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: color, width: 2),
        ),
        child: Text(
          count > 99 ? '99+' : '$count',
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: TextStyle(
            color: color,
            fontSize: count > 99 ? 7 : (count > 9 ? 10 : 11),
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}
