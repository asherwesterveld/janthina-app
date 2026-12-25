import 'dart:async';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/app_settings.dart';
import '../../core/providers/app_providers.dart';
import '../../core/utils/url_utils.dart';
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

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    try {
      final db = ref.read(libraryDbProvider);
      await db.clearAll();
      await ref.read(libraryRepositoryProvider).warmSync();
      ref.invalidate(homeFeedProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Library cache synced!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sync failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _open(Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final caps = ref.watch(pluginCapabilitiesProvider).value;
    final downloads = ref.watch(downloadsProvider);
    final podcastCount = ref.watch(podcastsProvider).length;
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final mediaLabels = <String>[
      if (settings.showMusic) 'Music',
      if (settings.showAudiobooks) 'Books',
      if (settings.showPodcasts) 'Podcasts',
    ];
    final privacySummary = settings.enableExternalLyrics &&
            settings.enableExternalDiscovery
        ? 'Lyrics & discovery enabled'
        : (!settings.enableExternalLyrics && !settings.enableExternalDiscovery)
            ? 'Self-hosted only'
            : settings.enableExternalLyrics
                ? 'Online lyrics only'
                : 'Music discovery only';

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 160),
        children: [
          _SettingsHubTile(
            icon: Icons.palette_outlined,
            title: 'Appearance',
            subtitle:
                '${settings.themeMode.label}${(isAndroid && settings.useMaterialYou) ? ' • Material You' : ' • Janthina Brand'}',
            badge: 'This device',
            onTap: () => _open(const _AppearanceSettingsPage()),
          ),
          _SettingsHubTile(
            icon: Icons.library_music_outlined,
            title: 'Content & Libraries',
            subtitle: mediaLabels.join(' • '),
            badge: 'Synced',
            onTap: () => _open(const _ContentSettingsPage()),
          ),
          _SettingsHubTile(
            icon: Icons.graphic_eq_rounded,
            title: 'Audio & Streaming',
            subtitle:
                '${settings.streamingQuality.label} • ReplayGain ${settings.replayGainEnabled ? 'on' : 'off'}',
            badge: 'Mixed',
            onTap: () => _open(const _AudioSettingsPage()),
          ),
          _SettingsHubTile(
            icon: Icons.download_for_offline_outlined,
            title: 'Downloads & Offline',
            subtitle:
                '${settings.offlineMode ? 'Offline Mode • ' : ''}${downloads.items.length} files (${downloads.formattedTotalSize})',
            badge: 'This device',
            onTap: () => _open(const _DownloadsSettingsPage()),
          ),
          _SettingsHubTile(
            icon: Icons.podcasts_rounded,
            title: 'Podcasts & Ad Skipping',
            subtitle: !settings.showPodcasts
                ? 'Hidden in Content & Libraries'
                : isAndroid
                    ? '$podcastCount shows • Ad Skip ${settings.smartAdSkipEnabled ? 'on' : 'off'}'
                    : '$podcastCount shows',
            badge: 'This device',
            onTap: () => _open(const _PodcastsSettingsPage()),
          ),
          _SettingsHubTile(
            icon: Icons.shield_outlined,
            title: 'Privacy & External Lookups',
            subtitle: privacySummary,
            badge: 'Synced',
            onTap: () => _open(const _PrivacySettingsPage()),
          ),
          _SettingsHubTile(
            icon: Icons.extension_outlined,
            title: 'Companion Plugin & Recommendations',
            subtitle: caps != null
                ? 'v${caps.version} connected'
                : 'Not detected (optional)',
            badge: 'Synced',
            onTap: () => _open(const _CompanionPluginSettingsPage()),
          ),
          const Divider(height: 24),
          const _SettingsSection('Library Cache'),
          ListTile(
            leading: _syncing
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
            title: const Text('Refresh local SQLite cache'),
            subtitle: const Text('Rebuild local library mirror from Jellyfin'),
            onTap: _syncing ? null : _syncNow,
          ),
          const Divider(height: 24),
          const _SettingsSection('About & Support'),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: const Text('Janthina'),
            subtitle: const Text('Open-source Jellyfin music, books & podcasts'),
            onTap: () => unawaited(safeLaunchUrl(_kWebsiteUrl, context: context)),
          ),
          ListTile(
            leading: const Icon(Icons.copy_rounded),
            title: const Text('Copy Companion Plugin Repo URL'),
            subtitle: const Text(_kPluginRepoUrl),
            onTap: () {
              Clipboard.setData(const ClipboardData(text: _kPluginRepoUrl));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Plugin repository URL copied'),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.code_rounded),
            title: const Text('Source code on GitHub'),
            subtitle: const Text('github.com/asherwesterveld/janthina-app'),
            onTap: () => unawaited(safeLaunchUrl(_kGitHubUrl, context: context)),
          ),
          ListTile(
            leading: const Icon(Icons.bug_report_outlined),
            title: const Text('Report an issue'),
            subtitle: const Text('Open GitHub Issues'),
            onTap: () =>
                unawaited(safeLaunchUrl(_kGitHubIssuesUrl, context: context)),
          ),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: const Text('App Logs'),
            subtitle: const Text('View, copy, or share diagnostic logs'),
            onTap: () => _open(const LogsScreen()),
          ),
        ],
      ),
    );
  }
}

class _SettingsHubTile extends StatelessWidget {
  const _SettingsHubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isSynced = badge == 'Synced';
    return ListTile(
      leading: Icon(icon, color: scheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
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
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, size: 20),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _AppearanceSettingsPage extends ConsumerWidget {
  const _AppearanceSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          const _SettingsSection('Theme Mode • This device'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: SegmentedButton<AppThemeMode>(
              segments: const [
                ButtonSegment(
                  value: AppThemeMode.system,
                  icon: Icon(Icons.brightness_auto_rounded, size: 18),
                  label: Text('System'),
                ),
                ButtonSegment(
                  value: AppThemeMode.light,
                  icon: Icon(Icons.light_mode_rounded, size: 18),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: AppThemeMode.dark,
                  icon: Icon(Icons.dark_mode_rounded, size: 18),
                  label: Text('Dark'),
                ),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (sel) => notifier.update(
                settings.copyWith(themeMode: sel.first),
              ),
            ),
          ),
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
            SwitchListTile(
              title: const Text('Material You dynamic colors'),
              subtitle: const Text(
                'Use Android wallpaper colors instead of Janthina violet & blue',
              ),
              secondary: const Icon(Icons.palette_outlined),
              value: settings.useMaterialYou,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(useMaterialYou: v)),
            ),
          SwitchListTile(
            title: const Text('Liquid Glass chrome (experimental)'),
            subtitle: const Text(
              'Frosted translucent mini-player, nav bar, and filter pills',
            ),
            secondary: const Icon(Icons.blur_on_rounded),
            value: settings.liquidGlassUi,
            onChanged: (v) =>
                notifier.update(settings.copyWith(liquidGlassUi: v)),
          ),
        ],
      ),
    );
  }
}

class _AudioSettingsPage extends ConsumerWidget {
  const _AudioSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Audio & Streaming')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          const _SettingsSection('Playback'),
          ListTile(
            title: const Text('Streaming Quality'),
            subtitle: Text('${settings.streamingQuality.label} • This device'),
            leading: const Icon(Icons.high_quality_rounded),
            onTap: () => _pickQuality(context, settings, notifier),
          ),
          SwitchListTile(
            title: const Text('ReplayGain Normalization'),
            subtitle: const Text(
              'Balance volume across tracks using Jellyfin gain tags • This device',
            ),
            secondary: const Icon(Icons.graphic_eq_rounded),
            value: settings.replayGainEnabled,
            onChanged: (v) =>
                notifier.update(settings.copyWith(replayGainEnabled: v)),
          ),
          ListTile(
            title: const Text('Auto-rewind on resume'),
            subtitle: Text(
              settings.autoRewindSeconds == 0
                  ? 'Off • Synced'
                  : 'Rewind ${settings.autoRewindSeconds}s for Audiobooks & Podcasts • Synced',
            ),
            leading: const Icon(Icons.replay_5_rounded),
            onTap: () => _pickAutoRewind(context, settings, notifier),
          ),
        ],
      ),
    );
  }

  void _pickQuality(
    BuildContext context,
    AppSettings settings,
    SettingsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Streaming Quality',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            for (final q in StreamingQuality.values)
              ListTile(
                title: Text(q.label),
                trailing: settings.streamingQuality == q
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  notifier.update(settings.copyWith(streamingQuality: q));
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickAutoRewind(
    BuildContext context,
    AppSettings settings,
    SettingsNotifier notifier,
  ) {
    const options = [0, 5, 10, 15];
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Auto-rewind on resume',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            for (final secs in options)
              ListTile(
                title: Text(secs == 0 ? 'Off' : '$secs seconds'),
                trailing: settings.autoRewindSeconds == secs
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  notifier.update(settings.copyWith(autoRewindSeconds: secs));
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _DownloadsSettingsPage extends ConsumerWidget {
  const _DownloadsSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Downloads & Offline')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          SwitchListTile(
            title: const Text('Offline Mode'),
            subtitle: const Text('Prioritize downloaded media and reduce network calls'),
            secondary: const Icon(Icons.cloud_off_rounded),
            value: settings.offlineMode,
            onChanged: (v) =>
                notifier.update(settings.copyWith(offlineMode: v)),
          ),
          SwitchListTile(
            title: const Text('Smart Downloads'),
            subtitle: const Text('Auto-download favorites & quick picks'),
            secondary: const Icon(Icons.auto_awesome_rounded),
            value: settings.smartDownloadsEnabled,
            onChanged: (v) async {
              await notifier.update(settings.copyWith(smartDownloadsEnabled: v));
              if (v && context.mounted) {
                unawaited(
                  ref.read(smartDownloadServiceProvider).run(
                        settings: ref.read(settingsProvider),
                        podcasts: ref.read(podcastsProvider),
                      ),
                );
              }
            },
          ),
          SwitchListTile(
            title: const Text('Auto-download inbox podcast episodes'),
            subtitle: const Text(
              'Automatically download all episodes in your podcast inbox',
            ),
            secondary: const Icon(Icons.podcasts_rounded),
            value: settings.autoDownloadPodcastInbox,
            onChanged: (v) async {
              await notifier.update(
                settings.copyWith(autoDownloadPodcastInbox: v),
              );
              if (v && context.mounted) {
                unawaited(
                  ref.read(smartDownloadServiceProvider).run(
                        settings: ref.read(settingsProvider),
                        podcasts: ref.read(podcastsProvider),
                      ),
                );
              }
            },
          ),
          ValueListenableBuilder<bool>(
            valueListenable:
                ref.watch(smartDownloadServiceProvider).runningNotifier,
            builder: (context, running, _) => ListTile(
              leading: running
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_for_offline_outlined),
              title: const Text('Run smart downloads now'),
              subtitle: Text(
                running
                    ? 'Downloading recommended tracks & podcasts...'
                    : 'Cache favorites, quick picks & subscribed podcasts',
              ),
              onTap: running
                  ? null
                  : () async {
                      final count = await ref
                          .read(smartDownloadServiceProvider)
                          .run(
                            settings: ref.read(settingsProvider),
                            podcasts: ref.read(podcastsProvider),
                          );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              count > 0
                                  ? 'Smart downloads cached $count item${count == 1 ? '' : 's'}'
                                  : 'Smart downloads up to date',
                            ),
                          ),
                        );
                      }
                    },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.storage_rounded),
            title: const Text('Smart Download Storage Cap'),
            subtitle: Text(
              settings.smartDownloadCapMb == 0
                  ? 'Unlimited'
                  : '${(settings.smartDownloadCapMb / 1024).toStringAsFixed(1)} GB (${ref.watch(downloadsProvider.select((s) => s.formattedTotalSize))} used)',
            ),
            onTap: () => _pickStorageCap(context, settings, notifier),
          ),
          SwitchListTile(
            title: const Text('Auto-delete played podcasts'),
            subtitle: const Text(
              'Free space after finishing a downloaded episode • Synced',
            ),
            secondary: const Icon(Icons.auto_delete_outlined),
            value: settings.autoDeletePlayedPodcasts,
            onChanged: (v) =>
                notifier.update(settings.copyWith(autoDeletePlayedPodcasts: v)),
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: const Text('Clear all downloads'),
            subtitle: Text(
              '${ref.watch(downloadsProvider.select((s) => s.items.length))} files • ${ref.watch(downloadsProvider.select((s) => s.formattedTotalSize))}',
            ),
            onTap: () async {
              final dl = ref.read(downloadsProvider);
              if (dl.items.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No downloaded files to clear')),
                );
                return;
              }
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Clear all downloads?'),
                  content: Text(
                    'This will remove ${dl.items.length} downloaded file${dl.items.length == 1 ? '' : 's'} (${dl.formattedTotalSize}) from this device.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              );
              if (confirm != true) return;
              await ref.read(downloadManagerProvider).clearAll();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Cleared downloaded files')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _pickStorageCap(
    BuildContext context,
    AppSettings settings,
    SettingsNotifier notifier,
  ) {
    const options = [1024, 2048, 5120, 10240, 0];
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Smart Download Storage Cap',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            for (final mb in options)
              ListTile(
                title: Text(mb == 0 ? 'Unlimited' : '${mb ~/ 1024} GB'),
                trailing: settings.smartDownloadCapMb == mb
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  notifier.update(settings.copyWith(smartDownloadCapMb: mb));
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _PodcastsSettingsPage extends ConsumerWidget {
  const _PodcastsSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    return Scaffold(
      appBar: AppBar(title: const Text('Podcasts & Ad Skipping')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          if (!isAndroid) ...[
            const _SettingsSection('Smart Podcast Ad Skipping'),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('Android only for now'),
                  subtitle: Text(
                    'On-device podcast ad skipping currently uses Android AICore and local audio fingerprints. iOS support is on the roadmap.',
                  ),
                ),
              ),
            ),
          ] else ...[
            const _SettingsSection('Smart Podcast Ad Skipping (Pixel AI)'),
            SwitchListTile(
              title: const Text('Smart Podcast Ad Skipping'),
              subtitle: const Text(
                'Non-destructively skip intros, recycled ads, and sponsor reads on-device',
              ),
              secondary: const Icon(Icons.fast_forward_rounded),
              value: settings.smartAdSkipEnabled,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(smartAdSkipEnabled: v)),
            ),
            SwitchListTile(
              title: const Text('Analyze only while charging'),
              subtitle: const Text(
                'Run background WorkManager audio analysis when plugged in',
              ),
              secondary: const Icon(Icons.battery_charging_full_rounded),
              value: settings.adSkipChargingOnly,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(adSkipChargingOnly: v)),
            ),
            FutureBuilder<String>(
            future: ref.read(adSkipServiceProvider)?.checkAiCoreStatus() ??
                Future.value('unavailable'),
            builder: (context, snap) {
              final status = snap.data ?? 'checking...';
              final isError = status.startsWith('error:');
              final label = switch (status) {
                'available' => 'Ready on Tensor NPU — tap to run a quick test',
                'downloadable' => 'Downloadable — tap to download via AICore',
                'downloading' => 'Downloading Gemini Nano model...',
                'checking...' => 'Checking Android AICore...',
                _ when isError =>
                  'AICore error: ${status.substring('error:'.length)}',
                _ => 'Unavailable — using local fingerprints & heuristics',
              };
              return ListTile(
                leading: const Icon(Icons.memory_rounded),
                title: const Text('Gemini Nano (Android AICore)'),
                subtitle: Text(label),
                onTap: switch (status) {
                  'available' => () async {
                      final res = await ref
                              .read(adSkipServiceProvider)
                              ?.testGeminiNano() ??
                          'error:Unavailable:Service missing';
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              res.startsWith('ok:')
                                  ? 'Gemini Nano OK (${res.substring(3)})'
                                  : 'Gemini Nano test failed: $res',
                            ),
                          ),
                        );
                      }
                    },
                  'downloadable' => () async {
                      final ok = await ref
                              .read(adSkipServiceProvider)
                              ?.downloadAiCoreModel() ??
                          false;
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Gemini Nano downloaded'
                                  : 'AICore download failed',
                            ),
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
            title: const Text('Reset learned ad data'),
            subtitle: const Text(
              'Clear detected ad segments, few-shot examples, fingerprints, and show priors',
            ),
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Reset learned ad data?'),
                  content: const Text(
                    'This removes all locally learned ad fingerprints and per-show examples.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await ref.read(libraryDbProvider).clearAllAdSkipData();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Learned ad data cleared')),
                  );
                }
              }
            },
          ),
          ],
          const Divider(height: 24),
          const _SettingsSection('OPML Import / Export'),
          ListTile(
            leading: const Icon(Icons.copy_rounded),
            title: const Text('Export OPML to clipboard'),
            subtitle: Text('${ref.watch(podcastsProvider).length} subscribed podcasts'),
            onTap: () {
              final shows = ref.read(podcastsProvider);
              final xml = ref.read(podcastServiceProvider).exportOpml(shows);
              Clipboard.setData(ClipboardData(text: xml));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('OPML copied to clipboard')),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.paste_rounded),
            title: const Text('Import OPML from clipboard'),
            subtitle: const Text('Subscribe to all RSS feeds in copied OPML XML'),
            onTap: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final text = data?.text ?? '';
              if (text.isEmpty) return;
              try {
                final urls =
                    ref.read(podcastServiceProvider).parseOpmlFeedUrls(text);
                for (final u in urls) {
                  await ref.read(podcastsProvider.notifier).subscribeByUrl(u);
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Imported ${urls.length} podcasts')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('OPML import failed: $e')),
                  );
                }
              }
            },
          ),
        ],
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
    final form = GlobalKey<FormState>();
    var start = '${settings.christmasStartMonth}/${settings.christmasStartDay}';
    var end = '${settings.christmasEndMonth}/${settings.christmasEndDay}';
    Widget field(String label, String initial, ValueChanged<String> change) =>
        TextFormField(
          initialValue: initial,
          decoration: InputDecoration(labelText: '$label (MM/DD)'),
          onChanged: change,
          validator: (value) {
            final match = RegExp(r'^(\d{1,2})/(\d{1,2})$').firstMatch(value ?? '');
            if (match == null ||
                !AppSettings.validMonthDay(
                  int.parse(match[1]!),
                  int.parse(match[2]!),
                )) {
              return 'Enter a valid month/day';
            }
            return null;
          },
        );
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Christmas Mix Window'),
        content: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Both dates are included. The window can cross New Year.'),
            field('Start', start, (v) => start = v),
            field('End', end, (v) => end = v),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || save != true) return;
    final first = start.split('/').map(int.parse).toList();
    final last = end.split('/').map(int.parse).toList();
    await ref.read(settingsProvider.notifier).update(
          ref.read(settingsProvider).copyWith(
                christmasStartMonth: first.first,
                christmasStartDay: first.last,
                christmasEndMonth: last.first,
                christmasEndDay: last.last,
              ),
        );
  }

  Future<void> _syncPluginNow() async {
    setState(() => _syncingPlugin = true);
    try {
      final plugin = ref.read(janthinaPluginClientProvider);
      final caps = await ref.refresh(pluginCapabilitiesProvider.future);
      if (caps == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Janthina plugin not detected')),
          );
        }
        return;
      }
      if (caps.features.podcastSync) {
        await plugin.syncPodcasts();
        await ref.read(podcastsProvider.notifier).reloadFromDb();
        ref.invalidate(podcastInboxProvider);
      }
      if (caps.features.preferencesSync) {
        final merged =
            await plugin.syncPreferences(ref.read(settingsProvider));
        if (merged != null) {
          ref.read(settingsProvider.notifier).applySynced(merged);
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Companion plugin synced!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Plugin sync failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncingPlugin = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final christmasActive = ref.watch(recommendationSeasonProvider).active;
    final caps = ref.watch(pluginCapabilitiesProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Companion Plugin & Mixes')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          if (settings.showMusic) ...[
            const _SettingsSection('Recommendations & Seasonality • Synced'),
            ListTile(
              leading: const Icon(Icons.child_care_rounded),
              title: const Text('Kids Speed Dial Quota'),
              subtitle: Text(
                '${settings.kidsSpeedDialQuota} tile${settings.kidsSpeedDialQuota == 1 ? '' : 's'} max on Speed Dial',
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
                    notifier.update(settings.copyWith(kidsSpeedDialQuota: v));
                  }
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.ac_unit_rounded),
              title: const Text('Christmas Mix Window'),
              onTap: () => _editChristmasWindow(settings),
              subtitle: Text(
                '${settings.christmasStartMonth}/${settings.christmasStartDay} – ${settings.christmasEndMonth}/${settings.christmasEndDay}',
              ),
              trailing: Text(
                christmasActive ? 'Active' : 'Inactive',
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
          const _SettingsSection('Companion Plugin'),
          ListTile(
            leading: Icon(
              caps != null ? Icons.extension_rounded : Icons.extension_outlined,
              color: caps != null
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            title: Text(
              caps != null
                  ? 'Janthina Plugin v${caps.version} connected'
                  : 'Not detected (optional)',
            ),
            subtitle: Text(
              caps != null
                  ? (caps.features.activeLabels.isEmpty
                      ? 'Connected'
                      : caps.features.activeLabels.join(' • '))
                  : 'Install Jellyfin.Plugin.Janthina on your server for sync & mixes',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Re-check plugin',
              onPressed: () => ref.invalidate(pluginCapabilitiesProvider),
            ),
          ),
          if (caps == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Unlock optional server features',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Add the Janthina plugin repository in Jellyfin Dashboard → Plugins → Repositories to enable cross-device podcast & preference sync, smart mixes, AudioMuse-AI, and media requests.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copy Plugin Repository URL'),
                        onPressed: () {
                          Clipboard.setData(
                            const ClipboardData(text: _kPluginRepoUrl),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Plugin repository URL copied'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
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
              title: const Text('Sync podcasts & preferences now'),
              onTap: _syncingPlugin ? null : _syncPluginNow,
            ),
            if (caps.features.mediaRequests)
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: const Text('Media requests'),
                subtitle: const Text('View, edit, or sync requested items'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const MediaRequestsScreen(),
                  ),
                ),
              ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Server plugin settings'),
              subtitle: const Text(
                'Admin only • Feature flags, genres & AudioMuse URL',
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const _PluginAdminConfigScreen(),
                ),
              ),
            ),
          ],
        ],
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
        const SnackBar(
          content: Text('At least one media type must stay enabled'),
        ),
      );
      return;
    }
    final cur = ref.read(settingsProvider);
    ref.read(settingsProvider.notifier).update(updater(cur));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final enabledCount = (settings.showMusic ? 1 : 0) +
        (settings.showAudiobooks ? 1 : 0) +
        (settings.showPodcasts ? 1 : 0);

    return Scaffold(
      appBar: AppBar(title: const Text('Content & Libraries')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          const _SettingsSection('Visible Media Types • Synced'),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              'Hide Home carousels, filter chips, and Library tabs you do not use.',
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.music_note_rounded),
            title: const Text('Music'),
            subtitle: const Text('Songs, albums, artists, playlists & mixes'),
            value: settings.showMusic,
            onChanged: (v) => _toggle(
              context,
              ref,
              nextValue: v,
              enabledCount: enabledCount,
              updater: (s) => s.copyWith(showMusic: v),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.menu_book_rounded),
            title: const Text('Audiobooks'),
            subtitle: const Text('Books, authors, chapters & bookmarks'),
            value: settings.showAudiobooks,
            onChanged: (v) => _toggle(
              context,
              ref,
              nextValue: v,
              enabledCount: enabledCount,
              updater: (s) => s.copyWith(showAudiobooks: v),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.podcasts_rounded),
            title: const Text('Podcasts'),
            subtitle: const Text('RSS subscriptions, inbox & episodes'),
            value: settings.showPodcasts,
            onChanged: (v) => _toggle(
              context,
              ref,
              nextValue: v,
              enabledCount: enabledCount,
              updater: (s) => s.copyWith(showPodcasts: v),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacySettingsPage extends ConsumerWidget {
  const _PrivacySettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final allOff =
        !settings.enableExternalLyrics && !settings.enableExternalDiscovery;

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & External Lookups')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          const _SettingsSection('Zero Analytics'),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(Icons.verified_user_outlined),
                title: Text('No tracking or telemetry'),
                subtitle: Text(
                  'Janthina never collects analytics, crash telemetry, or listening history outside your own Jellyfin server.',
                ),
              ),
            ),
          ),
          const _SettingsSection('Optional Third-Party Lookups • Synced'),
          SwitchListTile(
            secondary: const Icon(Icons.lyrics_outlined),
            title: const Text('Online lyrics fallback (LRCLIB)'),
            subtitle: const Text(
              'When off, only lyrics embedded or provided by Jellyfin are used',
            ),
            value: settings.enableExternalLyrics,
            onChanged: (v) =>
                notifier.update(settings.copyWith(enableExternalLyrics: v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.explore_outlined),
            title: const Text('Music discovery & previews'),
            subtitle: const Text(
              'Uses Deezer, iTunes, and MusicBrainz for 30s previews, new releases, related artists, and concerts',
            ),
            value: settings.enableExternalDiscovery,
            onChanged: (v) =>
                notifier.update(settings.copyWith(enableExternalDiscovery: v)),
          ),
          const Divider(height: 24),
          ListTile(
            leading: Icon(
              allOff ? Icons.restore_rounded : Icons.lock_outline_rounded,
            ),
            title: Text(
              allOff
                  ? 'Restore default lookups'
                  : 'Enable Strict Self-Hosted Mode',
            ),
            subtitle: Text(
              allOff
                  ? 'Re-enable optional LRCLIB lyrics and discovery previews'
                  : 'Disable all external lyrics and music discovery API calls',
            ),
            onTap: () => notifier.update(
              settings.copyWith(
                enableExternalLyrics: allOff,
                enableExternalDiscovery: allOff,
              ),
            ),
          ),
        ],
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
        _error =
            'Admin access required (or plugin needs updating to latest build).';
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

  List<String> _splitCsv(String raw) => raw
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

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
      SnackBar(
        content: Text(
          res != null
              ? 'Server plugin settings saved!'
              : 'Failed to save plugin settings',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Server Plugin Settings'),
        actions: [
          if (!_loading && _error == null)
            TextButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save'),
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
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Podcast sync'),
                      value: _enablePodcastSync,
                      onChanged: (v) => setState(() => _enablePodcastSync = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Smart mixes & recommendations'),
                      value: _enableSmartMixes,
                      onChanged: (v) => setState(() => _enableSmartMixes = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Preferences sync'),
                      value: _enablePreferencesSync,
                      onChanged: (v) =>
                          setState(() => _enablePreferencesSync = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Media requests'),
                      value: _enableMediaRequests,
                      onChanged: (v) =>
                          setState(() => _enableMediaRequests = v),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _audioMuseUrlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'AudioMuse-AI URL (optional)',
                        hintText: 'http://audiomuse:8000',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _christmasGenresCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Christmas genres (comma-separated)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _kidsGenresCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Kids genres (comma-separated)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _soundtrackGenresCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Soundtrack genres (comma-separated)',
                      ),
                    ),
                  ],
                ),
    );
  }
}
