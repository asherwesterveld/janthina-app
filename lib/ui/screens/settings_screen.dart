import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/app_settings.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/url_utils.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import 'logs_screen.dart';
import 'media_requests_screen.dart';

const String _kPluginRepoUrl = 'https://janthina.app/plugin-manifest.json';
const String _kWebsiteUrl = 'https://janthina.app';
const String _kGitHubUrl = 'https://github.com/asherwesterveld/janthina-app';
const String _kGitHubIssuesUrl =
    'https://github.com/asherwesterveld/janthina-app/issues';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _syncing = false;
  late final Future<PackageInfo> _packageInfoFuture =
      PackageInfo.fromPlatform();

  Future<void> _syncNow() async {
    final liquidGlass = readLiquidGlassUi(ref);
    if (ref.read(settingsProvider).offlineMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        buildLiquidGlassSnackBar(
          context,
          liquidGlass: liquidGlass,
          message: l10nOf(context).offlineModeActionBlocked,
        ),
      );
      return;
    }
    setState(() => _syncing = true);
    try {
      final db = ref.read(libraryDbProvider);
      await db.clearAll();
      if (!mounted) return;
      await ref.read(libraryRepositoryProvider).warmSync();
      if (!mounted) return;
      ref.invalidate(homeFeedProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        buildLiquidGlassSnackBar(
          context,
          liquidGlass: liquidGlass,
          message: l10nOf(context).settingsLibraryCacheSynced,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          buildLiquidGlassSnackBar(
            context,
            liquidGlass: liquidGlass,
            message: l10nOf(context).settingsSyncFailed('$e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _open(Widget page) {
    unawaited(
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final settings = ref.watch(settingsProvider);
    final liquidGlass = settings.liquidGlassUi;
    final caps = ref.watch(pluginCapabilitiesProvider).value;
    final downloads = ref.watch(downloadsProvider);
    final podcastCount = ref.watch(podcastsProvider).length;
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final isAdSkipSupported =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final mediaLabels = <String>[
      if (settings.showMusic) l10n.commonMusic,
      if (settings.showAudiobooks) l10n.commonBooks,
      if (settings.showPodcasts) l10n.commonPodcasts,
    ];
    final privacySummary =
        settings.enableExternalLyrics && settings.enableExternalDiscovery
        ? l10n.settingsPrivacyBoth
        : (!settings.enableExternalLyrics && !settings.enableExternalDiscovery)
        ? l10n.settingsPrivacySelfHosted
        : settings.enableExternalLyrics
        ? l10n.settingsPrivacyLyricsOnly
        : l10n.settingsPrivacyDiscoveryOnly;

    final cacheTile = ListTile(
      leading: _syncing
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.sync_rounded),
      title: Text(l10n.settingsRefreshSqliteCache),
      subtitle: Text(l10n.settingsRefreshSqliteCacheSubtitle),
      onTap: _syncing ? null : _syncNow,
    );

    final aboutTiles = <Widget>[
      ListTile(
        leading: const Icon(Icons.info_outline_rounded),
        title: Text(l10n.appTitle),
        subtitle: Text(l10n.settingsAboutSubtitle),
        trailing: FutureBuilder<PackageInfo>(
          future: _packageInfoFuture,
          builder: (context, snap) {
            final info = snap.data;
            if (info == null) return const SizedBox.shrink();
            final label = info.buildNumber.isNotEmpty
                ? 'v${info.version} (${info.buildNumber})'
                : 'v${info.version}';
            return Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            );
          },
        ),
        onTap: () => unawaited(safeLaunchUrl(_kWebsiteUrl, context: context)),
      ),
      ListTile(
        leading: const Icon(Icons.copy_rounded),
        title: Text(l10n.settingsCopyPluginRepoUrl),
        subtitle: const Text(_kPluginRepoUrl),
        onTap: () {
          unawaited(
            Clipboard.setData(const ClipboardData(text: _kPluginRepoUrl)),
          );
          ScaffoldMessenger.of(context).showSnackBar(
            buildLiquidGlassSnackBar(
              context,
              liquidGlass: liquidGlass,
              message: l10n.settingsPluginRepoCopied,
            ),
          );
        },
      ),
      ListTile(
        leading: const Icon(Icons.code_rounded),
        title: Text(l10n.settingsSourceCodeGitHub),
        subtitle: const Text('github.com/asherwesterveld/janthina-app'),
        onTap: () => unawaited(safeLaunchUrl(_kGitHubUrl, context: context)),
      ),
      ListTile(
        leading: const Icon(Icons.bug_report_outlined),
        title: Text(l10n.settingsReportIssue),
        subtitle: Text(l10n.settingsOpenGitHubIssues),
        onTap: () =>
            unawaited(safeLaunchUrl(_kGitHubIssuesUrl, context: context)),
      ),
      ListTile(
        leading: const Icon(Icons.article_outlined),
        title: Text(l10n.logsTitle),
        subtitle: Text(l10n.settingsAppLogsSubtitle),
        onTap: () => _open(const LogsScreen()),
      ),
    ];

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.accountSettings),
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top + 8 : 0,
            bottom: 160 + MediaQuery.paddingOf(bodyContext).bottom,
          ),
          children: [
            _SettingsHubTile(
            liquidGlass: liquidGlass,
            icon: Icons.palette_outlined,
            title: l10n.settingsAppearance,
            subtitle:
                '${settings.themeMode.label}${(isAndroid && settings.useMaterialYou) ? l10n.settingsMaterialYouSuffix : l10n.settingsBrandThemeSuffix}',
            badge: l10n.settingsBadgeThisDevice,
            onTap: () => _open(const _AppearanceSettingsPage()),
          ),
          _SettingsHubTile(
            liquidGlass: liquidGlass,
            icon: Icons.library_music_outlined,
            title: l10n.settingsContentLibraries,
            subtitle: mediaLabels.join(' • '),
            badge: l10n.settingsBadgeSynced,
            onTap: () => _open(const _ContentSettingsPage()),
          ),
          _SettingsHubTile(
            liquidGlass: liquidGlass,
            icon: Icons.graphic_eq_rounded,
            title: l10n.settingsAudioStreaming,
            subtitle: l10n.settingsAudioSubtitle(
              settings.streamingQuality.label,
              settings.replayGainEnabled
                  ? l10n.settingsStateOn
                  : l10n.settingsStateOff,
            ),
            badge: l10n.settingsBadgeMixed,
            onTap: () => _open(const _AudioSettingsPage()),
          ),
          _SettingsHubTile(
            liquidGlass: liquidGlass,
            icon: Icons.download_for_offline_outlined,
            title: l10n.settingsDownloadsOffline,
            subtitle: l10n.settingsDownloadsSummary(
              settings.offlineMode ? l10n.settingsOfflineModePrefix : '',
              downloads.items.length,
              downloads.formattedTotalSize,
            ),
            badge: l10n.settingsBadgeThisDevice,
            onTap: () => _open(const _DownloadsSettingsPage()),
          ),
          _SettingsHubTile(
            liquidGlass: liquidGlass,
            icon: Icons.podcasts_rounded,
            title: l10n.settingsPodcastsAdSkipping,
            subtitle: !settings.showPodcasts
                ? l10n.settingsHiddenInContent
                : isAdSkipSupported
                ? l10n.settingsPodcastsSummaryAndroid(
                    podcastCount,
                    settings.smartAdSkipEnabled
                        ? l10n.settingsStateOn
                        : l10n.settingsStateOff,
                  )
                : l10n.settingsShowsCount(podcastCount),
            badge: l10n.settingsBadgeThisDevice,
            onTap: () => _open(const _PodcastsSettingsPage()),
          ),
          _SettingsHubTile(
            liquidGlass: liquidGlass,
            icon: Icons.shield_outlined,
            title: l10n.settingsPrivacyLookups,
            subtitle: privacySummary,
            badge: l10n.settingsBadgeSynced,
            onTap: () => _open(const _PrivacySettingsPage()),
          ),
          _SettingsHubTile(
            liquidGlass: liquidGlass,
            icon: Icons.extension_outlined,
            title: l10n.settingsCompanionPluginTitle,
            subtitle: caps != null
                ? l10n.settingsPluginConnected(caps.version)
                : l10n.settingsPluginNotDetected,
            badge: l10n.settingsBadgeSynced,
            onTap: () => _open(const _CompanionPluginSettingsPage()),
          ),
          if (!liquidGlass) const Divider(height: 24),
          const _SettingsSection('Notifications'),
          if (liquidGlass)
            LiquidGlassCard(
              enabled: true,
              enableBlur: false,
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    secondary: const Icon(Icons.new_releases_outlined),
                    title: const Text('New release alerts'),
                    subtitle: const Text(
                      'Notify when followed artists drop a new album or single',
                    ),
                    value: settings.notifyNewReleases,
                    onChanged: (v) => unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .update(settings.copyWith(notifyNewReleases: v)),
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile.adaptive(
                    secondary: const Icon(Icons.task_alt_rounded),
                    title: const Text('Completed request alerts'),
                    subtitle: const Text(
                      'Notify when a media request is added to your library',
                    ),
                    value: settings.notifyCompletedRequests,
                    onChanged: (v) => unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .update(
                            settings.copyWith(notifyCompletedRequests: v),
                          ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            SwitchListTile.adaptive(
              secondary: const Icon(Icons.new_releases_outlined),
              title: const Text('New release alerts'),
              subtitle: const Text(
                'Notify when followed artists drop a new album or single',
              ),
              value: settings.notifyNewReleases,
              onChanged: (v) => unawaited(
                ref
                    .read(settingsProvider.notifier)
                    .update(settings.copyWith(notifyNewReleases: v)),
              ),
            ),
            SwitchListTile.adaptive(
              secondary: const Icon(Icons.task_alt_rounded),
              title: const Text('Completed request alerts'),
              subtitle: const Text(
                'Notify when a media request is added to your library',
              ),
              value: settings.notifyCompletedRequests,
              onChanged: (v) => unawaited(
                ref
                    .read(settingsProvider.notifier)
                    .update(settings.copyWith(notifyCompletedRequests: v)),
              ),
            ),
          ],
          if (!liquidGlass) const Divider(height: 24),
          _SettingsSection(l10n.settingsSectionLibraryCache),
          if (liquidGlass)
            LiquidGlassCard(
              enabled: true,
              enableBlur: false,
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: cacheTile,
            )
          else
            cacheTile,
          if (!liquidGlass) const Divider(height: 24),
          _SettingsSection(l10n.settingsSectionAboutSupport),
          if (liquidGlass)
            LiquidGlassCard(
              enabled: true,
              enableBlur: false,
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < aboutTiles.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    aboutTiles[i],
                  ],
                ],
              ),
            )
          else
            ...aboutTiles,
        ],
        ),
      ),
    );
  }
}

class _SettingsHubTile extends StatelessWidget {
  const _SettingsHubTile({
    required this.liquidGlass,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.onTap,
  });

  final bool liquidGlass;
  final IconData icon;
  final String title;
  final String subtitle;
  final String badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isSynced = badge == l10nOf(context).settingsBadgeSynced;
    final badgePill = liquidGlass
        ? LiquidGlassSurface(
            variant: LiquidGlassVariant.clear,
            radius: 999,
            enableBlur: false,
            enableShadow: false,
            tintColor: isSynced ? scheme.primary : null,
            tintOpacity: isSynced ? 0.24 : null,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isSynced ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          )
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isSynced
                  ? scheme.primaryContainer.withValues(alpha: 0.7)
                  : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isSynced
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          );
    final tile = ListTile(
      leading: Icon(icon, color: scheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          badgePill,
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, size: 20),
        ],
      ),
      onTap: liquidGlass ? null : onTap,
    );
    if (!liquidGlass) return tile;
    return LiquidGlassCard(
      enabled: true,
      enableBlur: false,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: onTap,
      child: tile,
    );
  }
}

class _AppearanceSettingsPage extends ConsumerWidget {
  const _AppearanceSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final settings = ref.watch(settingsProvider);
    final liquidGlass = settings.liquidGlassUi;
    final notifier = ref.read(settingsProvider.notifier);

    final toggles = <Widget>[
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        SwitchListTile.adaptive(
          title: Text(l10n.settingsMaterialYouTitle),
          subtitle: Text(l10n.settingsMaterialYouSubtitle),
          secondary: const Icon(Icons.palette_outlined),
          value: settings.useMaterialYou,
          onChanged: (v) =>
              unawaited(notifier.update(settings.copyWith(useMaterialYou: v))),
        ),
      SwitchListTile.adaptive(
        title: Text(l10n.settingsLiquidGlassTitle),
        subtitle: Text(l10n.settingsLiquidGlassSubtitle),
        secondary: const Icon(Icons.blur_on_rounded),
        value: settings.liquidGlassUi,
        onChanged: (v) =>
            unawaited(notifier.update(settings.copyWith(liquidGlassUi: v))),
      ),
    ];

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.settingsAppearance),
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
            bottom: 120 + MediaQuery.paddingOf(bodyContext).bottom,
          ),
          children: [
            _SettingsSection(l10n.settingsThemeModeSection),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: LiquidGlassSegmentedControl<AppThemeMode>(
              enabled: liquidGlass,
              segments: [
                LiquidGlassSegment(
                  value: AppThemeMode.system,
                  icon: Icons.brightness_auto_rounded,
                  label: l10n.settingsThemeSystem,
                ),
                LiquidGlassSegment(
                  value: AppThemeMode.light,
                  icon: Icons.light_mode_rounded,
                  label: l10n.settingsThemeLight,
                ),
                LiquidGlassSegment(
                  value: AppThemeMode.dark,
                  icon: Icons.dark_mode_rounded,
                  label: l10n.settingsThemeDark,
                ),
              ],
              selected: settings.themeMode,
              onChanged: (mode) => unawaited(
                notifier.update(settings.copyWith(themeMode: mode)),
              ),
            ),
          ),
          if (liquidGlass)
            LiquidGlassCard(
              enabled: true,
              enableBlur: false,
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < toggles.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    toggles[i],
                  ],
                ],
              ),
            )
          else
            ...toggles,
          const _SettingsSection('Theme Color'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: _CustomColorRow(
              selectedColor: settings.customAccentColor,
              useMaterialYou: settings.useMaterialYou,
              liquidGlass: liquidGlass,
              onSelect: (colorValue) => unawaited(
                notifier.update(
                  colorValue == null
                      ? settings.copyWith(
                          clearCustomAccentColor: true,
                          useMaterialYou: false,
                        )
                      : settings.copyWith(
                          customAccentColor: colorValue,
                          useMaterialYou: false,
                        ),
                ),
              ),
            ),
          ),
          ExpansionTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text('Advanced colors'),
            subtitle: const Text(
              'Customize primary, secondary & background colors',
            ),
            children: [
              _AdvancedColorTile(
                label: 'Primary color',
                colorValue: settings.customAccentColor,
                fallbackColor: Theme.of(context).colorScheme.primary,
                liquidGlass: liquidGlass,
                onPick: (v) => unawaited(
                  notifier.update(
                    settings.copyWith(
                      customAccentColor: v,
                      useMaterialYou: false,
                    ),
                  ),
                ),
              ),
              _AdvancedColorTile(
                label: 'Secondary color',
                colorValue: settings.customSecondaryColor,
                fallbackColor: Theme.of(context).colorScheme.secondary,
                liquidGlass: liquidGlass,
                onPick: (v) => unawaited(
                  notifier.update(
                    settings.copyWith(
                      customSecondaryColor: v,
                      useMaterialYou: false,
                    ),
                  ),
                ),
              ),
              _AdvancedColorTile(
                label: 'Background / surface color',
                colorValue: settings.customSurfaceColor,
                fallbackColor: Theme.of(context).colorScheme.surface,
                liquidGlass: liquidGlass,
                onPick: (v) => unawaited(
                  notifier.update(
                    settings.copyWith(
                      customSurfaceColor: v,
                      useMaterialYou: false,
                    ),
                  ),
                ),
              ),
              if (settings.customAccentColor != null ||
                  settings.customSecondaryColor != null ||
                  settings.customSurfaceColor != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => unawaited(
                        notifier.update(
                          settings.copyWith(
                            clearCustomAccentColor: true,
                            clearCustomSecondaryColor: true,
                            clearCustomSurfaceColor: true,
                          ),
                        ),
                      ),
                      child: const Text('Reset all colors'),
                    ),
                  ),
                ),
            ],
          ),
        ],
        ),
      ),
    );
  }
}

class _AdvancedColorTile extends StatelessWidget {
  const _AdvancedColorTile({
    required this.label,
    required this.colorValue,
    required this.fallbackColor,
    required this.liquidGlass,
    required this.onPick,
  });

  final String label;
  final int? colorValue;
  final Color fallbackColor;
  final bool liquidGlass;
  final ValueChanged<int> onPick;

  String _toHex(Color c) => (c.toARGB32() & 0xFFFFFF)
      .toRadixString(16)
      .padLeft(6, '0')
      .toUpperCase();

  @override
  Widget build(BuildContext context) {
    final effective = colorValue != null ? Color(colorValue!) : fallbackColor;
    final hex = _toHex(effective);
    return ListTile(
      leading: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: effective,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      title: Text(label),
      subtitle: Text('#$hex${colorValue == null ? ' (default)' : ''}'),
      trailing: const Icon(Icons.edit_outlined, size: 18),
      onTap: () async {
        final result = await showDialog<int>(
          context: context,
          builder: (_) => _CustomHexColorDialog(
            initialHex: hex,
            liquidGlass: liquidGlass,
          ),
        );
        if (result != null) onPick(result);
      },
    );
  }
}

class _CustomColorRow extends StatelessWidget {
  const _CustomColorRow({
    required this.selectedColor,
    required this.useMaterialYou,
    required this.liquidGlass,
    required this.onSelect,
  });

  final int? selectedColor;
  final bool useMaterialYou;
  final bool liquidGlass;
  final ValueChanged<int?> onSelect;

  static const _presets = <({String label, int? value, Color color})>[
    (label: 'Amethyst', value: null, color: Color(0xFF8A64CC)),
    (label: 'Ocean', value: 0xFF0086B8, color: Color(0xFF0086B8)),
    (label: 'Teal', value: 0xFF0D9488, color: Color(0xFF0D9488)),
    (label: 'Emerald', value: 0xFF10B981, color: Color(0xFF10B981)),
    (label: 'Amber', value: 0xFFD97706, color: Color(0xFFD97706)),
    (label: 'Rose', value: 0xFFE11D48, color: Color(0xFFE11D48)),
    (label: 'Indigo', value: 0xFF4F46E5, color: Color(0xFF4F46E5)),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPreset =
        selectedColor == null ||
        _presets.any((p) => p.value == selectedColor);

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final preset in _presets)
          Tooltip(
            message: preset.label,
            child: InkWell(
              onTap: () => onSelect(preset.value),
              customBorder: const CircleBorder(),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: preset.color,
                  border: Border.all(
                    color: (!useMaterialYou && selectedColor == preset.value)
                        ? scheme.onSurface
                        : AppTheme.transparent,
                    width: 2.5,
                  ),
                ),
                child: (!useMaterialYou && selectedColor == preset.value)
                    ? const Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
          ),
        Tooltip(
          message: 'Custom hex color',
          child: InkWell(
            onTap: () => _openHexPicker(context),
            customBorder: const CircleBorder(),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (!useMaterialYou && !isPreset && selectedColor != null)
                    ? Color(selectedColor!)
                    : scheme.surfaceContainerHigh,
                border: Border.all(
                  color: (!useMaterialYou && !isPreset)
                      ? scheme.onSurface
                      : scheme.outlineVariant,
                  width: (!useMaterialYou && !isPreset) ? 2.5 : 1,
                ),
              ),
              child: Icon(
                Icons.colorize_rounded,
                size: 18,
                color: (!useMaterialYou && !isPreset)
                    ? Colors.white
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openHexPicker(BuildContext context) async {
    final initial = selectedColor != null
        ? (selectedColor! & 0xFFFFFF)
              .toRadixString(16)
              .padLeft(6, '0')
              .toUpperCase()
        : '8A64CC';
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _CustomHexColorDialog(
        initialHex: initial,
        liquidGlass: liquidGlass,
      ),
    );
    if (result != null) onSelect(result);
  }
}

class _CustomHexColorDialog extends StatefulWidget {
  const _CustomHexColorDialog({
    required this.initialHex,
    required this.liquidGlass,
  });

  final String initialHex;
  final bool liquidGlass;

  @override
  State<_CustomHexColorDialog> createState() => _CustomHexColorDialogState();
}

class _CustomHexColorDialogState extends State<_CustomHexColorDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialHex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LiquidGlassDialog(
      enabled: widget.liquidGlass,
      title: const Text('Custom Theme Color'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 7,
        decoration: const InputDecoration(
          labelText: 'Hex color (e.g. 6F49B8)',
          prefixText: '#',
        ),
        textCapitalization: TextCapitalization.characters,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final cleaned = _controller.text.trim().replaceAll('#', '');
            if (cleaned.length != 6) return;
            final rgb = int.tryParse(cleaned, radix: 16);
            if (rgb == null) return;
            Navigator.pop(context, 0xFF000000 | rgb);
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _AudioSettingsPage extends ConsumerWidget {
  const _AudioSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final settings = ref.watch(settingsProvider);
    final liquidGlass = settings.liquidGlassUi;
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.settingsAudioStreaming),
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
            bottom: 120 + MediaQuery.paddingOf(bodyContext).bottom,
          ),
          children: [
          _SettingsSection(l10n.settingsSectionPlayback),
          ListTile(
            title: const Text('Wi-Fi / Unmetered Quality'),
            subtitle: Text(settings.streamingQuality.label),
            leading: const Icon(Icons.wifi_rounded),
            onTap: () => _pickQuality(
              context,
              title: 'Wi-Fi / Unmetered Quality',
              current: settings.streamingQuality,
              liquidGlass: liquidGlass,
              onPick: (q) =>
                  unawaited(notifier.update(settings.copyWith(streamingQuality: q))),
            ),
          ),
          ListTile(
            title: const Text('Mobile / Metered Quality'),
            subtitle: Text(settings.meteredStreamingQuality.label),
            leading: const Icon(Icons.signal_cellular_alt_rounded),
            onTap: () => _pickQuality(
              context,
              title: 'Mobile / Metered Quality',
              current: settings.meteredStreamingQuality,
              liquidGlass: liquidGlass,
              onPick: (q) => unawaited(
                notifier.update(settings.copyWith(meteredStreamingQuality: q)),
              ),
            ),
          ),
          SwitchListTile.adaptive(
            title: Text(l10n.settingsReplayGainTitle),
            subtitle: Text(l10n.settingsReplayGainSubtitle),
            secondary: const Icon(Icons.graphic_eq_rounded),
            value: settings.replayGainEnabled,
            onChanged: (v) => unawaited(
              notifier.update(settings.copyWith(replayGainEnabled: v)),
            ),
          ),
          ListTile(
            title: Text(l10n.settingsAutoRewindTitle),
            subtitle: Text(
              settings.autoRewindSeconds == 0
                  ? l10n.settingsAutoRewindOffSynced
                  : l10n.settingsAutoRewindSecondsSynced(
                      settings.autoRewindSeconds,
                    ),
            ),
            leading: const Icon(Icons.replay_5_rounded),
            onTap: () =>
                _pickAutoRewind(context, settings, notifier, liquidGlass),
          ),
        ],
        ),
      ),
    );
  }

  void _pickQuality(
    BuildContext context, {
    required String title,
    required StreamingQuality current,
    required bool liquidGlass,
    required ValueChanged<StreamingQuality> onPick,
  }) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        backgroundColor: liquidGlass ? AppTheme.transparent : null,
        elevation: liquidGlass ? 0 : null,
        builder: (ctx) => LiquidGlassSheetContainer(
          enabled: liquidGlass,
          child: SafeArea(
            top: false,
            bottom: !liquidGlass,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final q in StreamingQuality.values)
                  ListTile(
                    title: Text(q.label),
                    trailing: current == q
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onTap: () {
                      onPick(q);
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _pickAutoRewind(
    BuildContext context,
    AppSettings settings,
    SettingsNotifier notifier,
    bool liquidGlass,
  ) {
    const options = [0, 5, 10, 15];
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        backgroundColor: liquidGlass ? AppTheme.transparent : null,
        elevation: liquidGlass ? 0 : null,
        builder: (ctx) {
          final l10n = l10nOf(ctx);
          return LiquidGlassSheetContainer(
            enabled: liquidGlass,
            child: SafeArea(
              top: false,
              bottom: !liquidGlass,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(
                      l10n.settingsAutoRewindTitle,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  for (final secs in options)
                    ListTile(
                      title: Text(
                        secs == 0
                            ? l10n.commonOff
                            : l10n.settingsSecondsCount(secs),
                      ),
                      trailing: settings.autoRewindSeconds == secs
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () {
                        unawaited(
                          notifier.update(
                            settings.copyWith(autoRewindSeconds: secs),
                          ),
                        );
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DownloadsSettingsPage extends ConsumerWidget {
  const _DownloadsSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final settings = ref.watch(settingsProvider);
    final liquidGlass = settings.liquidGlassUi;
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.settingsDownloadsOffline),
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
            bottom: 120 + MediaQuery.paddingOf(bodyContext).bottom,
          ),
          children: [
            SwitchListTile.adaptive(
            title: Text(l10n.settingsOfflineModeTitle),
            subtitle: Text(l10n.settingsOfflineModeSubtitle),
            secondary: const Icon(Icons.cloud_off_rounded),
            value: settings.offlineMode,
            onChanged: (v) =>
                unawaited(notifier.update(settings.copyWith(offlineMode: v))),
          ),
          SwitchListTile.adaptive(
            title: const Text('Auto offline on metered network'),
            subtitle: const Text(
              'Automatically switch to Offline Mode when on mobile data or metered Wi-Fi',
            ),
            secondary: const Icon(Icons.data_saver_on_rounded),
            value: settings.autoOfflineOnMetered,
            onChanged: (v) => unawaited(
              notifier.update(settings.copyWith(autoOfflineOnMetered: v)),
            ),
          ),
          SwitchListTile.adaptive(
            title: Text(l10n.settingsSmartDownloadsTitle),
            subtitle: Text(l10n.settingsSmartDownloadsSubtitle),
            secondary: const Icon(Icons.auto_awesome_rounded),
            value: settings.smartDownloadsEnabled,
            onChanged: (v) async {
              await notifier.update(
                settings.copyWith(smartDownloadsEnabled: v),
              );
              if (v && context.mounted) {
                unawaited(
                  ref
                      .read(smartDownloadServiceProvider)
                      .run(
                        settings: ref.read(settingsProvider),
                        podcasts: ref.read(podcastsProvider),
                      ),
                );
              }
            },
          ),
          SwitchListTile.adaptive(
            title: Text(l10n.settingsAutoDownloadInboxTitle),
            subtitle: Text(l10n.settingsAutoDownloadInboxSubtitle),
            secondary: const Icon(Icons.podcasts_rounded),
            value: settings.autoDownloadPodcastInbox,
            onChanged: (v) async {
              await notifier.update(
                settings.copyWith(autoDownloadPodcastInbox: v),
              );
              if (v && context.mounted) {
                unawaited(
                  ref
                      .read(smartDownloadServiceProvider)
                      .run(
                        settings: ref.read(settingsProvider),
                        podcasts: ref.read(podcastsProvider),
                      ),
                );
              }
            },
          ),
          ValueListenableBuilder<bool>(
            valueListenable: ref
                .watch(smartDownloadServiceProvider)
                .runningNotifier,
            builder: (context, running, _) => ListTile(
              leading: running
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_for_offline_outlined),
              title: Text(l10n.settingsRunSmartDownloads),
              subtitle: Text(
                running
                    ? l10n.settingsRunSmartDownloadsRunning
                    : l10n.settingsRunSmartDownloadsIdle,
              ),
              onTap: running
                  ? null
                  : () async {
                      final smartSvc = ref.read(smartDownloadServiceProvider);
                      final currentSettings = ref.read(settingsProvider);
                      final count = await smartSvc.run(
                        settings: currentSettings,
                        podcasts: ref.read(podcastsProvider),
                      );
                      if (context.mounted) {
                        final cL10n = l10nOf(context);
                        final String message;
                        if (count > 0) {
                          message = cL10n.settingsSmartDownloadsCached(count);
                        } else if (smartSvc.lastRunHitCap &&
                            currentSettings.smartDownloadCapMb > 0) {
                          final capMb = currentSettings.smartDownloadCapMb;
                          final capLabel = capMb >= 1024
                              ? '${(capMb / 1024).toStringAsFixed(capMb % 1024 == 0 ? 0 : 1)} GB'
                              : '$capMb MB';
                          final usedLabel = ref
                              .read(downloadManagerProvider)
                              .state
                              .formattedTotalSize;
                          message = cL10n.settingsSmartDownloadsCapReached(
                            usedLabel,
                            capLabel,
                          );
                        } else {
                          message = cL10n.settingsSmartDownloadsUpToDate;
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          buildLiquidGlassSnackBar(
                            context,
                            liquidGlass: liquidGlass,
                            message: message,
                          ),
                        );
                      }
                    },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.storage_rounded),
            title: Text(l10n.settingsStorageCapTitle),
            subtitle: Text(
              settings.smartDownloadCapMb == 0
                  ? l10n.settingsStorageCapUnlimited
                  : l10n.settingsStorageCapUsed(
                      (settings.smartDownloadCapMb / 1024).toStringAsFixed(1),
                      ref.watch(
                        downloadsProvider.select((s) => s.formattedTotalSize),
                      ),
                    ),
            ),
            onTap: () =>
                _pickStorageCap(context, settings, notifier, liquidGlass),
          ),
          SwitchListTile.adaptive(
            title: const Text('Auto-remove played podcasts from inbox'),
            subtitle: const Text(
              'Remove from inbox and delete local download when finished',
            ),
            secondary: const Icon(Icons.auto_delete_outlined),
            value: settings.autoDeletePlayedPodcasts,
            onChanged: (v) => unawaited(
              notifier.update(settings.copyWith(autoDeletePlayedPodcasts: v)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(l10n.settingsClearAllDownloads),
            subtitle: Text(
              l10n.settingsClearAllDownloadsSubtitle(
                ref.watch(downloadsProvider.select((s) => s.items.length)),
                ref.watch(
                  downloadsProvider.select((s) => s.formattedTotalSize),
                ),
              ),
            ),
            onTap: () async {
              final dl = ref.read(downloadsProvider);
              if (dl.items.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  buildLiquidGlassSnackBar(
                    context,
                    liquidGlass: liquidGlass,
                    message: l10n.settingsNoDownloadsToClear,
                  ),
                );
                return;
              }
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) {
                  final dL10n = l10nOf(ctx);
                  return LiquidGlassDialog(
                    enabled: liquidGlass,
                    title: Text(dL10n.settingsClearDownloadsDialogTitle),
                    content: Text(
                      dL10n.settingsClearDownloadsDialogBody(
                        dl.items.length,
                        dl.formattedTotalSize,
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(dL10n.commonCancel),
                      ),
                      LiquidGlassButton(
                        enabled: liquidGlass,
                        onPressed: () => Navigator.pop(ctx, true),
                        label: Text(dL10n.commonClear),
                      ),
                    ],
                  );
                },
              );
              if (confirm != true) return;
              await ref.read(downloadManagerProvider).clearAll();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  buildLiquidGlassSnackBar(
                    context,
                    liquidGlass: liquidGlass,
                    message: l10nOf(context).settingsClearedDownloads,
                  ),
                );
              }
            },
          ),
        ],
        ),
      ),
    );
  }

  void _pickStorageCap(
    BuildContext context,
    AppSettings settings,
    SettingsNotifier notifier,
    bool liquidGlass,
  ) {
    const options = [1024, 2048, 5120, 10240, 0];
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        backgroundColor: liquidGlass ? AppTheme.transparent : null,
        elevation: liquidGlass ? 0 : null,
        builder: (ctx) {
          final l10n = l10nOf(ctx);
          return LiquidGlassSheetContainer(
            enabled: liquidGlass,
            child: SafeArea(
              top: false,
              bottom: !liquidGlass,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(
                      l10n.settingsStorageCapTitle,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  for (final mb in options)
                    ListTile(
                      title: Text(
                        mb == 0
                            ? l10n.settingsStorageCapUnlimited
                            : l10n.settingsStorageCapGb(mb ~/ 1024),
                      ),
                      trailing: settings.smartDownloadCapMb == mb
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () {
                        unawaited(
                          notifier.update(
                            settings.copyWith(smartDownloadCapMb: mb),
                          ),
                        );
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PodcastsSettingsPage extends ConsumerWidget {
  const _PodcastsSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final settings = ref.watch(settingsProvider);
    final liquidGlass = settings.liquidGlassUi;
    final notifier = ref.read(settingsProvider.notifier);
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final isAdSkipSupported = isAndroid || isIos;

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.settingsPodcastsAdSkipping),
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
            bottom: 120 + MediaQuery.paddingOf(bodyContext).bottom,
          ),
          children: [
            if (!isAdSkipSupported) ...[
            _SettingsSection(l10n.settingsSmartAdSkipSection),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: LiquidGlassCard(
                enabled: liquidGlass,
                enableBlur: false,
                radius: 14,
                fallbackColor: Theme.of(context).cardTheme.color,
                child: ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: Text(l10n.settingsAndroidOnlyTitle),
                  subtitle: Text(l10n.settingsAndroidOnlyBody),
                ),
              ),
            ),
          ] else ...[
            _SettingsSection(
              isIos
                  ? l10n.settingsSmartAdSkipSectionApple
                  : l10n.settingsSmartAdSkipSectionPixel,
            ),
            SwitchListTile.adaptive(
              title: Text(l10n.settingsSmartAdSkipSection),
              subtitle: Text(l10n.settingsSmartAdSkipSubtitle),
              secondary: const Icon(Icons.fast_forward_rounded),
              value: settings.smartAdSkipEnabled,
              onChanged: (v) => unawaited(
                notifier.update(settings.copyWith(smartAdSkipEnabled: v)),
              ),
            ),
            SwitchListTile.adaptive(
              title: Text(l10n.settingsAnalyzeChargingOnlyTitle),
              subtitle: Text(l10n.settingsAnalyzeChargingOnlySubtitle),
              secondary: const Icon(Icons.battery_charging_full_rounded),
              value: settings.adSkipChargingOnly,
              onChanged: (v) => unawaited(
                notifier.update(settings.copyWith(adSkipChargingOnly: v)),
              ),
            ),
            SwitchListTile.adaptive(
              title: const Text('Keep historical ad & transcript data'),
              subtitle: const Text(
                'Preserve transcripts & ad history even after episodes leave your inbox (for tuning & export)',
              ),
              secondary: const Icon(Icons.history_rounded),
              value: settings.retainAdHistory,
              onChanged: (v) => unawaited(
                notifier.update(settings.copyWith(retainAdHistory: v)),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.ios_share_rounded),
              title: const Text('Export Ad Analysis Data'),
              subtitle: const Text(
                'Share JSON of detected ads, false positives, false negatives & transcripts',
              ),
              onTap: () async {
                final adSkip = ref.read(adSkipServiceProvider);
                if (adSkip == null) return;
                try {
                  final json = await adSkip.exportAdDataJson(
                    includeFullTranscripts: settings.retainAdHistory,
                  );
                  final dir = await getTemporaryDirectory();
                  final now = DateTime.now();
                  final stamp =
                      '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
                  final file = File('${dir.path}/janthina_ad_data_$stamp.json');
                  await file.writeAsString(json);
                  await SharePlus.instance.share(
                    ShareParams(
                      files: [XFile(file.path)],
                      subject: 'Janthina Ad Analysis Data',
                    ),
                  );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      buildLiquidGlassSnackBar(
                        context,
                        liquidGlass: liquidGlass,
                        message: 'Export failed: $e',
                      ),
                    );
                  }
                }
              },
            ),
            FutureBuilder<String>(
              future:
                  ref.read(adSkipServiceProvider)?.checkAiCoreStatus() ??
                  Future.value('unavailable'),
              builder: (context, snap) {
                final status = snap.data ?? 'checking...';
                final isError = status.startsWith('error:');
                final label = isIos
                    ? switch (status) {
                        'available' => l10n.settingsAppleAiAvailable,
                        'downloadable' => l10n.settingsAppleAiDownloadable,
                        'checking...' => l10n.settingsAppleAiChecking,
                        _ when isError => status.substring('error:'.length),
                        _ => l10n.settingsAppleAiUnavailable,
                      }
                    : switch (status) {
                        'available' => l10n.settingsAiCoreAvailable,
                        'downloadable' => l10n.settingsAiCoreDownloadable,
                        'downloading' => l10n.settingsAiCoreDownloading,
                        'checking...' => l10n.settingsAiCoreChecking,
                        _ when isError => l10n.settingsAiCoreError(
                          status.substring('error:'.length),
                        ),
                        _ => l10n.settingsAiCoreUnavailable,
                      };
                return ListTile(
                  leading: const Icon(Icons.memory_rounded),
                  title: Text(
                    isIos
                        ? l10n.settingsAppleAiTitle
                        : l10n.settingsAiCoreTitle,
                  ),
                  subtitle: Text(label),
                  onTap: switch (status) {
                    'available' => () async {
                      final res =
                          await ref
                              .read(adSkipServiceProvider)
                              ?.testGeminiNano() ??
                          'error:Unavailable:Service missing';
                      if (context.mounted) {
                        final cL10n = l10nOf(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          buildLiquidGlassSnackBar(
                            context,
                            liquidGlass: liquidGlass,
                            message: res.startsWith('ok:')
                                ? cL10n.settingsAiCoreTestOk(res.substring(3))
                                : cL10n.settingsAiCoreTestFailed(res),
                          ),
                        );
                      }
                    },
                    'downloadable' => () async {
                      final ok =
                          await ref
                              .read(adSkipServiceProvider)
                              ?.downloadAiCoreModel() ??
                          false;
                      if (context.mounted) {
                        final cL10n = l10nOf(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          buildLiquidGlassSnackBar(
                            context,
                            liquidGlass: liquidGlass,
                            message: ok
                                ? cL10n.settingsAiCoreDownloaded
                                : cL10n.settingsAiCoreDownloadFailed,
                          ),
                        );
                      }
                    },
                    _ => null,
                  },
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(l10n.settingsResetAdDataTitle),
              subtitle: Text(l10n.settingsResetAdDataSubtitle),
              onTap: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) {
                    final dL10n = l10nOf(ctx);
                    return LiquidGlassDialog(
                      enabled: liquidGlass,
                      title: Text(dL10n.settingsResetAdDataDialogTitle),
                      content: Text(dL10n.settingsResetAdDataDialogBody),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(dL10n.commonCancel),
                        ),
                        LiquidGlassButton(
                          enabled: liquidGlass,
                          onPressed: () => Navigator.pop(ctx, true),
                          label: Text(dL10n.commonReset),
                        ),
                      ],
                    );
                  },
                );
                if (confirm == true) {
                  await ref.read(libraryDbProvider).clearAllAdSkipData();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      buildLiquidGlassSnackBar(
                        context,
                        liquidGlass: liquidGlass,
                        message: l10nOf(context).settingsResetAdDataCleared,
                      ),
                    );
                  }
                }
              },
            ),
          ],
          const Divider(height: 24),
          _SettingsSection(l10n.settingsOpmlSection),
          ListTile(
            leading: const Icon(Icons.copy_rounded),
            title: Text(l10n.settingsExportOpmlTitle),
            subtitle: Text(
              l10n.settingsExportOpmlSubtitle(
                ref.watch(podcastsProvider).length,
              ),
            ),
            onTap: () {
              final shows = ref.read(podcastsProvider);
              final xml = ref.read(podcastServiceProvider).exportOpml(shows);
              unawaited(Clipboard.setData(ClipboardData(text: xml)));
              ScaffoldMessenger.of(context).showSnackBar(
                buildLiquidGlassSnackBar(
                  context,
                  liquidGlass: liquidGlass,
                  message: l10n.settingsOpmlCopied,
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.paste_rounded),
            title: Text(l10n.settingsImportOpmlTitle),
            subtitle: Text(l10n.settingsImportOpmlSubtitle),
            onTap: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final text = data?.text ?? '';
              if (text.isEmpty) return;
              try {
                final urls = ref
                    .read(podcastServiceProvider)
                    .parseOpmlFeedUrls(text);
                for (final u in urls) {
                  if (!context.mounted) return;
                  await ref.read(podcastsProvider.notifier).subscribeByUrl(u);
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    buildLiquidGlassSnackBar(
                      context,
                      liquidGlass: liquidGlass,
                      message: l10nOf(context).settingsOpmlImported(urls.length),
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    buildLiquidGlassSnackBar(
                      context,
                      liquidGlass: liquidGlass,
                      message: l10nOf(context).settingsOpmlImportFailed('$e'),
                    ),
                  );
                }
              }
            },
          ),
        ],
        ),
      ),
    );
  }
}

class _CompanionPluginSettingsPage extends ConsumerStatefulWidget {
  const _CompanionPluginSettingsPage();

  @override
  ConsumerState<_CompanionPluginSettingsPage> createState() =>
      _CompanionPluginSettingsPageState();
}

class _CompanionPluginSettingsPageState
    extends ConsumerState<_CompanionPluginSettingsPage> {
  bool _syncingPlugin = false;

  Future<void> _editChristmasWindow(AppSettings settings) async {
    final l10n = l10nOf(context);
    final liquidGlass = readLiquidGlassUi(ref);
    final form = GlobalKey<FormState>();
    var start = '${settings.christmasStartMonth}/${settings.christmasStartDay}';
    var end = '${settings.christmasEndMonth}/${settings.christmasEndDay}';
    Widget field(String label, String initial, ValueChanged<String> change) =>
        TextFormField(
          initialValue: initial,
          decoration: InputDecoration(
            labelText: l10n.settingsMonthDayField(label),
          ),
          onChanged: change,
          validator: (value) {
            final match = RegExp(r'^(\d{1,2})/(\d{1,2})$')
                .firstMatch(value ?? '');
            if (match == null ||
                !AppSettings.validMonthDay(
                  int.parse(match[1]!),
                  int.parse(match[2]!),
                )) {
              return l10n.settingsInvalidMonthDay;
            }
            return null;
          },
        );
    final save = await showDialog<bool>(
      context: context,
      builder: (context) {
        final dL10n = l10nOf(context);
        return LiquidGlassDialog(
          enabled: liquidGlass,
          title: Text(dL10n.settingsChristmasWindowTitle),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(dL10n.settingsChristmasWindowNote),
                const SizedBox(height: 8),
                field(dL10n.settingsMonthDayStart, start, (v) => start = v),
                const SizedBox(height: 8),
                field(dL10n.settingsMonthDayEnd, end, (v) => end = v),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(dL10n.commonCancel),
            ),
            LiquidGlassButton(
              enabled: liquidGlass,
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(context, true);
              },
              label: Text(dL10n.commonSave),
            ),
          ],
        );
      },
    );
    if (!mounted || save != true) return;
    final first = start.split('/').map(int.parse).toList();
    final last = end.split('/').map(int.parse).toList();
    await ref
        .read(settingsProvider.notifier)
        .update(
          ref
              .read(settingsProvider)
              .copyWith(
                christmasStartMonth: first.first,
                christmasStartDay: first.last,
                christmasEndMonth: last.first,
                christmasEndDay: last.last,
              ),
        );
  }

  Future<void> _syncPluginNow() async {
    final liquidGlass = readLiquidGlassUi(ref);
    setState(() => _syncingPlugin = true);
    try {
      final plugin = ref.read(janthinaPluginClientProvider);
      final caps = await ref.refresh(pluginCapabilitiesProvider.future);
      if (!mounted) return;
      if (caps == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          buildLiquidGlassSnackBar(
            context,
            liquidGlass: liquidGlass,
            message: l10nOf(context).settingsPluginNotDetectedToast,
          ),
        );
        return;
      }
      if (caps.features.podcastSync) {
        await plugin.syncPodcasts();
        if (!mounted) return;
        await ref.read(podcastsProvider.notifier).reloadFromDb();
        if (!mounted) return;
        ref.invalidate(podcastInboxProvider);
      }
      if (caps.features.preferencesSync) {
        final merged = await plugin.syncPreferences(ref.read(settingsProvider));
        if (!mounted) return;
        if (merged != null) {
          ref.read(settingsProvider.notifier).applySynced(merged);
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          buildLiquidGlassSnackBar(
            context,
            liquidGlass: liquidGlass,
            message: l10nOf(context).settingsPluginSyncedToast,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          buildLiquidGlassSnackBar(
            context,
            liquidGlass: liquidGlass,
            message: l10nOf(context).settingsPluginSyncFailed('$e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncingPlugin = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final settings = ref.watch(settingsProvider);
    final liquidGlass = settings.liquidGlassUi;
    final notifier = ref.read(settingsProvider.notifier);
    final christmasActive = ref.watch(recommendationSeasonProvider).active;
    final caps = ref.watch(pluginCapabilitiesProvider).value;

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.settingsCompanionPageTitle),
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
            bottom: 120 + MediaQuery.paddingOf(bodyContext).bottom,
          ),
          children: [
            if (settings.showMusic) ...[
            _SettingsSection(l10n.settingsRecommendationsSection),
            ListTile(
              leading: const Icon(Icons.child_care_rounded),
              title: Text(l10n.settingsKidsQuotaTitle),
              subtitle: Text(
                l10n.settingsKidsQuotaSubtitle(settings.kidsSpeedDialQuota),
              ),
              trailing: DropdownButton<int>(
                value: settings.kidsSpeedDialQuota,
                underline: const SizedBox.shrink(),
                items: [
                  for (var i = 0; i <= 4; i++)
                    DropdownMenuItem(value: i, child: Text('$i')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    unawaited(
                      notifier.update(settings.copyWith(kidsSpeedDialQuota: v)),
                    );
                  }
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.ac_unit_rounded),
              title: Text(l10n.settingsChristmasWindowTitle),
              onTap: () => unawaited(_editChristmasWindow(settings)),
              subtitle: Text(
                '${settings.christmasStartMonth}/${settings.christmasStartDay} – ${settings.christmasEndMonth}/${settings.christmasEndDay}',
              ),
              trailing: Text(
                christmasActive ? l10n.commonActive : l10n.commonInactive,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: christmasActive
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const Divider(height: 24),
          ],
          _SettingsSection(l10n.settingsCompanionSection),
          ListTile(
            leading: Icon(
              caps != null ? Icons.extension_rounded : Icons.extension_outlined,
              color: caps != null
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            title: Text(
              caps != null
                  ? l10n.settingsPluginVersionConnected(caps.version)
                  : l10n.settingsPluginNotDetected,
            ),
            subtitle: Text(
              caps != null
                  ? (caps.features.activeLabels.isEmpty
                        ? l10n.accountConnected
                        : caps.features.activeLabels.join(' • '))
                  : l10n.settingsInstallPluginHint,
            ),
            trailing: LiquidGlassIconButton(
              enabled: liquidGlass,
              icon: Icons.refresh_rounded,
              tooltip: l10n.settingsRecheckPluginTooltip,
              onPressed: () => ref.invalidate(pluginCapabilitiesProvider),
            ),
          ),
          if (caps == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: LiquidGlassCard(
                enabled: liquidGlass,
                enableBlur: false,
                radius: 14,
                fallbackColor: Theme.of(context).cardTheme.color,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.settingsUnlockPluginTitle,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(l10n.settingsUnlockPluginBody),
                    const SizedBox(height: 12),
                    LiquidGlassButton(
                      enabled: liquidGlass,
                      style: LiquidGlassButtonStyle.tonal,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(l10n.settingsCopyPluginRepoButton),
                      onPressed: () {
                        unawaited(
                          Clipboard.setData(
                            const ClipboardData(text: _kPluginRepoUrl),
                          ),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          buildLiquidGlassSnackBar(
                            context,
                            liquidGlass: liquidGlass,
                            message: l10n.settingsPluginRepoCopied,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          if (caps != null) ...[
            ListTile(
              leading: _syncingPlugin
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_sync_rounded),
              title: Text(l10n.settingsSyncPodcastsPrefsNow),
              onTap: _syncingPlugin ? null : _syncPluginNow,
            ),
            if (caps.features.mediaRequests)
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(l10n.settingsMediaRequestsTile),
                subtitle: Text(l10n.settingsMediaRequestsSubtitle),
                onTap: () => unawaited(
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const MediaRequestsScreen(),
                    ),
                  ),
                ),
              ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: Text(l10n.settingsServerPluginSettingsTile),
              subtitle: Text(l10n.settingsServerPluginSettingsSubtitle),
              onTap: () => unawaited(
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const _PluginAdminConfigScreen(),
                  ),
                ),
              ),
            ),
          ],
        ],
        ),
      ),
    );
  }
}

class _ContentSettingsPage extends ConsumerWidget {
  const _ContentSettingsPage();

  void _toggle(
    BuildContext context,
    WidgetRef ref, {
    required bool nextValue,
    required int enabledCount,
    required AppSettings Function(AppSettings) updater,
  }) {
    if (!nextValue && enabledCount <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        buildLiquidGlassSnackBar(
          context,
          liquidGlass: readLiquidGlassUi(ref),
          message: l10nOf(context).settingsContentMinOneError,
        ),
      );
      return;
    }
    final cur = ref.read(settingsProvider);
    unawaited(ref.read(settingsProvider.notifier).update(updater(cur)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final settings = ref.watch(settingsProvider);
    final liquidGlass = settings.liquidGlassUi;
    final isConnected = ref.watch(authProvider) != null;
    final scheme = Theme.of(context).colorScheme;
    final enabledCount =
        (settings.showMusic ? 1 : 0) +
        (settings.showAudiobooks ? 1 : 0) +
        (settings.showPodcasts ? 1 : 0);

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.settingsContentLibraries),
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
            bottom: 120 + MediaQuery.paddingOf(bodyContext).bottom,
          ),
          children: [
            if (!isConnected)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: LiquidGlassCard(
                enabled: liquidGlass,
                enableBlur: false,
                radius: 14,
                fallbackColor: scheme.surfaceContainerHigh,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.dns_rounded, color: scheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.homeWelcomeBody,
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    LiquidGlassButton(
                      enabled: liquidGlass,
                      style: LiquidGlassButtonStyle.tonal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      onPressed: () {
                        ref.read(openLoginRequestProvider.notifier).request();
                      },
                      label: Text(l10n.loginConnect),
                    ),
                  ],
                ),
              ),
            ),
          _SettingsSection(l10n.settingsVisibleMediaTypes),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(l10n.settingsVisibleMediaTypesNote),
          ),
          SwitchListTile.adaptive(
            secondary: const Icon(Icons.music_note_rounded),
            title: Text(l10n.commonMusic),
            subtitle: Text(l10n.settingsMusicSubtitle),
            value: isConnected && settings.showMusic,
            onChanged: isConnected
                ? (v) => _toggle(
                    context,
                    ref,
                    nextValue: v,
                    enabledCount: enabledCount,
                    updater: (s) => s.copyWith(showMusic: v),
                  )
                : null,
          ),
          SwitchListTile.adaptive(
            secondary: const Icon(Icons.menu_book_rounded),
            title: Text(l10n.commonAudiobooks),
            subtitle: Text(l10n.settingsAudiobooksSubtitle),
            value: isConnected && settings.showAudiobooks,
            onChanged: isConnected
                ? (v) => _toggle(
                    context,
                    ref,
                    nextValue: v,
                    enabledCount: enabledCount,
                    updater: (s) => s.copyWith(showAudiobooks: v),
                  )
                : null,
          ),
          SwitchListTile.adaptive(
            secondary: const Icon(Icons.podcasts_rounded),
            title: Text(l10n.commonPodcasts),
            subtitle: Text(l10n.settingsPodcastsSubtitle),
            value: !isConnected || settings.showPodcasts,
            onChanged: isConnected
                ? (v) => _toggle(
                    context,
                    ref,
                    nextValue: v,
                    enabledCount: enabledCount,
                    updater: (s) => s.copyWith(showPodcasts: v),
                  )
                : null,
          ),
        ],
        ),
      ),
    );
  }
}

class _PrivacySettingsPage extends ConsumerWidget {
  const _PrivacySettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final settings = ref.watch(settingsProvider);
    final liquidGlass = settings.liquidGlassUi;
    final notifier = ref.read(settingsProvider.notifier);
    final allOff =
        !settings.enableExternalLyrics && !settings.enableExternalDiscovery;

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.settingsPrivacyLookups),
      ),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
            bottom: 120 + MediaQuery.paddingOf(bodyContext).bottom,
          ),
          children: [
            _SettingsSection(l10n.settingsZeroAnalytics),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: LiquidGlassCard(
              enabled: liquidGlass,
              enableBlur: false,
              radius: 14,
              fallbackColor: Theme.of(context).cardTheme.color,
              child: ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(l10n.settingsNoTrackingTitle),
                subtitle: Text(l10n.settingsNoTrackingBody),
              ),
            ),
          ),
          _SettingsSection(l10n.settingsThirdPartyLookups),
          SwitchListTile.adaptive(
            secondary: const Icon(Icons.lyrics_outlined),
            title: Text(l10n.settingsOnlineLyricsTitle),
            subtitle: Text(l10n.settingsOnlineLyricsSubtitle),
            value: settings.enableExternalLyrics,
            onChanged: (v) => unawaited(
              notifier.update(settings.copyWith(enableExternalLyrics: v)),
            ),
          ),
          SwitchListTile.adaptive(
            secondary: const Icon(Icons.explore_outlined),
            title: Text(l10n.settingsDiscoveryTitle),
            subtitle: Text(l10n.settingsDiscoverySubtitle),
            value: settings.enableExternalDiscovery,
            onChanged: (v) => unawaited(
              notifier.update(settings.copyWith(enableExternalDiscovery: v)),
            ),
          ),
          const Divider(height: 24),
          ListTile(
            leading: Icon(
              allOff ? Icons.restore_rounded : Icons.lock_outline_rounded,
            ),
            title: Text(
              allOff
                  ? l10n.settingsRestoreLookupsTitle
                  : l10n.settingsStrictSelfHostedTitle,
            ),
            subtitle: Text(
              allOff
                  ? l10n.settingsRestoreLookupsSubtitle
                  : l10n.settingsStrictSelfHostedSubtitle,
            ),
            onTap: () => unawaited(
              notifier.update(
                settings.copyWith(
                  enableExternalLyrics: allOff,
                  enableExternalDiscovery: allOff,
                ),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _PluginAdminConfigScreen extends ConsumerStatefulWidget {
  const _PluginAdminConfigScreen();

  @override
  ConsumerState<_PluginAdminConfigScreen> createState() =>
      _PluginAdminConfigScreenState();
}

class _PluginAdminConfigScreenState
    extends ConsumerState<_PluginAdminConfigScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool _enablePodcastSync = true;
  bool _enableSmartMixes = true;
  bool _enablePreferencesSync = true;
  bool _enableMediaRequests = true;
  final _audioMuseUrlCtrl = TextEditingController();
  final _christmasGenresCtrl = TextEditingController();
  final _kidsGenresCtrl = TextEditingController();
  final _soundtrackGenresCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _audioMuseUrlCtrl.dispose();
    _christmasGenresCtrl.dispose();
    _kidsGenresCtrl.dispose();
    _soundtrackGenresCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cfg = await ref.read(janthinaPluginClientProvider).getAdminConfig();
    if (!mounted) return;
    if (cfg == null) {
      setState(() {
        _loading = false;
        _error = l10nOf(context).settingsAdminAccessRequired;
      });
      return;
    }
    String joinList(dynamic raw) =>
        raw is List ? raw.whereType<String>().join(', ') : '';
    setState(() {
      _enablePodcastSync = (cfg['enablePodcastSync'] as bool?) ?? true;
      _enableSmartMixes = (cfg['enableSmartMixes'] as bool?) ?? true;
      _enablePreferencesSync = (cfg['enablePreferencesSync'] as bool?) ?? true;
      _enableMediaRequests = (cfg['enableMediaRequests'] as bool?) ?? true;
      _audioMuseUrlCtrl.text = (cfg['audioMuseBaseUrl'] as String?) ?? '';
      _christmasGenresCtrl.text = joinList(cfg['christmasGenres']);
      _kidsGenresCtrl.text = joinList(cfg['kidsGenres']);
      _soundtrackGenresCtrl.text = joinList(cfg['soundtrackGenres']);
      _loading = false;
    });
  }

  List<String> _splitCsv(String raw) =>
      raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  Future<void> _save() async {
    setState(() => _saving = true);
    final res = await ref.read(janthinaPluginClientProvider).updateAdminConfig({
      'enablePodcastSync': _enablePodcastSync,
      'enableSmartMixes': _enableSmartMixes,
      'enablePreferencesSync': _enablePreferencesSync,
      'enableMediaRequests': _enableMediaRequests,
      'audioMuseBaseUrl': _audioMuseUrlCtrl.text.trim(),
      'christmasGenres': _splitCsv(_christmasGenresCtrl.text),
      'kidsGenres': _splitCsv(_kidsGenresCtrl.text),
      'soundtrackGenres': _splitCsv(_soundtrackGenresCtrl.text),
    });
    if (!mounted) return;
    setState(() => _saving = false);
    ref.invalidate(pluginCapabilitiesProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      buildLiquidGlassSnackBar(
        context,
        liquidGlass: readLiquidGlassUi(ref),
        message: res != null
            ? l10nOf(context).settingsAdminSaved
            : l10nOf(context).settingsAdminSaveFailed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.settingsAdminTitle),
        actions: [
          if (!_loading && _error == null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: liquidGlass
                  ? LiquidGlassButton(
                      enabled: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      onPressed: _saving ? null : _save,
                      label: Text(_saving ? l10n.commonSaving : l10n.commonSave),
                    )
                  : TextButton(
                      onPressed: _saving ? null : _save,
                      child: Text(
                        _saving ? l10n.commonSaving : l10n.commonSave,
                      ),
                    ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center),
              ),
            )
          : Builder(
              builder: (bodyContext) => ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  (liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0) + 8,
                  16,
                  120 + MediaQuery.paddingOf(bodyContext).bottom,
                ),
                children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.settingsAdminPodcastSync),
                  value: _enablePodcastSync,
                  onChanged: (v) => setState(() => _enablePodcastSync = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.settingsAdminSmartMixes),
                  value: _enableSmartMixes,
                  onChanged: (v) => setState(() => _enableSmartMixes = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.settingsAdminPrefsSync),
                  value: _enablePreferencesSync,
                  onChanged: (v) => setState(() => _enablePreferencesSync = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.settingsAdminMediaRequests),
                  value: _enableMediaRequests,
                  onChanged: (v) => setState(() => _enableMediaRequests = v),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _audioMuseUrlCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.settingsAdminAudioMuseUrl,
                    hintText: 'http://audiomuse:8000',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _christmasGenresCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.settingsAdminChristmasGenres,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _kidsGenresCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.settingsAdminKidsGenres,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _soundtrackGenresCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.settingsAdminSoundtrackGenres,
                  ),
                ),
              ],
              ),
            ),
    );
  }
}
