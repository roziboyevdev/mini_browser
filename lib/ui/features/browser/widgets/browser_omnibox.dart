import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/models/browser_models.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/hero_shape.dart';
import 'package:mini_browser/ui/core/widgets/settings_group.dart';
import 'package:mini_browser/ui/core/widgets/site_avatar.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/view_models/omnibox_suggestions.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_start_page.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_toolbar.dart';

/// The one address and search field of the browser. It fills the screen it is
/// placed in and draws itself wherever it currently belongs:
///
/// * a large box in the middle of the start page, following its scrolling and
///   docking into the toolbar,
/// * a pill in the toolbar while a page is open,
/// * a full-screen search view with suggestions while it has focus.
///
/// Springs carry it between these places. The text field itself is never
/// rebuilt elsewhere, so the keyboard stays connected throughout.
class BrowserOmnibox extends StatefulWidget {
  const BrowserOmnibox({
    super.key,
    required this.viewModel,
    required this.focusNode,
    required this.startPageScroll,
    required this.onCollapsed,
  });

  final BrowserViewModel viewModel;
  final FocusNode focusNode;
  final ScrollController startPageScroll;

  /// Called once the search view has shrunk back to its resting place.
  final VoidCallback onCollapsed;

  @override
  State<BrowserOmnibox> createState() => _BrowserOmniboxState();
}

class _BrowserOmniboxState extends State<BrowserOmnibox>
    with TickerProviderStateMixin {
  static const double _fieldHeight = 56;

  final _UrlEditingController _controller = _UrlEditingController();
  late final AnimationController _expansion;
  late final AnimationController _home;
  late BrowserTab _tab;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.viewModel.activeTab;
    _expansion = AnimationController.unbounded(vsync: this, value: 0);
    _home = AnimationController.unbounded(
      vsync: this,
      value: _tab.isHomePage ? 1 : 0,
    );
    _showRestingAddress();
    widget.focusNode.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(BrowserOmnibox oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = _tab;
    _tab = widget.viewModel.activeTab;
    if (previous.isHomePage != _tab.isHomePage) {
      _home.springTo(_tab.isHomePage ? 1 : 0);
    }
    final addressChanged =
        previous.id != _tab.id ||
        previous.displayAddress != _tab.displayAddress;
    if (!_isEditing && addressChanged) _showRestingAddress();
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChanged);
    _expansion.dispose();
    _home.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// The scheme and `www.` stay hidden while the omnibox is at rest, and
  /// everything after the host is de-emphasized.
  void _showRestingAddress() {
    final url = _tab.url;
    if (url == null || url.host.isEmpty) {
      _controller
        ..emphasizedLength = null
        ..text = _tab.displayAddress;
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
          ..text = _tab.displayAddress
          ..selection = TextSelection(
            baseOffset: 0,
            extentOffset: _tab.displayAddress.length,
          );
      } else {
        _showRestingAddress();
      }
    });
    _expansion.springTo(hasFocus ? 1 : 0).then<void>((_) {
      if (mounted && !_isEditing) widget.onCollapsed();
    });
  }

  void _open(String input) {
    widget.focusNode.unfocus();
    if (input.trim().isNotEmpty) {
      unawaited(widget.viewModel.navigateToInput(input.trim()));
    }
  }

  void _openSuggestion(OmniboxSuggestion suggestion) {
    if (suggestion.kind == OmniboxSuggestionKind.openTab) {
      widget.focusNode.unfocus();
      widget.viewModel.switchTab(suggestion.target);
    } else {
      _open(suggestion.target);
    }
  }

  void _fillIn(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _copyAddress(String address) async {
    widget.focusNode.unfocus();
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: address));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Manzil nusxalandi')));
  }

  /// Where the omnibox rests for the current page and scroll position.
  Rect _restingRect(Size size, double safeTop) {
    final scroll = widget.startPageScroll.hasClients
        ? widget.startPageScroll.offset
        : 0.0;
    final home = _home.value;
    final isWide = size.width > BrowserStartPage.maxWidth + 32;
    final margin = isWide ? (size.width - BrowserStartPage.maxWidth) / 2 : 16.0;

    // On the start page nothing sits to the left of the docked pill.
    final toolbar = Rect.fromLTRB(
      lerpDouble(BrowserToolbar.leadingWidth, 16, home)!,
      safeTop + BrowserToolbar.pillTop,
      size.width - BrowserToolbar.trailingWidth,
      safeTop + BrowserToolbar.pillTop + BrowserToolbar.pillHeight,
    );

    final contentTop = safeTop + BrowserTheme.toolbarHeight;
    final freeTop = contentTop + BrowserStartPage.searchBoxTop - scroll;
    final docking = interval(contentTop - freeTop, 0, contentTop - toolbar.top);
    final box = Rect.fromLTWH(
      margin,
      math.max(freeTop, toolbar.top),
      size.width - 2 * margin,
      BrowserStartPage.searchBoxHeight,
    );
    final docked = Rect.fromLTWH(
      lerpDouble(box.left, toolbar.left, docking)!,
      box.top,
      lerpDouble(box.width, toolbar.width, docking)!,
      lerpDouble(box.height, toolbar.height, docking)!,
    );
    return Rect.lerp(toolbar, docked, home)!;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    _controller.deemphasizedColor = scheme.onSurfaceVariant;
    final safeTop = MediaQuery.viewPaddingOf(context).top;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final field = _buildField(context);
        final leading = _buildLeading(context);
        return AnimatedBuilder(
          animation: Listenable.merge([
            _expansion,
            _home,
            widget.startPageScroll,
          ]),
          builder: (context, _) {
            // Shrinking overshoots relative to the whole screen, far too much
            // for a small pill.
            final raw = _expansion.value;
            final open = raw < 0 ? raw * 0.3 : raw;
            final rest = _restingRect(size, safeTop);
            final rect = Rect.lerp(rest, Offset.zero & size, open)!;
            final openness = unit(open);
            final fieldHeight = lerpDouble(
              rest.height,
              _fieldHeight,
              openness,
            )!;
            final fieldTop = lerpDouble(0, safeTop + 4, openness)!;

            return Stack(
              children: [
                Positioned.fromRect(
                  rect: rect,
                  child: Material(
                    color: Color.lerp(
                      BrowserTheme.omniboxColor(scheme),
                      scheme.surface,
                      interval(open, 0.3, 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    // Stays round while it travels and squares off only as it
                    // meets the screen edges.
                    borderRadius: BorderRadius.circular(
                      lerpDouble(rest.height / 2, 40, openness)! *
                          (1 - interval(open, 0.8, 1)),
                    ),
                    child: Stack(
                      children: [
                        if (open > 0.02)
                          Positioned(
                            key: const ValueKey<String>('suggestions'),
                            top: fieldTop + fieldHeight,
                            left: 0,
                            width: size.width,
                            height: size.height - safeTop - 4 - _fieldHeight,
                            child: Opacity(
                              opacity: interval(open, 0.35, 0.95),
                              child: _buildSuggestions(open),
                            ),
                          ),
                        // Keyed so the field keeps its state (and the open
                        // keyboard) when the suggestions join it.
                        Positioned(
                          key: const ValueKey<String>('field'),
                          top: fieldTop,
                          left: lerpDouble(0, 8, openness),
                          right: lerpDouble(0, 8, openness),
                          height: fieldHeight,
                          child: Row(
                            children: [
                              SizedBox(width: 48, child: leading),
                              Expanded(child: field),
                              _buildTrailing(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Page state at rest; turns into a back arrow while the view expands.
  Widget _buildLeading(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final privacy = widget.viewModel.settings.privacyMode;
    final security = _tab.security;
    final showPrivacyBadge = privacy.isEphemeral && _tab.isHomePage;

    return AnimatedBuilder(
      animation: _expansion,
      builder: (context, _) {
        final open = unit(_expansion.value);
        return Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            if (open < 1)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: widget.focusNode.requestFocus,
              ),
            if (open < 1)
              Opacity(
                opacity: 1 - interval(open, 0, 0.5),
                child: Transform.rotate(
                  angle: open * math.pi / 2,
                  child: Tooltip(
                    message: privacy.isEphemeral
                        ? '${security.label} • ${privacy.label}'
                        : security.label,
                    child: Icon(
                      showPrivacyBadge ? privacy.icon : security.icon,
                      size: 22,
                      color: showPrivacyBadge
                          ? scheme.primary
                          : BrowserTheme.securityColor(security, scheme),
                    ),
                  ),
                ),
              ),
            if (open > 0)
              Opacity(
                opacity: interval(open, 0.4, 1),
                child: Transform.rotate(
                  angle: (open - 1) * math.pi / 2,
                  child: IconButton(
                    key: const ValueKey<String>('omnibox_close_btn'),
                    tooltip: 'Orqaga',
                    icon: const Icon(CupertinoIcons.back),
                    onPressed: widget.focusNode.unfocus,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildField(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final engine = widget.viewModel.settings.searchEngine;

    return TextField(
      key: const ValueKey<String>('address_input'),
      controller: _controller,
      focusNode: widget.focusNode,
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.go,
      autocorrect: false,
      enableSuggestions: false,
      style: theme.textTheme.bodyLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w500,
      ),
      cursorColor: scheme.primary,
      cursorWidth: 2.5,
      cursorRadius: const Radius.circular(2),
      decoration: InputDecoration(
        filled: false,
        isDense: true,
        // Tall enough that a tap anywhere on the pill counts.
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        hintText: '${engine.displayName} orqali qidiring yoki URL kiriting',
        hintMaxLines: 1,
      ),
      onSubmitted: _open,
    );
  }

  Widget _buildTrailing() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, child) => SpringBuilder(
        value: _isEditing && value.text.isNotEmpty ? 1 : 0,
        spring: MaterialSpring.fastSpatial,
        builder: (context, shown, child) => SizedBox(
          width: 16 + 32 * unit(shown),
          child: shown <= 0.01
              ? null
              : Transform.scale(scale: math.max(0, shown), child: child),
        ),
        child: child,
      ),
      child: OverflowBox(
        maxWidth: 48,
        child: IconButton(
          icon: const Icon(Icons.close_rounded, size: 22),
          tooltip: 'Tozalash',
          onPressed: _controller.clear,
        ),
      ),
    );
  }

  Widget _buildSuggestions(double open) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        final viewModel = widget.viewModel;
        // The untouched address of the open page is not a query yet.
        final query = !_isEditing || value.text == _tab.displayAddress
            ? ''
            : value.text;
        final suggestions = buildOmniboxSuggestions(
          query: query,
          resolved: viewModel.resolveInput(query),
          searchEngine: viewModel.settings.searchEngine,
          tabs: viewModel.tabs,
          activeTabId: _tab.id,
          bookmarks: viewModel.bookmarks,
          history: viewModel.history,
        );
        final address = _tab.displayAddress;
        final rows = [
          if (query.isEmpty && address.isNotEmpty)
            _CurrentPageRow(
              title: _tab.displayTitle,
              address: address,
              onCopy: () => unawaited(_copyAddress(address)),
              onEdit: () => _fillIn(address),
            ),
          for (final suggestion in suggestions)
            _SuggestionRow(
              suggestion: suggestion,
              onTap: () => _openSuggestion(suggestion),
              onFillIn: suggestion.kind == OmniboxSuggestionKind.openTab
                  ? null
                  : () => _fillIn(suggestion.target),
            ),
        ];
        final padding = EdgeInsets.fromLTRB(
          12,
          12,
          12,
          16 +
              math.max(
                MediaQuery.viewInsetsOf(context).bottom,
                MediaQuery.viewPaddingOf(context).bottom,
              ),
        );
        if (rows.isEmpty) {
          return SingleChildScrollView(
            padding: padding,
            child: const EmptyState(
              icon: Icons.travel_explore_rounded,
              shape: MaterialShape.clover,
              title: 'Nimani qidiramiz?',
              message: 'So‘z yozing yoki sayt manzilini kiriting',
            ),
          );
        }
        return NotificationListener<ScrollStartNotification>(
          // Scrolling puts the keyboard away but keeps the search view open.
          onNotification: (notification) {
            if (notification.dragDetails != null) {
              unawaited(
                SystemChannels.textInput.invokeMethod<void>('TextInput.hide'),
              );
            }
            return false;
          },
          child: ListView.builder(
            padding: padding,
            itemCount: rows.length,
            itemBuilder: (context, index) => Transform.translate(
              // Rows further down travel further, which staggers them.
              offset: Offset(0, (1 - open) * 22 * (index + 1)),
              child: SegmentedRow(
                index: index,
                count: rows.length,
                child: rows[index],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The page being shown, with shortcuts to copy or edit its address.
class _CurrentPageRow extends StatelessWidget {
  const _CurrentPageRow({
    required this.title,
    required this.address,
    required this.onCopy,
    required this.onEdit,
  });

  final String title;
  final String address;
  final VoidCallback onCopy;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 14, right: 6),
      leading: SiteAvatar(label: Uri.tryParse(address)?.host ?? title),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(address, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Nusxalash',
            icon: const Icon(Icons.content_copy_rounded, size: 22),
            onPressed: onCopy,
          ),
          IconButton(
            tooltip: 'Tahrirlash',
            icon: const Icon(Icons.edit_outlined, size: 22),
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.suggestion,
    required this.onTap,
    required this.onFillIn,
  });

  final OmniboxSuggestion suggestion;
  final VoidCallback onTap;
  final VoidCallback? onFillIn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isQuery =
        suggestion.kind == OmniboxSuggestionKind.search ||
        suggestion.kind == OmniboxSuggestionKind.address;
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 14, right: 6),
      leading: SiteAvatar(
        label: suggestion.subtitle,
        icon: suggestion.kind.icon,
        shape: isQuery ? MaterialShape.cookie9 : MaterialShape.circle,
        backgroundColor: isQuery
            ? scheme.primaryContainer
            : scheme.secondaryContainer,
        foregroundColor: isQuery
            ? scheme.onPrimaryContainer
            : scheme.onSecondaryContainer,
      ),
      title: Text(
        suggestion.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        suggestion.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: onFillIn == null || isQuery
          ? null
          : IconButton(
              tooltip: 'Maydonga qo‘yish',
              icon: const Icon(Icons.north_west_rounded, size: 20),
              onPressed: onFillIn,
            ),
      onTap: onTap,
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
