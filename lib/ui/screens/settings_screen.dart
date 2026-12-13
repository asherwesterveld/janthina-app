import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/app_settings.dart';
import '../../core/plugin/janthina_plugin_client.dart';
import '../../core/providers/app_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _syncing = false;
  bool _syncingPlugin = false;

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

  void _showMediaRequestsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _MediaRequestsSheet(),
    );
  }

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

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 160),
        children: [
          const _SettingsSection('Appearance'),
          for (final preset in AppThemePreset.values)
            ListTile(
              title: Text(preset.label),
              leading: Icon(
                settings.themePreset == preset
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: settings.themePreset == preset
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
              onTap: () => notifier.update(
                settings.copyWith(themePreset: preset),
              ),
            ),

          const Divider(height: 24),
          const _SettingsSection('Audio & Streaming'),
          ListTile(
            title: const Text('Streaming Quality'),
            subtitle: Text(settings.streamingQuality.label),
            leading: const Icon(Icons.high_quality_rounded),
            onTap: () => _pickQuality(context, settings, notifier),
          ),
          SwitchListTile(
            title: const Text('ReplayGain Normalization'),
            subtitle: const Text('Balance volume across tracks using Jellyfin gain tags'),
            secondary: const Icon(Icons.graphic_eq_rounded),
            value: settings.replayGainEnabled,
            onChanged: (v) =>
                notifier.update(settings.copyWith(replayGainEnabled: v)),
          ),
          ListTile(
            title: const Text('Auto-rewind on resume'),
            subtitle: Text(
              settings.autoRewindSeconds == 0
                  ? 'Off'
                  : 'Rewind ${settings.autoRewindSeconds}s for Audiobooks & Podcasts',
            ),
            leading: const Icon(Icons.replay_5_rounded),
            onTap: () => _pickAutoRewind(context, settings, notifier),
          ),

          const Divider(height: 24),
          const _SettingsSection('Smart Downloads & Offline'),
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
            subtitle: const Text('Auto-download favorites, quick picks & enabled podcasts'),
            secondary: const Icon(Icons.auto_awesome_rounded),
            value: settings.smartDownloadsEnabled,
            onChanged: (v) async {
              await notifier.update(settings.copyWith(smartDownloadsEnabled: v));
              if (v && context.mounted) {
                final nextSettings = ref.read(settingsProvider);
                final podcasts = ref.read(podcastsProvider);
                unawaited(
                  ref.read(smartDownloadServiceProvider).run(
                        settings: nextSettings,
                        podcasts: podcasts,
                      ),
                );
              }
            },
          ),
          ValueListenableBuilder<bool>(
            valueListenable: ref.watch(smartDownloadServiceProvider).runningNotifier,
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
                  : '${(settings.smartDownloadCapMb / 1024).toStringAsFixed(1)} GB (${ref.watch(downloadsProvider).formattedTotalSize} used)',
            ),
            onTap: () => _pickStorageCap(context, settings, notifier),
          ),
          SwitchListTile(
            title: const Text('Auto-delete played podcasts'),
            subtitle: const Text('Free space after finishing a downloaded episode'),
            secondary: const Icon(Icons.auto_delete_outlined),
            value: settings.autoDeletePlayedPodcasts,
            onChanged: (v) =>
                notifier.update(settings.copyWith(autoDeletePlayedPodcasts: v)),
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: const Text('Clear all downloads'),
            subtitle: Text('${ref.watch(downloadsProvider).items.length} files • ${ref.watch(downloadsProvider).formattedTotalSize}'),
            onTap: () async {
              await ref.read(downloadManagerProvider).clearAll();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Cleared downloaded files')),
                );
              }
            },
          ),

          const Divider(height: 24),
          const _SettingsSection('Podcasts (OPML)'),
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

          const Divider(height: 24),
          const _SettingsSection('Companion Plugin'),
          ...() {
            final capsAsync = ref.watch(pluginCapabilitiesProvider);
            final caps = capsAsync.value;
            return [
              ListTile(
                leading: Icon(
                  caps != null
                      ? Icons.extension_rounded
                      : Icons.extension_outlined,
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
                    subtitle: const Text('View or remove requested items'),
                    onTap: () => _showMediaRequestsSheet(context),
                  ),
              ],
            ];
          }(),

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

class _MediaRequestsSheet extends ConsumerStatefulWidget {
  const _MediaRequestsSheet();

  @override
  ConsumerState<_MediaRequestsSheet> createState() =>
      _MediaRequestsSheetState();
}

class _MediaRequestsSheetState extends ConsumerState<_MediaRequestsSheet> {
  late Future<List<MediaRequestItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(janthinaPluginClientProvider).getMediaRequests();
  }

  void _reload() {
    setState(() {
      _future = ref.read(janthinaPluginClientProvider).getMediaRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: 420,
        child: Column(
          children: [
            const ListTile(
              title: Text(
                'Media Requests',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<MediaRequestItem>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return Center(child: Text('Error: ${snap.error}'));
                  }
                  final items = snap.data ?? const [];
                  if (items.isEmpty) {
                    return const Center(child: Text('No requests yet.'));
                  }
                  return ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final item = items[i];
                      return ListTile(
                        title: Text(item.title),
                        subtitle: Text(
                          [
                            if (item.artist.isNotEmpty) item.artist,
                            item.status,
                          ].join(' • '),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            await ref
                                .read(janthinaPluginClientProvider)
                                .deleteMediaRequest(item.id);
                            if (mounted) _reload();
                          },
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
