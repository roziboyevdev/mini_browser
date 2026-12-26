import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/browser_library_screen.dart';
import 'package:mini_browser/ui/features/browser/views/tab_switcher_screen.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_error_view.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_progress_bar.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_start_page.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_toolbar.dart';
import 'package:mini_browser/ui/features/browser/widgets/external_link_banner.dart';

/// Main browser workspace: Chrome-style top toolbar above the tab stack, with
/// the start page, error page, and external-link prompt layered on top.
class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key, required this.viewModel});

  final BrowserViewModel viewModel;

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  final FocusNode _omniboxFocus = FocusNode(debugLabel: 'omnibox');

  @override
  void initState() {
    super.initState();
    unawaited(widget.viewModel.initialize());
  }

  @override
  void dispose() {
    _omniboxFocus.dispose();
    super.dispose();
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

  Future<void> _burnSessionWithFeedback() async {
    await widget.viewModel.burnActiveSession();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sessiya tozalandi: cookie, kesh va xotira o‘chirildi'),
      ),
    );
  }

  Future<void> _clearDataWithFeedback() async {
    await widget.viewModel.clearBrowsingData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kesh, cookie va tarix tozalandi')),
    );
  }

  void _openTabSwitcher() {
    _omniboxFocus.unfocus();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 160),
        pageBuilder: (_, _, _) => ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) => TabSwitcherScreen(
            tabs: widget.viewModel.tabs,
            activeTabId: widget.viewModel.activeTab.id,
            onSelectTab: widget.viewModel.switchTab,
            onCloseTab: (id) => unawaited(widget.viewModel.closeTab(id)),
            onCreateTab: () => unawaited(widget.viewModel.createTab()),
          ),
        ),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
              child: child,
            ),
          );
        },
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
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final viewModel = widget.viewModel;
        final activeTab = viewModel.activeTab;
        final tabs = viewModel.tabs;
        final externalLink = viewModel.activeExternalLinkRequest;

        return PopScope(
          canPop: !activeTab.canGoBack,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && activeTab.canGoBack) {
              unawaited(viewModel.executeCommand(NavigationCommand.back));
            }
          },
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: BrowserTheme.systemOverlayStyle(scheme),
            child: Scaffold(
              body: SafeArea(
                child: Column(
                  children: [
                    BrowserToolbar(
                      tab: activeTab,
                      tabCount: viewModel.tabCount,
                      isBookmarked: viewModel.isActiveTabBookmarked,
                      searchEngine: viewModel.settings.searchEngine,
                      privacyMode: viewModel.settings.privacyMode,
                      focusNode: _omniboxFocus,
                      onSubmitted: (input) =>
                          unawaited(viewModel.navigateToInput(input)),
                      onCommand: (command) =>
                          unawaited(viewModel.executeCommand(command)),
                      onBurnSession: () =>
                          unawaited(_burnSessionWithFeedback()),
                      onOpenTabSwitcher: _openTabSwitcher,
                      onMenuSelected: _handleMenuOption,
                    ),
                    // Chrome draws a hairline under the toolbar over web
                    // content; the start page blends into the toolbar.
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: activeTab.isHomePage
                          ? Colors.transparent
                          : scheme.outlineVariant.withValues(alpha: 0.6),
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          IndexedStack(
                            index: viewModel.activeIndex,
                            children: [
                              for (var i = 0; i < tabs.length; i++)
                                viewModel.buildTabView(i),
                            ],
                          ),
                          if (activeTab.isHomePage)
                            Positioned.fill(
                              child: ColoredBox(
                                color: scheme.surface,
                                child: BrowserStartPage(
                                  searchEngine: viewModel.settings.searchEngine,
                                  privacyMode: viewModel.settings.privacyMode,
                                  bookmarks: viewModel.bookmarks,
                                  history: viewModel.history,
                                  onNavigate: (url) => unawaited(
                                    viewModel.navigateToInput(url),
                                  ),
                                  onOpenSettings: () => _openLibraryPage(
                                    BrowserLibrarySection.settings,
                                  ),
                                  onFocusSearch: _omniboxFocus.requestFocus,
                                ),
                              ),
                            ),
                          if (activeTab.status.hasError)
                            Positioned.fill(
                              child: BrowserErrorView(
                                errorMessage: activeTab.errorMessage ??
                                    "Noma'lum tarmoq xatosi",
                                onRetry: () => unawaited(
                                  viewModel.executeCommand(
                                    NavigationCommand.reload,
                                  ),
                                ),
                                onGoHome: () => unawaited(
                                  viewModel.executeCommand(
                                    NavigationCommand.home,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: BrowserProgressBar(
                              status: activeTab.status,
                              progress: activeTab.progress,
                            ),
                          ),
                          if (externalLink != null)
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 12,
                              child: ExternalLinkBanner(
                                request: externalLink,
                                onOpen: () => unawaited(
                                  viewModel.openExternalLink(),
                                ),
                                onDismiss: viewModel.dismissExternalLink,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
