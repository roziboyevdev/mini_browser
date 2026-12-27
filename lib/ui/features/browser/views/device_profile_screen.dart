import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/shapes/material_shape.dart';
import 'package:mini_browser/ui/core/widgets/expressive_button_group.dart';
import 'package:mini_browser/ui/core/widgets/expressive_dialog.dart';
import 'package:mini_browser/ui/core/widgets/expressive_menu.dart';
import 'package:mini_browser/ui/core/widgets/expressive_page.dart';
import 'package:mini_browser/ui/core/widgets/glass_button.dart';
import 'package:mini_browser/ui/core/widgets/hero_shape.dart';
import 'package:mini_browser/ui/core/widgets/settings_group.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

enum _ProfileFilter {
  all('Hammasi'),
  verified('Verified'),
  unsupported('Unsupported'),
  incompatible('Incompatible');

  const _ProfileFilter(this.label);
  final String label;

  bool matches(DeviceProfile profile) => switch (this) {
    _ProfileFilter.all => true,
    _ProfileFilter.verified =>
      profile.verificationStatus == ProfileVerificationStatus.verified,
    _ProfileFilter.unsupported =>
      profile.verificationStatus == ProfileVerificationStatus.unsupported,
    _ProfileFilter.incompatible =>
      profile.verificationStatus == ProfileVerificationStatus.incompatible,
  };
}

/// Settings → Qurilma profili: loads discovered profiles from the JSON
/// catalog, filters by verification status, previews full hardware/browser
/// metadata, applies/resets profiles, rotates verified profiles on refresh,
/// and tracks session/profile history.
class DeviceProfileScreen extends StatefulWidget {
  const DeviceProfileScreen({super.key, required this.viewModel});

  final BrowserViewModel viewModel;

  @override
  State<DeviceProfileScreen> createState() => _DeviceProfileScreenState();
}

class _DeviceProfileScreenState extends State<DeviceProfileScreen> {
  final TextEditingController _searchController = TextEditingController();
  _ProfileFilter _filter = _ProfileFilter.all;
  bool _busy = false;
  String? _effectiveUserAgent;

  BrowserViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshEffectiveUserAgent());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshEffectiveUserAgent() async {
    final ua = await _viewModel.readEffectiveUserAgent();
    if (!mounted) return;
    setState(() => _effectiveUserAgent = ua);
  }

  Future<void> _runAction(
    Future<void> Function() action,
    String message,
  ) async {
    setState(() => _busy = true);
    try {
      await action();
      await _refreshEffectiveUserAgent();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  List<DeviceProfile> _filteredProfiles(List<DeviceProfile> catalog) {
    final query = _searchController.text.trim().toLowerCase();
    return catalog
        .where((profile) {
          if (!_filter.matches(profile)) return false;
          if (query.isEmpty) return true;
          return profile.fullDeviceName.toLowerCase().contains(query) ||
              profile.deviceModel.toLowerCase().contains(query) ||
              profile.osLabel.toLowerCase().contains(query) ||
              profile.browserLabel.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  Future<void> _showImportCatalogDialog() async {
    final controller = TextEditingController();
    final rawJson = await showExpressiveDialog<String>(
      context: context,
      builder: (context) => ExpressiveDialog(
        icon: Icons.data_object_rounded,
        shape: MaterialShape.cookie12,
        title: 'Katalog JSON yangilash',
        message:
            'Yangi topilgan profillar JSON ro‘yxatini kiriting '
            '(yoki { "profiles": [...] } formatida):',
        content: TextField(
          key: const ValueKey<String>('catalog_import_input'),
          controller: controller,
          minLines: 4,
          maxLines: 8,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          decoration: const InputDecoration(hintText: '{"profiles": [...]}'),
        ),
        confirmKey: const ValueKey<String>('catalog_import_confirm_btn'),
        confirmLabel: 'Qo‘shish',
        onConfirm: () => Navigator.of(context).pop(controller.text),
      ),
    );
    controller.dispose();
    if (rawJson == null || rawJson.trim().isEmpty || !mounted) return;

    try {
      final result = await _viewModel.updateCatalogFromJson(rawJson);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Katalog yangilandi: +${result.addedCount} yangi, '
              '${result.updatedCount} yangilangan, '
              '${result.skippedCount} o‘tkazib yuborilgan',
            ),
          ),
        );
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('JSON xatosi: ${error.message}')),
        );
    }
  }

  void _showProfilePreview(DeviceProfile profile) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      sheetAnimationStyle: const AnimationStyle(
        curve: Curves.easeOutQuint,
        duration: Duration(milliseconds: 520),
        reverseDuration: Duration(milliseconds: 220),
      ),
      builder: (context) => _ProfilePreviewSheet(
        profile: profile,
        onApply: () {
          Navigator.of(context).pop();
          unawaited(
            _runAction(
              () => _viewModel.applyDeviceProfile(profile),
              '“${profile.fullDeviceName}” profili qo‘llandi',
            ),
          );
        },
        onCopyUa: () async {
          await Clipboard.setData(ClipboardData(text: profile.userAgent));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(content: Text('User-Agent nusxalandi')),
            );
        },
      ),
    );
  }

  Future<void> _openCatalogMenu(BuildContext button) async {
    final action = await showExpressiveMenu<Future<void> Function()>(
      anchor: button,
      groups: [
        [
          ExpressiveMenuItem(
            value: _showImportCatalogDialog,
            icon: Icons.data_object_rounded,
            label: 'JSON katalogini yangilash',
          ),
        ],
        [
          ExpressiveMenuItem(
            value: () => _runAction(
              _viewModel.resetCatalogToBundled,
              'Standart JSON katalog tiklandi',
            ),
            icon: Icons.settings_backup_restore_rounded,
            label: 'Asl JSON katalogni tiklash',
          ),
        ],
      ],
    );
    if (mounted) await action?.call();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => ExpressivePage(
        title: 'Qurilma profili',
        actions: [
          GlassButton(
            key: const ValueKey<String>('verify_catalog_btn'),
            tooltip: 'Katalogni tekshirish',
            icon: CupertinoIcons.checkmark_shield,
            onPressed: _busy
                ? null
                : () => unawaited(
                    _runAction(
                      _viewModel.verifyCatalogAgainstActiveEngine,
                      'Katalog dvigatelga nisbatan tekshirildi',
                    ),
                  ),
          ),
          Builder(
            builder: (context) => GlassButton(
              key: const ValueKey<String>('catalog_menu_btn'),
              tooltip: 'Katalog menyusi',
              icon: CupertinoIcons.ellipsis,
              onPressed: () => unawaited(_openCatalogMenu(context)),
            ),
          ),
        ],
        slivers: _viewModel.supportsDeviceProfiles
            ? _buildContent(context)
            : const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.phonelink_off_rounded,
                    title: 'Profillar mavjud emas',
                    message:
                        'Bu platformada dinamik qurilma profillari '
                        'qo‘llanmaydi.',
                  ),
                ),
              ],
      ),
    );
  }

  List<Widget> _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    final catalog = _viewModel.deviceCatalog;
    final randomPoolCount = _viewModel.verifiedRandomPool.length;
    final filtered = _filteredProfiles(catalog);
    final activeProfile = _viewModel.activeDeviceProfile;
    final randomMode = _viewModel.randomDeviceProfileEnabled;
    final history = _viewModel.profileHistory;

    const padding = EdgeInsets.symmetric(horizontal: 16);
    return [
      SliverPadding(
        padding: padding,
        sliver: SliverList.list(
          children: [
            _ActiveProfileCard(
              activeProfile: activeProfile,
              effectiveUserAgent: _effectiveUserAgent,
              isRandom: randomMode,
              sessionGeneration: _viewModel.activeSessionGeneration,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey<String>('new_session_btn'),
              style: const ButtonStyle(
                minimumSize: WidgetStatePropertyAll(Size.fromHeight(60)),
              ),
              onPressed: _busy
                  ? null
                  : () => unawaited(
                      _runAction(
                        () =>
                            _viewModel.startNewTestSession(rotateProfile: true),
                        'Yangi test sessiyasi yaratildi',
                      ),
                    ),
              icon: const Icon(Icons.autorenew_rounded),
              label: const Text('Yangi test sessiyasi'),
            ),
            const SizedBox(height: 8),
            ExpressiveButtonGroup(
              children: [
                _SecondaryAction(
                  key: const ValueKey<String>('default_profile_btn'),
                  icon: Icons.star_rounded,
                  label: 'Standart profil',
                  onPressed: _busy || _viewModel.defaultCatalogProfile == null
                      ? null
                      : () => unawaited(
                          _runAction(
                            _viewModel.applyDefaultDeviceProfile,
                            'Standart katalog profili qo‘llandi',
                          ),
                        ),
                ),
                _SecondaryAction(
                  key: const ValueKey<String>('reset_profile_btn'),
                  icon: Icons.restart_alt_rounded,
                  label: 'Tiklash',
                  onPressed: _busy || (activeProfile == null && !randomMode)
                      ? null
                      : () => unawaited(
                          _runAction(
                            _viewModel.resetDeviceProfile,
                            'Native standart holat tiklandi',
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SettingsGroup(
              children: [
                SwitchListTile(
                  key: const ValueKey<String>('random_profile_switch'),
                  secondary: const SettingsIcon(Icons.shuffle_rounded),
                  title: const Text('Refresh’da tasodifiy profil'),
                  subtitle: Text(
                    'Verified Chrome ($randomPoolCount ta) profillar orasidan '
                    'tanlaydi va har refresh’da barcha cookie’larni o‘chirib yangi sessiya ochadi',
                  ),
                  value: randomMode,
                  onChanged: _busy
                      ? null
                      : (value) => unawaited(
                          _runAction(
                            () => _viewModel.setRandomDeviceProfile(value),
                            value
                                ? 'Tasodifiy rejim yoqildi'
                                : 'Tasodifiy rejim o‘chirildi',
                          ),
                        ),
                ),
              ],
            ),
            SettingsSectionHeader(
              'Dinamik katalog (${catalog.length} ta profil)',
            ),
            TextField(
              key: const ValueKey<String>('profile_search_input'),
              controller: _searchController,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Model, OS yoki brauzer bo‘yicha qidirish…',
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () =>
                            setState(() => _searchController.clear()),
                      ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final filter in _ProfileFilter.values) ...[
                    FilterChip(
                      key: ValueKey<String>('filter_${filter.name}'),
                      label: Text(
                        '${filter.label} '
                        '(${catalog.where(filter.matches).length})',
                      ),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      if (filtered.isEmpty)
        const SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.search_off_rounded,
            shape: MaterialShape.pentagon,
            title: 'Hech narsa topilmadi',
            message: 'Tanlangan filtr bo‘yicha profillar topilmadi',
          ),
        )
      else
        SliverPadding(
          padding: padding,
          sliver: SliverList.builder(
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final profile = filtered[index];
              return SegmentedRow(
                key: ValueKey<String>('catalog_row_${profile.id}'),
                index: index,
                count: filtered.length,
                selected: activeProfile?.id == profile.id,
                child: _CatalogProfileTile(
                  profile: profile,
                  isSelected: activeProfile?.id == profile.id,
                  busy: _busy,
                  onTap: () => unawaited(
                    _runAction(
                      () => _viewModel.applyDeviceProfile(profile),
                      '“${profile.fullDeviceName}” profili qo‘llandi',
                    ),
                  ),
                  onPreview: () => _showProfilePreview(profile),
                ),
              );
            },
          ),
        ),
      if (history.isNotEmpty)
        SliverPadding(
          padding: padding,
          sliver: SliverList.list(
            children: [
              SettingsSectionHeader(
                'Profil tarixi (${history.length})',
                trailing: TextButton(
                  key: const ValueKey<String>('clear_profile_history_btn'),
                  onPressed: _busy
                      ? null
                      : () => unawaited(
                          _runAction(
                            _viewModel.clearProfileHistory,
                            'Profil tarixi tozalandi',
                          ),
                        ),
                  child: const Text('Tozalash'),
                ),
              ),
              SettingsGroup(
                children: [
                  for (final entry in history.take(15))
                    ListTile(
                      leading: _StatusDot(status: entry.verificationStatus),
                      title: Text(
                        entry.profileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${entry.browserLabel} · ${entry.trigger.label} '
                        '(Sessiya #${entry.sessionNumber})',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        _formatTime(entry.appliedAt.toLocal()),
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
    ];
  }

  static String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

class _ActiveProfileCard extends StatelessWidget {
  const _ActiveProfileCard({
    required this.activeProfile,
    required this.effectiveUserAgent,
    required this.isRandom,
    required this.sessionGeneration,
  });

  final DeviceProfile? activeProfile;
  final String? effectiveUserAgent;
  final bool isRandom;
  final int sessionGeneration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(BrowserTheme.dialogRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeroShape(
              icon: isRandom ? Icons.shuffle_rounded : Icons.smartphone_rounded,
              shape: MaterialShape.cookie9,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isRandom ? 'Faol profil · tasodifiy' : 'Faol profil',
                  key: const ValueKey<String>('active_profile_label'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                Text(
                  'Sessiya #$sessionGeneration',
                  key: const ValueKey<String>('active_session_generation'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              activeProfile?.summary ?? 'Standart (Native GeckoView)',
              key: const ValueKey<String>('active_profile_name'),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
            if (activeProfile != null) ...[
              const SizedBox(height: 6),
              _VerificationBadge(status: activeProfile!.verificationStatus),
            ],
            if (effectiveUserAgent != null) ...[
              const SizedBox(height: 10),
              Text(
                'Dvigatel yuborayotgan User-Agent',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                effectiveUserAgent!,
                key: const ValueKey<String>('effective_ua_text'),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SecondaryAction extends StatelessWidget {
  const _SecondaryAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size.fromHeight(56)),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class _CatalogProfileTile extends StatelessWidget {
  const _CatalogProfileTile({
    required this.profile,
    required this.isSelected,
    required this.busy,
    required this.onTap,
    required this.onPreview,
  });

  final DeviceProfile profile;
  final bool isSelected;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      key: ValueKey<String>('catalog_profile_${profile.id}'),
      leading: Icon(
        isSelected
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        color: isSelected ? scheme.primary : scheme.outline,
      ),
      title: Text(
        '${profile.fullDeviceName} (${profile.deviceModel})',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${profile.osLabel} · ${profile.browserLabel}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          _VerificationBadge(status: profile.verificationStatus),
        ],
      ),
      trailing: IconButton(
        key: ValueKey<String>('preview_profile_${profile.id}'),
        tooltip: 'Tafsilotlar',
        icon: const Icon(Icons.info_outline_rounded),
        onPressed: onPreview,
      ),
      onTap: busy ? null : onTap,
    );
  }
}

class _VerificationBadge extends StatelessWidget {
  const _VerificationBadge({required this.status});

  final ProfileVerificationStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg, icon) = switch (status) {
      ProfileVerificationStatus.verified => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        Icons.verified_rounded,
      ),
      ProfileVerificationStatus.unsupported => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
        Icons.warning_amber_rounded,
      ),
      ProfileVerificationStatus.incompatible => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        Icons.block_rounded,
      ),
      ProfileVerificationStatus.untested => (
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
        Icons.help_outline_rounded,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
            Text(
              status.badgeLabel,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: fg, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

  final ProfileVerificationStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (status) {
      ProfileVerificationStatus.verified => scheme.primary,
      ProfileVerificationStatus.unsupported => scheme.tertiary,
      ProfileVerificationStatus.incompatible => scheme.error,
      ProfileVerificationStatus.untested => scheme.outline,
    };
    return Icon(Icons.circle, size: 12, color: color);
  }
}

class _ProfilePreviewSheet extends StatelessWidget {
  const _ProfilePreviewSheet({
    required this.profile,
    required this.onApply,
    required this.onCopyUa,
  });

  final DeviceProfile profile;
  final VoidCallback onApply;
  final VoidCallback onCopyUa;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, controller) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              children: [
                Row(
                  children: [
                    const HeroShape(icon: Icons.smartphone_rounded),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.fullDeviceName,
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          _VerificationBadge(
                            status: profile.verificationStatus,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (profile.verificationReason != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    profile.verificationReason!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SettingsGroup(
                  children: [
                    _SpecRow('Ishlab chiqaruvchi', profile.manufacturer),
                    _SpecRow('Model kodi', profile.deviceModel),
                    _SpecRow('OS', profile.osLabel),
                    _SpecRow(
                      'Brauzer / Dvigatel',
                      '${profile.browserLabel} (${profile.browserEngine.label})',
                    ),
                    _SpecRow(
                      'Ekran / Viewport',
                      '${profile.screenResolution.physicalLabel} px '
                          '(CSS ${profile.screenResolution.viewportLabel})',
                    ),
                    _SpecRow('DPR', '${profile.dpr}x'),
                    _SpecRow(
                      'Sensor (Touch)',
                      profile.touchCapabilities.hasTouch
                          ? '${profile.touchCapabilities.formFactor.label}, '
                                '${profile.touchCapabilities.maxTouchPoints} nuqta'
                          : 'Yo‘q',
                    ),
                    _SpecRow(
                      'Apparat (CPU/RAM)',
                      '${profile.hardwareCapabilities.cpuCores} yadro · '
                          '${profile.hardwareCapabilities.memoryGb} GB RAM',
                    ),
                    _SpecRow(
                      'GPU',
                      '${profile.hardwareCapabilities.gpuVendor} · '
                          '${profile.hardwareCapabilities.gpuRenderer}',
                    ),
                    _SpecRow('Manba', profile.profileSource),
                  ],
                ),
                const SettingsSectionHeader('User-Agent'),
                SelectableText(
                  profile.userAgent,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: ExpressiveButtonGroup(
              children: [
                _SecondaryAction(
                  icon: Icons.content_copy_rounded,
                  label: 'UA nusxalash',
                  onPressed: onCopyUa,
                ),
                FilledButton.icon(
                  key: const ValueKey<String>('preview_apply_btn'),
                  style: const ButtonStyle(
                    minimumSize: WidgetStatePropertyAll(Size.fromHeight(56)),
                  ),
                  onPressed: onApply,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Qo‘llash'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
