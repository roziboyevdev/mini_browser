import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

/// Multi-section sheet driven by [BrowserLibrarySection] (bookmarks, history, settings).
class BrowserLibrarySheet extends StatefulWidget {
  const BrowserLibrarySheet({
    super.key,
    required this.viewModel,
    required this.initialSection,
    required this.onOpenUrl,
  });

  final BrowserViewModel viewModel;
  final BrowserLibrarySection initialSection;
  final ValueChanged<String> onOpenUrl;

  @override
  State<BrowserLibrarySheet> createState() => _BrowserLibrarySheetState();
}

class _BrowserLibrarySheetState extends State<BrowserLibrarySheet> {
  late BrowserLibrarySection _section;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.68,
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<BrowserLibrarySection>(
                    segments: BrowserLibrarySection.values
                        .map(
                          (section) => ButtonSegment<BrowserLibrarySection>(
                            value: section,
                            icon: Icon(section.icon, size: 18),
                            label: Text(section.title),
                          ),
                        )
                        .toList(),
                    selected: {_section},
                    onSelectionChanged: (selection) {
                      setState(() => _section = selection.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: switch (_section) {
                      BrowserLibrarySection.bookmarks => _BookmarksTab(
                          viewModel: widget.viewModel,
                          onOpenUrl: widget.onOpenUrl,
                        ),
                      BrowserLibrarySection.history => _HistoryTab(
                          viewModel: widget.viewModel,
                          onOpenUrl: widget.onOpenUrl,
                        ),
                      BrowserLibrarySection.settings => _SettingsTab(
                          viewModel: widget.viewModel,
                        ),
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BookmarksTab extends StatelessWidget {
  const _BookmarksTab({
    required this.viewModel,
    required this.onOpenUrl,
  });

  final BrowserViewModel viewModel;
  final ValueChanged<String> onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final bookmarks = viewModel.bookmarks;
    if (bookmarks.isEmpty) {
      return const Center(child: Text("Saqlangan xatcho'plar yo'q"));
    }
    return ListView.builder(
      itemCount: bookmarks.length,
      itemBuilder: (context, index) {
        final item = bookmarks[index];
        return ListTile(
          leading: const Icon(Icons.star_rounded),
          title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(item.url, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => viewModel.removeBookmark(item.url),
          ),
          onTap: () {
            Navigator.of(context).pop();
            onOpenUrl(item.url);
          },
        );
      },
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({
    required this.viewModel,
    required this.onOpenUrl,
  });

  final BrowserViewModel viewModel;
  final ValueChanged<String> onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final history = viewModel.history;
    if (history.isEmpty) {
      final message = viewModel.settings.privacyMode.isEphemeral
          ? "Maxfiy rejim yoqilgan — tashriflar tarixi saqlanmaydi"
          : "Tashriflar tarixi bo'sh";
      return Center(child: Text(message, textAlign: TextAlign.center));
    }
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: viewModel.clearHistory,
            icon: const Icon(Icons.delete_sweep_outlined),
            label: const Text('Tarixni tozalash'),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: history.length,
            itemBuilder: (context, index) {
              final entry = history[index];
              return ListTile(
                leading: const Icon(Icons.public_rounded),
                title: Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  entry.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenUrl(entry.url);
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SettingsTab extends StatelessWidget {
  const _SettingsTab({required this.viewModel});

  final BrowserViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final settings = viewModel.settings;
    return ListView(
      children: [
        Text(
          'Maxfiylik rejimi',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        SegmentedButton<PrivacyMode>(
          segments: PrivacyMode.values
              .map(
                (mode) => ButtonSegment<PrivacyMode>(
                  value: mode,
                  icon: Icon(mode.icon, size: 18),
                  label: Text(mode.label),
                ),
              )
              .toList(),
          selected: {settings.privacyMode},
          onSelectionChanged: (selection) =>
              viewModel.updatePrivacyMode(selection.first),
        ),
        const SizedBox(height: 6),
        Text(
          settings.privacyMode.description,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const Divider(height: 28),
        Text(
          'Qidiruv tizimi',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SearchEngine.values
              .map(
                (engine) => ChoiceChip(
                  label: Text(engine.displayName),
                  selected: settings.searchEngine == engine,
                  onSelected: (_) => viewModel.updateSearchEngine(engine),
                ),
              )
              .toList(),
        ),
        const Divider(height: 28),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('JavaScript yoqilgan'),
          subtitle: const Text('Veb-sahifalardagi interaktiv skriptlar'),
          value: settings.javaScriptEnabled,
          onChanged: viewModel.setJavaScriptEnabled,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            await viewModel.clearBrowsingData();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Kesh, cookie va tarix tozalandi')),
              );
            }
          },
          icon: const Icon(Icons.cleaning_services_outlined),
          label: const Text('Barcha brauzer maʼlumotlarini tozalash'),
        ),
      ],
    );
  }
}
