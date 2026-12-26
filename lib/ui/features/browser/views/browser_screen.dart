import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_address_bar.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_bottom_bar.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_error_view.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_library_sheet.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_progress_bar.dart';
import 'package:mini_browser/ui/features/browser/widgets/browser_start_page.dart';
import 'package:mini_browser/ui/features/browser/widgets/tab_switcher_sheet.dart';

/// Main browser workspace composing address bar, tab stack, and bottom controls.
class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key, required this.viewModel});

  final BrowserViewModel viewModel;

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.viewModel.initialize());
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
        _openLibrarySheet(BrowserLibrarySection.bookmarks);
      case BrowserMenuOption.openHistory:
        _openLibrarySheet(BrowserLibrarySection.history);
      case BrowserMenuOption.clearData:
        unawaited(_clearDataWithFeedback());
      case BrowserMenuOption.openSettings:
        _openLibrarySheet(BrowserLibrarySection.settings);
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
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) => TabSwitcherSheet(
          tabs: widget.viewModel.tabs,
          activeTabId: widget.viewModel.activeTab.id,
          onSelectTab: widget.viewModel.switchTab,
          onCloseTab: (id) => unawaited(widget.viewModel.closeTab(id)),
          onCreateTab: () => unawaited(widget.viewModel.createTab()),
        ),
      ),
    );
  }

  void _openLibrarySheet(BrowserLibrarySection section) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BrowserLibrarySheet(
        viewModel: widget.viewModel,
        initialSection: section,
        onOpenUrl: (url) => unawaited(widget.viewModel.navigateToInput(url)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        if (!widget.viewModel.isInitialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final activeTab = widget.viewModel.activeTab;
        final tabs = widget.viewModel.tabs;

        return PopScope(
          canPop: !activeTab.canGoBack,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && activeTab.canGoBack) {
              unawaited(widget.viewModel.executeCommand(NavigationCommand.back));
            }
          },
          child: Scaffold(
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                    child: BrowserAddressBar(
                      tab: activeTab,
                      isBookmarked: widget.viewModel.isActiveTabBookmarked,
                      searchEngine: widget.viewModel.settings.searchEngine,
                      privacyMode: widget.viewModel.settings.privacyMode,
                      onSubmitted: (input) =>
                          unawaited(widget.viewModel.navigateToInput(input)),
                      onToggleBookmark: () => unawaited(
                        widget.viewModel.toggleBookmarkForActiveTab(),
                      ),
                      onBurnSession: () =>
                          unawaited(_burnSessionWithFeedback()),
                      onMenuSelected: _handleMenuOption,
                    ),
                  ),
                  BrowserProgressBar(
                    status: activeTab.status,
                    progress: activeTab.progress,
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        IndexedStack(
                          index: widget.viewModel.activeIndex,
                          children: [
                            for (var i = 0; i < tabs.length; i++)
                              widget.viewModel.buildTabView(i),
                          ],
                        ),
                        if (activeTab.isHomePage)
                          Positioned.fill(
                            child: ColoredBox(
                              color: Theme.of(context).colorScheme.surface,
                              child: BrowserStartPage(
                                searchEngine:
                                    widget.viewModel.settings.searchEngine,
                                privacyMode:
                                    widget.viewModel.settings.privacyMode,
                                bookmarks: widget.viewModel.bookmarks,
                                history: widget.viewModel.history,
                                onNavigate: (url) => unawaited(
                                  widget.viewModel.navigateToInput(url),
                                ),
                                onOpenSettings: () => _openLibrarySheet(
                                  BrowserLibrarySection.settings,
                                ),
                              ),
                            ),
                          ),
                        if (activeTab.status.hasError)
                          Positioned.fill(
                            child: BrowserErrorView(
                              errorMessage: activeTab.errorMessage ??
                                  "Noma'lum tarmoq xatosi",
                              onRetry: () => unawaited(
                                widget.viewModel.executeCommand(
                                  NavigationCommand.reload,
                                ),
                              ),
                              onGoHome: () => unawaited(
                                widget.viewModel.executeCommand(
                                  NavigationCommand.home,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: BrowserBottomBar(
              tab: activeTab,
              tabCount: widget.viewModel.tabCount,
              onCommand: (cmd) =>
                  unawaited(widget.viewModel.executeCommand(cmd)),
              onOpenTabSwitcher: _openTabSwitcher,
            ),
          ),
        );
      },
    );
  }
}
