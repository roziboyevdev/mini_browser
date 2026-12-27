import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:mini_browser/domain/enums/browser_enums.dart';
import 'package:mini_browser/ui/core/motion/material_motion.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';
import 'package:mini_browser/ui/core/widgets/expressive_dialog.dart';
import 'package:mini_browser/ui/core/widgets/expressive_page.dart';
import 'package:mini_browser/ui/core/widgets/glass_button.dart';
import 'package:mini_browser/ui/core/widgets/hero_shape.dart';
import 'package:mini_browser/ui/core/widgets/settings_group.dart';
import 'package:mini_browser/ui/core/widgets/site_avatar.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';
import 'package:mini_browser/ui/features/browser/views/device_profile_screen.dart';

/// Full-screen library page. Each [BrowserLibrarySection] (bookmarks,
/// history, settings) is its own page under a large headline.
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

  Future<void> _clearHistory(BuildContext context) async {
    final confirmed = await confirmDestructiveAction(
      context: context,
      icon: Icons.history_rounded,
      title: 'Tarix o‘chirilsinmi?',
      message: 'Ochgan sahifalaringiz ro‘yxati butunlay o‘chadi.',
      confirmLabel: 'O‘chirish',
    );
    if (confirmed) await viewModel.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    void openUrl(String url) {
      Navigator.of(context).pop();
      onOpenUrl(url);
    }

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => ExpressivePage(
        title: section.title,
        actions: [
          if (section == BrowserLibrarySection.history &&
              viewModel.history.isNotEmpty)
            GlassButton(
              key: const ValueKey<String>('clear_history_btn'),
              tooltip: 'Tarixni tozalash',
              icon: CupertinoIcons.trash,
              onPressed: () => unawaited(_clearHistory(context)),
            ),
        ],
        slivers: [
          switch (section) {
            BrowserLibrarySection.bookmarks => _BookmarksPage(
              viewModel: viewModel,
              onOpenUrl: openUrl,
            ),
            BrowserLibrarySection.history => _HistoryPage(
              viewModel: viewModel,
              onOpenUrl: openUrl,
            ),
            BrowserLibrarySection.settings => _SettingsPage(
              viewModel: viewModel,
            ),
          },
        ],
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
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          icon: Icons.star_rounded,
          shape: MaterialShape.sunny,
          title: "Saqlangan xatcho'plar yo'q",
          message:
              'Sahifani saqlash uchun menyudagi yulduzcha tugmasini '
              'bosing',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.builder(
        itemCount: bookmarks.length,
        itemBuilder: (context, index) {
          final item = bookmarks[index];
          return SegmentedRow(
            key: ValueKey<String>(item.url),
            index: index,
            count: bookmarks.length,
            child: ListTile(
              contentPadding: const EdgeInsets.only(left: 16, right: 6),
              leading: SiteAvatar(label: item.host),
              title: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                item.url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: "O'chirish",
                onPressed: () => viewModel.removeBookmark(item.url),
              ),
              onTap: () => onOpenUrl(item.url),
            ),
          );
        },
      ),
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
    final history = viewModel.history;
    if (history.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          icon: Icons.history_rounded,
          shape: MaterialShape.cookie12,
          title: "Tashriflar tarixi bo'sh",
          message: viewModel.settings.privacyMode.isEphemeral
              ? 'Maxfiy rejim yoqilgan — tashriflar tarixi saqlanmaydi'
              : 'Ochgan sahifalaringiz shu yerda paydo bo‘ladi',
        ),
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = <DateTime, List<int>>{};
    for (final (index, entry) in history.indexed) {
      final visited = entry.visitedAt.toLocal();
      final day = DateTime(visited.year, visited.month, visited.day);
      days.putIfAbsent(day, () => []).add(index);
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverMainAxisGroup(
        slivers: [
          for (final MapEntry(key: day, value: entries) in days.entries) ...[
            SliverToBoxAdapter(
              child: SettingsSectionHeader(_dayLabel(day, today)),
            ),
            SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = history[entries[index]];
                return SegmentedRow(
                  index: index,
                  count: entries.length,
                  child: ListTile(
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
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({required this.viewModel});

  final BrowserViewModel viewModel;

  String _deviceProfileSummary() {
    if (!viewModel.supportsDeviceProfiles) {
      return 'Bu platformada mavjud emas';
    }
    if (viewModel.randomDeviceProfileEnabled) {
      final verifiedCount = viewModel.verifiedProfiles.length;
      return 'Tasodifiy ($verifiedCount ta Verified)';
    }
    return viewModel.activeDeviceProfile?.summary ??
        'Standart (Native GeckoView)';
  }

  @override
  Widget build(BuildContext context) {
    final settings = viewModel.settings;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.list(
        children: [
          const SettingsSectionHeader('Maxfiylik rejimi'),
          SettingsGroup(
            selectedIndex: settings.privacyMode.index,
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
            selectedIndex: settings.searchEngine.index,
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
                leading: const SettingsIcon(Icons.smartphone_rounded),
                title: const Text('Qurilma profili'),
                subtitle: Text(
                  _deviceProfileSummary(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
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
                secondary: const SettingsIcon(Icons.code_rounded),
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
                leading: const SettingsIcon(Icons.delete_sweep_rounded),
                title: const Text('Barcha brauzer maʼlumotlarini tozalash'),
                subtitle: const Text('Kesh, cookie va tashriflar tarixi'),
                onTap: () async {
                  if (!await confirmClearBrowsingData(context)) return;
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
      ),
    );
  }
}

/// Single-choice row whose indicator springs from an empty ring into a badge
/// with a check mark.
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
        leading: SpringBuilder(
          value: selected ? 1 : 0,
          spring: MaterialSpring.fastSpatial,
          builder: (context, value, _) => Container(
            width: 32,
            height: 32,
            decoration: ShapeDecoration(
              color: Color.lerp(
                scheme.primary.withValues(alpha: 0),
                scheme.primary,
                unit(value),
              ),
              shape: MaterialShapeBorder(
                MaterialShape.circle,
                target: MaterialShape.cookie9,
                morph: value,
                rotation: value,
                side: BorderSide(
                  color: Color.lerp(
                    scheme.outline,
                    scheme.primary,
                    unit(value),
                  )!,
                  width: 2,
                ),
              ),
            ),
            child: value <= 0
                ? null
                : Transform.scale(
                    scale: value,
                    child: Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: scheme.onPrimary,
                    ),
                  ),
          ),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: onTap,
      ),
    );
  }
}
