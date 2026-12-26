import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/settings_group.dart';
import 'package:mini_browser/ui/core/widgets/site_avatar.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/device_profile_screen.dart';

/// Chrome-style full-screen library page. Each [BrowserLibrarySection]
/// (bookmarks, history, settings) is its own page with a plain top app bar.
class BrowserLibraryScreen extends StatelessWidget {
  const BrowserLibraryScreen({
    super.key,
    required this.viewModel,
    required this.section,
    required this.onOpenUrl,
  });

  final BrowserViewModel viewModel;
  final BrowserLibrarySection section;
  final ValueChanged<String> onOpenUrl;

  void _openUrl(BuildContext context, String url) {
    Navigator.of(context).pop();
    onOpenUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = section == BrowserLibrarySection.settings
        ? BrowserTheme.groupedBackground(scheme)
        : scheme.surface;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        title: Text(section.title),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) => switch (section) {
            BrowserLibrarySection.bookmarks => _BookmarksPage(
                viewModel: viewModel,
                onOpenUrl: (url) => _openUrl(context, url),
              ),
            BrowserLibrarySection.history => _HistoryPage(
                viewModel: viewModel,
                onOpenUrl: (url) => _openUrl(context, url),
              ),
            BrowserLibrarySection.settings => _SettingsPage(
                viewModel: viewModel,
              ),
          },
        ),
      ),
    );
  }
}

class _BookmarksPage extends StatelessWidget {
  const _BookmarksPage({required this.viewModel, required this.onOpenUrl});

  final BrowserViewModel viewModel;
  final ValueChanged<String> onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final bookmarks = viewModel.bookmarks;
    if (bookmarks.isEmpty) {
      return const _EmptyState(
        icon: Icons.star_outline,
        title: "Saqlangan xatcho'plar yo'q",
        message: "Sahifani saqlash uchun menyudagi yulduzcha tugmasini bosing",
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: bookmarks.length,
      itemBuilder: (context, index) {
        final item = bookmarks[index];
        return ListTile(
          contentPadding: const EdgeInsets.only(left: 16, right: 4),
          leading: SiteAvatar(label: item.host),
          title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            item.url,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: "O'chirish",
            onPressed: () => viewModel.removeBookmark(item.url),
          ),
          onTap: () => onOpenUrl(item.url),
        );
      },
    );
  }
}

class _HistoryPage extends StatelessWidget {
  const _HistoryPage({required this.viewModel, required this.onOpenUrl});

  final BrowserViewModel viewModel;
  final ValueChanged<String> onOpenUrl;

  static String _dayLabel(DateTime day, DateTime today) {
    final difference = today.difference(day).inDays;
    if (difference == 0) return 'Bugun';
    if (difference == 1) return 'Kecha';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(day.day)}.${two(day.month)}.${day.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = viewModel.history;
    if (history.isEmpty) {
      return _EmptyState(
        icon: Icons.history,
        title: "Tashriflar tarixi bo'sh",
        message: viewModel.settings.privacyMode.isEphemeral
            ? 'Maxfiy rejim yoqilgan — tashriflar tarixi saqlanmaydi'
            : 'Ochgan sahifalaringiz shu yerda paydo bo‘ladi',
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rows = <Widget>[
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: TextButton(
            onPressed: viewModel.clearHistory,
            child: const Text('Tarixni tozalash'),
          ),
        ),
      ),
    ];
    DateTime? currentDay;
    for (final entry in history) {
      final visited = entry.visitedAt.toLocal();
      final day = DateTime(visited.year, visited.month, visited.day);
      if (day != currentDay) {
        currentDay = day;
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              _dayLabel(day, today),
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );
      }
      rows.add(
        ListTile(
          leading: SiteAvatar(label: entry.host),
          title: Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            entry.host,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => onOpenUrl(entry.url),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 4),
      children: rows,
    );
  }
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({required this.viewModel});

  final BrowserViewModel viewModel;

  String _deviceProfileSummary() {
    if (!viewModel.supportsDeviceProfiles) {
      return 'Faqat Android platformasida ishlaydi';
    }
    if (viewModel.randomDeviceProfileEnabled) {
      return 'Tasodifiy — har kirishda almashadi';
    }
    return viewModel.activeDeviceProfile?.displayName ??
        'Standart (WebView User-Agent)';
  }

  @override
  Widget build(BuildContext context) {
    final settings = viewModel.settings;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        const SettingsSectionHeader('Maxfiylik rejimi'),
        SettingsGroup(
          children: [
            for (final mode in PrivacyMode.values)
              _RadioRow(
                title: mode.label,
                subtitle: mode.description,
                selected: settings.privacyMode == mode,
                onTap: () => viewModel.updatePrivacyMode(mode),
              ),
          ],
        ),
        const SettingsSectionHeader('Qidiruv tizimi'),
        SettingsGroup(
          children: [
            for (final engine in SearchEngine.values)
              _RadioRow(
                title: engine.displayName,
                subtitle: engine.host,
                selected: settings.searchEngine == engine,
                onTap: () => viewModel.updateSearchEngine(engine),
              ),
          ],
        ),
        const SettingsSectionHeader('Qurilma'),
        SettingsGroup(
          children: [
            ListTile(
              key: const ValueKey<String>('device_profile_tile'),
              leading: const Icon(Icons.smartphone),
              title: const Text('Qurilma profili'),
              subtitle: Text(
                _deviceProfileSummary(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DeviceProfileScreen(viewModel: viewModel),
                ),
              ),
            ),
          ],
        ),
        const SettingsSectionHeader('Sayt sozlamalari'),
        SettingsGroup(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.code),
              title: const Text('JavaScript yoqilgan'),
              subtitle: const Text('Veb-sahifalardagi interaktiv skriptlar'),
              value: settings.javaScriptEnabled,
              onChanged: viewModel.setJavaScriptEnabled,
            ),
          ],
        ),
        const SettingsSectionHeader('Maʼlumotlar'),
        SettingsGroup(
          children: [
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Barcha brauzer maʼlumotlarini tozalash'),
              subtitle: const Text('Kesh, cookie va tashriflar tarixi'),
              onTap: () async {
                await viewModel.clearBrowsingData();
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text('Kesh, cookie va tarix tozalandi'),
                      ),
                    );
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// Single-choice row with a radio indicator, as on Chrome's "Search engine"
/// settings page.
class _RadioRow extends StatelessWidget {
  const _RadioRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: ListTile(
        leading: Icon(
          selected
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked,
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: onTap,
      ),
    );
  }
}

/// Centered placeholder for an empty bookmarks or history list.
class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SiteAvatar(
              label: '',
              icon: icon,
              size: 96,
              backgroundColor: scheme.surfaceContainer,
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
