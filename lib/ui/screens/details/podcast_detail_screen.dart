import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/media_models.dart';
import '../../../core/podcasts/podcast_service.dart';
import '../../../core/providers/app_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/artwork_image.dart';

class PodcastDetailScreen extends ConsumerStatefulWidget {
  const PodcastDetailScreen({super.key, required this.show});

  final PodcastShow show;

  @override
  ConsumerState<PodcastDetailScreen> createState() =>
      _PodcastDetailScreenState();
}

class _PodcastDetailScreenState extends ConsumerState<PodcastDetailScreen> {
  late Future<PodcastFeedResult> _feedFuture;

  @override
  void initState() {
    super.initState();
    _feedFuture =
        ref.read(podcastServiceProvider).fetchFeed(widget.show.feedUrl);
  }

  void _showPodcastSettings() {
    final storage = ref.read(appStorageProvider);
    final cfg = storage.loadShowSettings(widget.show.feedUrl);
    final autoInbox = (cfg['autoAddToInbox'] as bool?) ?? true;
    final autoDl = (cfg['autoDownload'] as bool?) ?? false;
    final speed =
        ((cfg['defaultSpeed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0);

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => _PodcastSettingsSheet(
          title: widget.show.title,
          initialAutoInbox: autoInbox,
          initialAutoDownload: autoDl,
          initialSpeed: speed,
          onSave: ({
            required bool autoAddToInbox,
            required bool autoDownload,
            required double defaultSpeed,
          }) async {
            await storage.saveShowSettings(
              widget.show.feedUrl,
              autoAddToInbox: autoAddToInbox,
              autoDownload: autoDownload,
              defaultSpeed: defaultSpeed,
            );
            ref.invalidate(podcastInboxProvider);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subs = ref.watch(podcastsProvider);
    final isSubscribed = subs.any((s) => s.feedUrl == widget.show.feedUrl);
    final storage = ref.watch(appStorageProvider);
    final dlState = ref.watch(downloadsProvider);
    final hiddenInbox = storage.loadInboxHidden();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.show.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Podcast settings',
            onPressed: _showPodcastSettings,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              width: 118,
              height: 36,
              child: isSubscribed
                  ? FilledButton.tonal(
                      onPressed: () => ref
                          .read(podcastsProvider.notifier)
                          .unsubscribe(widget.show.feedUrl),
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                      ),
                      child: const Text('Subscribed'),
                    )
                  : FilledButton(
                      onPressed: () => ref
                          .read(podcastsProvider.notifier)
                          .subscribe(widget.show),
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                      ),
                      child: const Text('Subscribe'),
                    ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<PodcastFeedResult>(
        future: _feedFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Could not load RSS feed:\n${snap.error}'),
              ),
            );
          }
          final feed = snap.data!;
          final episodes = feed.episodes;

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 150),
            itemCount: episodes.length + 1,
            separatorBuilder: (_, _) => const Divider(height: 20),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ArtworkImage(
                      url: feed.show.artworkUrl ?? widget.show.artworkUrl,
                      size: 96,
                      radius: 14,
                      kind: MediaKind.podcast,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            feed.show.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (feed.show.author.isNotEmpty)
                            Text(
                              feed.show.author,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          if (feed.show.description != null &&
                              feed.show.description!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              feed.show.description!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              }

              final ep = episodes[index - 1];
              final savedPos =
                  ref.read(audioHandlerProvider).getSavedResumePosition(ep.id);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => ref
                    .read(audioHandlerProvider)
                    .playQueue(episodes, initialIndex: index - 1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ep.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      if (ep.description != null &&
                          ep.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          ep.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white60,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.play_circle_filled_rounded,
                            size: 22,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              savedPos > const Duration(seconds: 5)
                                  ? 'Resume ${formatDuration(savedPos)} / ${formatDuration(ep.duration)}'
                                  : (ep.duration > Duration.zero
                                      ? formatDuration(ep.duration)
                                      : 'Play episode'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              dlState.isDownloaded(ep.id)
                                  ? Icons.download_done_rounded
                                  : Icons.download_outlined,
                              size: 20,
                            ),
                            tooltip: dlState.isDownloaded(ep.id)
                                ? 'Remove download'
                                : 'Download episode',
                            onPressed: () {
                              final mgr = ref.read(downloadManagerProvider);
                              if (dlState.isDownloaded(ep.id)) {
                                unawaited(mgr.deleteDownload(ep.id));
                              } else {
                                unawaited(
                                  mgr.downloadTrack(
                                    ep,
                                    maxCapMb: ref
                                        .read(settingsProvider)
                                        .smartDownloadCapMb,
                                  ),
                                );
                              }
                            },
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              hiddenInbox.contains(ep.id)
                                  ? Icons.inbox_outlined
                                  : Icons.inbox_rounded,
                              size: 20,
                              color: hiddenInbox.contains(ep.id)
                                  ? Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant
                                  : Theme.of(context).colorScheme.primary,
                            ),
                            tooltip: hiddenInbox.contains(ep.id)
                                ? 'Add to Inbox'
                                : 'Remove from Inbox',
                            onPressed: () async {
                              await storage.setEpisodeInInbox(
                                ep.id,
                                hiddenInbox.contains(ep.id),
                              );
                              ref.invalidate(podcastInboxProvider);
                              if (mounted) setState(() {});
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PodcastSettingsSheet extends StatefulWidget {
  const _PodcastSettingsSheet({
    required this.title,
    required this.initialAutoInbox,
    required this.initialAutoDownload,
    required this.initialSpeed,
    required this.onSave,
  });

  final String title;
  final bool initialAutoInbox;
  final bool initialAutoDownload;
  final double initialSpeed;
  final Future<void> Function({
    required bool autoAddToInbox,
    required bool autoDownload,
    required double defaultSpeed,
  }) onSave;

  @override
  State<_PodcastSettingsSheet> createState() => _PodcastSettingsSheetState();
}

class _PodcastSettingsSheetState extends State<_PodcastSettingsSheet> {
  late bool _autoInbox;
  late bool _autoDl;
  late double _speed;
  late final TextEditingController _speedCtrl;

  @override
  void initState() {
    super.initState();
    _autoInbox = widget.initialAutoInbox;
    _autoDl = widget.initialAutoDownload;
    _speed = widget.initialSpeed;
    _speedCtrl = TextEditingController(text: _speed.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _speedCtrl.dispose();
    super.dispose();
  }

  void _save() {
    unawaited(
      widget.onSave(
        autoAddToInbox: _autoInbox,
        autoDownload: _autoInbox ? _autoDl : false,
        defaultSpeed: _speed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
          top: 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                '${widget.title} Settings',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            SwitchListTile(
              title: const Text('Auto-add new episodes to Inbox'),
              value: _autoInbox,
              onChanged: (v) {
                setState(() {
                  _autoInbox = v;
                  if (!v) _autoDl = false;
                });
                _save();
              },
            ),
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: SwitchListTile(
                title: const Text('Auto-download Inbox episodes'),
                value: _autoInbox && _autoDl,
                onChanged: _autoInbox
                    ? (v) {
                        setState(() => _autoDl = v);
                        _save();
                      }
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Default playback speed',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      SizedBox(
                        width: 78,
                        child: TextField(
                          controller: _speedCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.center,
                          decoration: const InputDecoration(
                            suffixText: 'x',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                          ),
                          onSubmitted: (raw) {
                            final parsed = double.tryParse(raw);
                            if (parsed != null) {
                              final clamped = parsed.clamp(0.5, 3.0);
                              final snapped = (clamped * 4).round() / 4.0;
                              setState(() {
                                _speed = snapped;
                                _speedCtrl.text = snapped.toStringAsFixed(2);
                              });
                              _save();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _speed,
                    min: 0.5,
                    max: 3.0,
                    divisions: 10,
                    label: '${_speed.toStringAsFixed(2)}x',
                    onChanged: (v) {
                      setState(() {
                        _speed = v;
                        _speedCtrl.text = v.toStringAsFixed(2);
                      });
                    },
                    onChangeEnd: (_) => _save(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
