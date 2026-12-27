import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/ui/core/motion/container_transform_route.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/expressive_dialog.dart';
import 'package:mini_browser/ui/core/widgets/expressive_progress.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/browser_library_screen.dart';
import 'package:mini_browser/ui/features/browser/views/tab_switcher_screen.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_error_view.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_omnibox.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_progress_bar.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_start_page.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_toolbar.dart';
import 'package:mini_browser/ui/features/browser/widgets/external_link_banner.dart';
import 'package:mini_browser/ui/features/browser/widgets/server_redirect_banner.dart';

/// Main browser workspace: top toolbar above the tab stack, with the start
/// page, error page, and prompts layered over the page, and the omnibox
/// floating above everything.
class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key, required this.viewModel});

  final BrowserViewModel viewModel;

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  final FocusNode _omniboxFocus = FocusNode(debugLabel: 'omnibox');
  final ScrollController _startPageScroll = ScrollController();

  /// Whether the omnibox covers the screen, including while it shrinks back.
  bool _omniboxOpen = false;

  @override
  void initState() {
    super.initState();
    _omniboxFocus.addListener(_handleOmniboxFocus);
    unawaited(widget.viewModel.initialize());
  }

  @override
  void dispose() {
    _omniboxFocus.dispose();
    _startPageScroll.dispose();
    super.dispose();
  }

  void _handleOmniboxFocus() {
    setState(() => _omniboxOpen = _omniboxOpen || _omniboxFocus.hasFocus);
  }

  void _handleMenuOption(BrowserMenuOption option) {
    switch (option) {
      case BrowserMenuOption.newTab:
        unawaited(widget.viewModel.createTab());
      case BrowserMenuOption.burnSession:
        unawaited(_burnSessionWithFeedback());
      case BrowserMenuOption.toggleBookmark:
        unawaited(widget.viewModel.toggleBookmarkForActiveTab());
      case BrowserMenuOption.openBookmarks:
        _openLibraryPage(BrowserLibrarySection.bookmarks);
      case BrowserMenuOption.openHistory:
        _openLibraryPage(BrowserLibrarySection.history);
      case BrowserMenuOption.clearData:
        unawaited(_clearDataWithFeedback());
      case BrowserMenuOption.openSettings:
        _openLibraryPage(BrowserLibrarySection.settings);
    }
  }

  /// Reloads the page. With random profiles on, that opens a new test session,
  /// which the page itself rarely shows, so a message names the new device.
  Future<void> _reloadWithFeedback() async {
    final viewModel = widget.viewModel;
    final tabId = viewModel.activeTab.id;
    final generation = viewModel.activeSessionGeneration;
    await viewModel.executeCommand(NavigationCommand.reload);
    if (!mounted ||
        viewModel.activeTab.id != tabId ||
        viewModel.activeSessionGeneration == generation) {
      return;
    }
    final profile = viewModel.activeDeviceProfile;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Yangi test sessiyasi #${viewModel.activeSessionGeneration}'
            '${profile == null ? '' : '\n${profile.summary}'}',
          ),
        ),
      );
  }

  Future<void> _burnSessionWithFeedback() async {
    unawaited(HapticFeedback.mediumImpact());
    await widget.viewModel.burnActiveSession();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sessiya tozalandi: cookie, kesh va xotira o‘chirildi'),
      ),
    );
  }

  Future<void> _clearDataWithFeedback() async {
    if (!await confirmClearBrowsingData(context)) return;
    await widget.viewModel.clearBrowsingData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kesh, cookie va tarix tozalandi')),
    );
  }

  void _openTabSwitcher(BuildContext button) {
    _omniboxFocus.unfocus();
    Navigator.of(context).push(
      ContainerTransformRoute<void>(
        origin: ContainerTransformRoute.boundsOf(button),
        builder: (_) => ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) => TabSwitcherScreen(
            tabs: widget.viewModel.tabs,
            activeTabId: widget.viewModel.activeTab.id,
            onSelectTab: widget.viewModel.switchTab,
            onCloseTab: (id) => unawaited(widget.viewModel.closeTab(id)),
            onCreateTab: () => unawaited(widget.viewModel.createTab()),
          ),
        ),
      ),
    );
  }

  void _openLibraryPage(BrowserLibrarySection section) {
    _omniboxFocus.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BrowserLibraryScreen(
          viewModel: widget.viewModel,
          section: section,
          onOpenUrl: (url) => unawaited(widget.viewModel.navigateToInput(url)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;

        if (!widget.viewModel.isInitialized) {
          return const Scaffold(
            body: Center(child: ExpressiveLoadingIndicator(size: 64)),
          );
        }

        final viewModel = widget.viewModel;
        final activeTab = viewModel.activeTab;
        final isEditing = _omniboxFocus.hasFocus;

        return PopScope(
          canPop: !isEditing && !activeTab.canGoBack,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_omniboxFocus.hasFocus) {
              _omniboxFocus.unfocus();
            } else if (activeTab.canGoBack) {
              unawaited(viewModel.executeCommand(NavigationCommand.back));
            }
          },
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: BrowserTheme.systemOverlayStyle(scheme),
            child: Scaffold(
              // The keyboard of the omnibox must not squeeze the page behind.
              resizeToAvoidBottomInset: !_omniboxOpen,
              body: Stack(
                children: [
                  SafeArea(
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            BrowserToolbar(
                              tab: activeTab,
                              tabCount: viewModel.tabCount,
                              isBookmarked: viewModel.isActiveTabBookmarked,
                              privacyMode: viewModel.settings.privacyMode,
                              onCommand: (command) => unawaited(
                                command == NavigationCommand.reload
                                    ? _reloadWithFeedback()
                                    : viewModel.executeCommand(command),
                              ),
                              onBurnSession: () =>
                                  unawaited(_burnSessionWithFeedback()),
                              onOpenTabSwitcher: _openTabSwitcher,
                              onMenuSelected: _handleMenuOption,
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: BrowserProgressBar(
                                status: activeTab.status,
                                progress: activeTab.progress,
                              ),
                            ),
                          ],
                        ),
                        Expanded(child: _buildContent(scheme)),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    child: BrowserOmnibox(
                      viewModel: viewModel,
                      focusNode: _omniboxFocus,
                      startPageScroll: _startPageScroll,
                      onCollapsed: () => setState(() => _omniboxOpen = false),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(ColorScheme scheme) {
    final viewModel = widget.viewModel;
    final activeTab = viewModel.activeTab;
    final tabs = viewModel.tabs;
    final externalLink = viewModel.activeExternalLinkRequest;
    final redirectNotice = viewModel.activeRedirectNotice;

    return Stack(
      children: [
        IndexedStack(
          index: viewModel.activeIndex,
          children: [
            for (var i = 0; i < tabs.length; i++) viewModel.buildTabView(i),
          ],
        ),
        Positioned.fill(
          child: SpringVisibility(
            animateFirst: false,
            spring: MaterialSpring.slowEffects,
            transition: _fadeThrough,
            child: activeTab.isHomePage
                ? ColoredBox(
                    color: scheme.surface,
                    child: BrowserStartPage(
                      scrollController: _startPageScroll,
                      searchEngine: viewModel.settings.searchEngine,
                      privacyMode: viewModel.settings.privacyMode,
                      bookmarks: viewModel.bookmarks,
                      history: viewModel.history,
                      onNavigate: (url) =>
                          unawaited(viewModel.navigateToInput(url)),
                      onOpenSettings: () =>
                          _openLibraryPage(BrowserLibrarySection.settings),
                    ),
                  )
                : null,
          ),
        ),
        Positioned.fill(
          child: SpringVisibility(
            spring: MaterialSpring.slowEffects,
            transition: _fadeThrough,
            child: activeTab.status.hasError
                ? BrowserErrorView(
                    errorMessage:
                        activeTab.errorMessage ?? "Noma'lum tarmoq xatosi",
                    onRetry: () => unawaited(_reloadWithFeedback()),
                    onGoHome: () => unawaited(
                      viewModel.executeCommand(NavigationCommand.home),
                    ),
                  )
                : null,
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SpringVisibility(
                transition: _riseFromBottom,
                child: redirectNotice == null
                    ? null
                    : ServerRedirectBanner(
                        notice: redirectNotice,
                        onDismiss: viewModel.dismissRedirectNotice,
                      ),
              ),
              SpringVisibility(
                transition: _riseFromBottom,
                child: externalLink == null
                    ? null
                    : ExternalLinkBanner(
                        request: externalLink,
                        onOpen: () => unawaited(viewModel.openExternalLink()),
                        onDismiss: viewModel.dismissExternalLink,
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _fadeThrough(double progress, Widget child) => Opacity(
    opacity: unit(progress),
    child: Transform.scale(scale: 0.94 + 0.06 * unit(progress), child: child),
  );

  /// Makes room for a card while it springs up from the bottom edge.
  static Widget _riseFromBottom(double progress, Widget child) => Align(
    alignment: Alignment.topCenter,
    heightFactor: progress < 0 ? 0 : progress,
    child: Opacity(
      opacity: interval(progress, 0, 0.6),
      child: Transform.scale(
        scale: 0.85 + 0.15 * progress,
        alignment: Alignment.bottomCenter,
        child: Padding(padding: const EdgeInsets.only(top: 8), child: child),
      ),
    ),
  );
}
