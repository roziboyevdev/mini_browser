import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';

/// Smart omnibox displaying security status, active host/URL, and bookmark toggle.
class BrowserAddressBar extends StatefulWidget {
  const BrowserAddressBar({
    super.key,
    required this.tab,
    required this.isBookmarked,
    required this.searchEngine,
    required this.privacyMode,
    required this.onSubmitted,
    required this.onToggleBookmark,
    required this.onBurnSession,
    required this.onMenuSelected,
  });

  final BrowserTab tab;
  final bool isBookmarked;
  final SearchEngine searchEngine;
  final PrivacyMode privacyMode;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onToggleBookmark;
  final VoidCallback onBurnSession;
  final ValueChanged<BrowserMenuOption> onMenuSelected;

  @override
  State<BrowserAddressBar> createState() => _BrowserAddressBarState();
}

class _BrowserAddressBarState extends State<BrowserAddressBar> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.tab.displayAddress);
    _focusNode = FocusNode()..addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant BrowserAddressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && oldWidget.tab.displayAddress != widget.tab.displayAddress) {
      _controller.text = widget.tab.displayAddress;
    }
    if (!_isEditing && oldWidget.tab.id != widget.tab.id) {
      _controller.text = widget.tab.displayAddress;
    }
  }

  void _handleFocusChanged() {
    setState(() {
      _isEditing = _focusNode.hasFocus;
      if (_isEditing) {
        _controller.text = widget.tab.displayAddress;
        _controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _controller.text.length,
        );
      }
    });
  }

  void _submit() {
    final value = _controller.text.trim();
    _focusNode.unfocus();
    if (value.isNotEmpty) {
      widget.onSubmitted(value);
    }
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final security = widget.tab.security;
    final securityColor = BrowserTheme.securityColor(security, colorScheme);

    return Row(
      children: [
        Expanded(
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _isEditing
                    ? colorScheme.primary
                    : colorScheme.outlineVariant.withValues(alpha: 0.5),
                width: _isEditing ? 1.5 : 1,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Tooltip(
                  message: widget.privacyMode.isEphemeral
                      ? '${security.label} • ${widget.privacyMode.label}'
                      : security.label,
                  child: Icon(
                    widget.privacyMode.isEphemeral && widget.tab.isHomePage
                        ? widget.privacyMode.icon
                        : security.icon,
                    size: 18,
                    color: widget.privacyMode.isEphemeral &&
                            widget.tab.isHomePage
                        ? colorScheme.primary
                        : securityColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const ValueKey<String>('address_input'),
                    controller: _controller,
                    focusNode: _focusNode,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: Theme.of(context).textTheme.bodyMedium,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText:
                          '${widget.searchEngine.displayName} orqali qidiring yoki URL...',
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                if (_isEditing && _controller.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: 'Tozalash',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(_controller.clear),
                  )
                else if (widget.tab.url != null)
                  IconButton(
                    key: const ValueKey<String>('bookmark_toggle_btn'),
                    icon: Icon(
                      widget.isBookmarked
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 20,
                      color: widget.isBookmarked
                          ? Colors.amber.shade700
                          : colorScheme.onSurfaceVariant,
                    ),
                    tooltip: "Xatcho'p",
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onToggleBookmark,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 2),
        if (widget.privacyMode.isEphemeral)
          IconButton(
            key: const ValueKey<String>('burn_session_btn'),
            icon: Icon(
              Icons.local_fire_department_outlined,
              color: colorScheme.primary,
            ),
            tooltip: 'Cookie va sessiyani tozalash',
            onPressed: widget.onBurnSession,
          ),
        PopupMenuButton<BrowserMenuOption>(
          key: const ValueKey<String>('browser_menu_btn'),
          icon: const Icon(Icons.more_vert_rounded),
          tooltip: 'Menyu',
          onSelected: widget.onMenuSelected,
          itemBuilder: (context) => BrowserMenuOption.values
              .map(
                (option) => PopupMenuItem<BrowserMenuOption>(
                  value: option,
                  child: Row(
                    children: [
                      Icon(option.icon, size: 20),
                      const SizedBox(width: 12),
                      Text(option.label),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
