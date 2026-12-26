import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mini_browser/domain/enums/device_profile_enums.dart';
import 'package:mini_browser/domain/models/device_profile.dart';
import 'package:mini_browser/domain/services/user_agent_generator.dart';
import 'package:mini_browser/ui/core/theme/browser_theme.dart';
import 'package:mini_browser/ui/core/widgets/settings_group.dart';
import 'package:mini_browser/ui/features/browser/view_models/browser_view_model.dart';

/// Settings → Device Profile: composes an Android Chrome `User-Agent` from a
/// device model, Android version, and Chrome version (or a custom string),
/// previews it, and applies or saves it through [BrowserViewModel].
class DeviceProfileScreen extends StatefulWidget {
  const DeviceProfileScreen({super.key, required this.viewModel});

  final BrowserViewModel viewModel;

  @override
  State<DeviceProfileScreen> createState() => _DeviceProfileScreenState();
}

class _DeviceProfileScreenState extends State<DeviceProfileScreen> {
  final TextEditingController _chromeController = TextEditingController();
  final TextEditingController _customController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();

  late AndroidDevice _device;
  late AndroidOsVersion _androidVersion;
  int _presetChromeMajor = ChromeMilestones.presets.last;
  bool _manualChrome = false;
  bool _useCustom = false;
  bool _busy = false;
  String? _effectiveUserAgent;

  BrowserViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _loadIntoForm(
      _viewModel.activeDeviceProfile ?? DeviceProfile.initialDraft,
    );
    unawaited(_refreshEffectiveUserAgent());
  }

  @override
  void dispose() {
    _chromeController.dispose();
    _customController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _loadIntoForm(DeviceProfile profile) {
    _device = profile.device;
    _androidVersion = profile.androidVersion;
    _manualChrome = !ChromeMilestones.presets.contains(profile.chromeMajor);
    if (_manualChrome) {
      _chromeController.text = '${profile.chromeMajor}';
    } else {
      _presetChromeMajor = profile.chromeMajor;
      _chromeController.clear();
    }
    _useCustom = profile.hasCustomUserAgent;
    _customController.text = profile.customUserAgent ?? '';
    _nameController.text = profile.name;
  }

  /// Selected Chrome major, or `null` while the manual field is not valid.
  int? get _chromeMajor => _manualChrome
      ? ChromeMilestones.parseMajor(_chromeController.text)
      : _presetChromeMajor;

  String? get _chromeError {
    if (!_manualChrome || _chromeController.text.trim().isEmpty) return null;
    if (_chromeMajor != null) return null;
    return '${ChromeMilestones.minMajor}–${ChromeMilestones.maxMajor} '
        'oralig‘idagi asosiy versiyani kiriting (masalan, 131)';
  }

  String? get _customError {
    if (!_useCustom || _customController.text.trim().isEmpty) return null;
    return AndroidChromeUserAgent.validateCustom(_customController.text);
  }

  /// UA that would be applied on save, or `null` while the form is invalid.
  String? get _previewUserAgent {
    if (_useCustom) {
      final custom = _customController.text;
      return AndroidChromeUserAgent.validateCustom(custom) == null
          ? AndroidChromeUserAgent.normalizeCustom(custom)
          : null;
    }
    final chromeMajor = _chromeMajor;
    if (chromeMajor == null) return null;
    return AndroidChromeUserAgent.build(
      modelCode: _device.modelCode,
      androidRelease: _androidVersion.release,
      chromeMajor: chromeMajor,
    );
  }

  Future<void> _refreshEffectiveUserAgent() async {
    final userAgent = await _viewModel.readEffectiveUserAgent();
    if (!mounted) return;
    setState(() => _effectiveUserAgent = userAgent);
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

  Future<void> _saveProfile() async {
    final userAgent = _previewUserAgent;
    if (userAgent == null) return;

    final draft = DeviceProfile(
      id: '',
      name: _nameController.text.trim(),
      device: _device,
      androidVersion: _androidVersion,
      chromeMajor: _chromeMajor ?? _presetChromeMajor,
      customUserAgent: _useCustom ? userAgent : null,
    );
    // Saving the same profile twice updates the entry instead of duplicating.
    final duplicate = _viewModel.savedDeviceProfiles.where(
      (saved) =>
          saved.userAgent == draft.userAgent &&
          saved.displayName == draft.displayName,
    );
    final profile = draft.copyWith(
      id: duplicate.isNotEmpty
          ? duplicate.first.id
          : 'dp-${DateTime.now().microsecondsSinceEpoch}',
    );

    await _runAction(
      () => _viewModel.applyDeviceProfile(profile, saveToLibrary: true),
      'Profil saqlandi va qo‘llandi',
    );
  }

  Future<void> _resetToDefault() async {
    setState(() => _loadIntoForm(DeviceProfile.initialDraft));
    await _runAction(
      _viewModel.resetDeviceProfile,
      'Standart User-Agent tiklandi',
    );
  }

  Future<void> _applySavedProfile(DeviceProfile profile) async {
    setState(() => _loadIntoForm(profile));
    await _runAction(
      () => _viewModel.applyDeviceProfile(profile),
      '“${profile.displayName}” profili qo‘llandi',
    );
  }

  Future<void> _setRandomMode(bool enabled) async {
    await _runAction(
      () => _viewModel.setRandomDeviceProfile(enabled),
      enabled
          ? 'Tasodifiy profil yoqildi'
          : 'Tasodifiy profil o‘chirildi',
    );
  }

  Future<void> _copyPreview(String userAgent) async {
    await Clipboard.setData(ClipboardData(text: userAgent));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('User-Agent nusxalandi')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final background = BrowserTheme.groupedBackground(
      Theme.of(context).colorScheme,
    );
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        title: const Text('Qurilma profili'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            if (!_viewModel.supportsDeviceProfiles) {
              return const _UnsupportedPlatformNotice();
            }
            return _buildForm(context);
          },
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final previewUserAgent = _previewUserAgent;
    final activeProfile = _viewModel.activeDeviceProfile;
    final savedProfiles = _viewModel.savedDeviceProfiles;
    final randomMode = _viewModel.randomDeviceProfileEnabled;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _ActiveProfileCard(
          activeProfile: activeProfile,
          effectiveUserAgent: _effectiveUserAgent,
          isRandom: randomMode,
        ),
        const SizedBox(height: 12),
        SettingsGroup(
          children: [
            SwitchListTile(
              key: const ValueKey<String>('random_profile_switch'),
              secondary: const Icon(Icons.shuffle),
              title: const Text('Tasodifiy profil'),
              subtitle: const Text(
                'Saytga har kirganda yangi tasodifiy qurilma tanlanadi',
              ),
              value: randomMode,
              onChanged:
                  _busy ? null : (value) => unawaited(_setRandomMode(value)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        IgnorePointer(
          ignoring: _useCustom,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: _useCustom ? 0.4 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SectionTitle('Qurilma modeli'),
                DropdownMenu<AndroidDevice>(
                  key: const ValueKey<String>('device_model_menu'),
                  initialSelection: _device,
                  expandedInsets: EdgeInsets.zero,
                  leadingIcon: const Icon(Icons.smartphone),
                  dropdownMenuEntries: [
                    for (final device in AndroidDevice.values)
                      DropdownMenuEntry<AndroidDevice>(
                        value: device,
                        label: device.displayName,
                        trailingIcon: Text(
                          device.modelCode,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                  onSelected: (device) {
                    if (device != null) setState(() => _device = device);
                  },
                ),
                const SizedBox(height: 20),
                const _SectionTitle('Android versiyasi'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final version in AndroidOsVersion.values)
                      ChoiceChip(
                        key: ValueKey<String>('android_${version.release}'),
                        label: Text(version.label),
                        selected: _androidVersion == version,
                        onSelected: (_) =>
                            setState(() => _androidVersion = version),
                      ),
                  ],
                ),
                if (_androidVersion.release < _device.launchAndroid) ...[
                  const SizedBox(height: 8),
                  _HintText(
                    '${_device.displayName} Android '
                    '${_device.launchAndroid} bilan chiqarilgan — tanlangan '
                    'versiya real qurilmada uchramaydi.',
                    color: theme.colorScheme.error,
                  ),
                ],
                const SizedBox(height: 20),
                const _SectionTitle('Chrome versiyasi'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final major in ChromeMilestones.presets)
                      ChoiceChip(
                        key: ValueKey<String>('chrome_$major'),
                        label: Text('Chrome $major'),
                        selected: !_manualChrome && _presetChromeMajor == major,
                        onSelected: (_) => setState(() {
                          _manualChrome = false;
                          _presetChromeMajor = major;
                        }),
                      ),
                    ChoiceChip(
                      key: const ValueKey<String>('chrome_manual'),
                      label: const Text('Boshqa…'),
                      selected: _manualChrome,
                      onSelected: (_) => setState(() => _manualChrome = true),
                    ),
                  ],
                ),
                if (_manualChrome) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey<String>('chrome_manual_input'),
                    controller: _chromeController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      LengthLimitingTextInputFormatter(9),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Chrome asosiy versiyasi',
                      hintText: '131',
                      helperText: 'Faqat haqiqatda chiqarilgan versiyani '
                          'kiriting — ilova uni tekshirmaydi',
                      helperMaxLines: 2,
                      errorText: _chromeError,
                      errorMaxLines: 2,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('User-Agent ko‘rinishi'),
        _UserAgentPreview(
          userAgent: previewUserAgent,
          isCustom: _useCustom,
          onCopy: previewUserAgent == null
              ? null
              : () => unawaited(_copyPreview(previewUserAgent)),
        ),
        const SizedBox(height: 12),
        SettingsGroup(
          children: [
            SwitchListTile(
              key: const ValueKey<String>('custom_ua_switch'),
              title: const Text('Maxsus User-Agent'),
              subtitle: const Text(
                'Generatsiya o‘rniga qo‘lda kiritilgan satr',
              ),
              value: _useCustom,
              onChanged: (value) => setState(() => _useCustom = value),
            ),
          ],
        ),
        if (_useCustom) ...[
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey<String>('custom_ua_input'),
            controller: _customController,
            minLines: 2,
            maxLines: 4,
            maxLength: AndroidChromeUserAgent.maxCustomLength,
            keyboardType: TextInputType.visiblePassword,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'User-Agent satri',
              hintText: 'Mozilla/5.0 (Linux; Android 15; SM-S928B) …',
              errorText: _customError,
              errorMaxLines: 2,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey<String>('profile_name_input'),
          controller: _nameController,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Profil nomi (ixtiyoriy)',
            counterText: '',
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const ValueKey<String>('save_profile_btn'),
          onPressed: _busy || previewUserAgent == null
              ? null
              : () => unawaited(_saveProfile()),
          icon: const Icon(Icons.save_outlined),
          label: const Text('Profilni saqlash'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey<String>('reset_profile_btn'),
          onPressed: _busy || (activeProfile == null && !randomMode)
              ? null
              : () => unawaited(_resetToDefault()),
          icon: const Icon(Icons.restart_alt),
          label: const Text('Standartga qaytarish'),
        ),
        if (savedProfiles.isNotEmpty) ...[
          const SizedBox(height: 28),
          const _SectionTitle('Saqlangan profillar'),
          SettingsGroup(
            children: [
              for (final profile in savedProfiles)
                ListTile(
                  key: ValueKey<String>('saved_profile_${profile.id}'),
                  leading: Icon(
                    !randomMode && profile == activeProfile
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: !randomMode && profile == activeProfile
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline,
                  ),
                  title: Text(
                    profile.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    profile.userAgent,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    tooltip: 'Profilni o‘chirish',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => unawaited(
                      _viewModel.deleteSavedDeviceProfile(profile.id),
                    ),
                  ),
                  onTap: _busy
                      ? null
                      : () => unawaited(_applySavedProfile(profile)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        _HintText(
          'Profil User-Agent sarlavhasi va navigator.userAgent qiymatini, '
          'generatsiya qilingan profillarda esa Client Hints’ni ham '
          '(Sec-CH-UA*, navigator.userAgentData) o‘zgartiradi; maxsus '
          'User-Agent’da Client Hints WebView’nikicha qoladi. '
          'X-Requested-With sarlavhasi, ekran o‘lchami, navigator.platform, '
          'WebGL va boshqa brauzer API’lari haqiqiy qurilma hamda Android '
          'System WebView’ni ko‘rsatishda davom etadi — bu qurilma '
          'emulyatsiyasi emas. Ochiq sahifalar yangi profil bilan qayta '
          'yuklanadi.\n\n'
          'Tasodifiy rejimda profil har bir kirishda almashadi: manzil '
          'satri, xatcho‘p, tarix yoki qayta yuklash orqali. Sahifa ichidagi '
          'havolalar o‘sha tashrif profilida ochiladi. Profilni saqlash yoki '
          'standartga qaytarish tasodifiy rejimni o‘chiradi. Cookie’lar va '
          'IP manzil o‘zgarmaydi.',
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _HintText extends StatelessWidget {
  const _HintText(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
    );
  }
}

/// Shows which profile is applied and the UA read back from the live engine.
class _ActiveProfileCard extends StatelessWidget {
  const _ActiveProfileCard({
    required this.activeProfile,
    required this.effectiveUserAgent,
    required this.isRandom,
  });

  final DeviceProfile? activeProfile;
  final String? effectiveUserAgent;
  final bool isRandom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(BrowserTheme.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isRandom ? 'Faol profil · tasodifiy' : 'Faol profil',
              key: const ValueKey<String>('active_profile_label'),
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              activeProfile?.displayName ?? 'Standart (WebView User-Agent)',
              key: const ValueKey<String>('active_profile_name'),
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
            if (effectiveUserAgent != null) ...[
              const SizedBox(height: 10),
              Text(
                'WebView hozir yuborayotgan User-Agent',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                effectiveUserAgent!,
                key: const ValueKey<String>('effective_ua_text'),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  color: scheme.onSecondaryContainer,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _UserAgentPreview extends StatelessWidget {
  const _UserAgentPreview({
    required this.userAgent,
    required this.isCustom,
    required this.onCopy,
  });

  final String? userAgent;
  final bool isCustom;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final placeholder = isCustom
        ? 'Maxsus User-Agent satrini kiriting'
        : 'Chrome versiyasini to‘g‘ri kiriting';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: BrowserTheme.groupedCard(scheme),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SelectableText(
                  userAgent ?? placeholder,
                  key: const ValueKey<String>('ua_preview_text'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: userAgent == null
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Nusxalash',
              icon: const Icon(Icons.content_copy, size: 20),
              onPressed: onCopy,
            ),
          ],
        ),
      ),
    );
  }
}

class _UnsupportedPlatformNotice extends StatelessWidget {
  const _UnsupportedPlatformNotice();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'Qurilma profillari faqat Android platformasida ishlaydi.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
