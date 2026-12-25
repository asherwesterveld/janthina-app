import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/models/media_models.dart';
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_routes.dart';
import '../../widgets/download_helpers.dart';
import '../../theme/adaptive_layout.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/edge_safe_dismissible.dart';
import '../../widgets/external_links.dart';
import 'podcast_episode_detail_screen.dart';

enum _EpisodeFilter { all, unplayed, downloaded }

class PodcastDetailScreen extends ConsumerStatefulWidget {
  const PodcastDetailScreen({super.key, required this.show});

  final PodcastShow show;

  @override
  ConsumerState<PodcastDetailScreen> createState() =>
      _PodcastDetailScreenState();
}

class _PodcastDetailScreenState extends ConsumerState<PodcastDetailScreen> {
  PodcastShow? _showMeta;
  List<AudioTrack> _episodes = const [];
  bool _loading = true;
  bool _descExpanded = false;
  _EpisodeFilter _filter = _EpisodeFilter.all;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _showMeta = widget.show;
    unawaited(_loadEpisodes());
  }

  Future<void> _loadEpisodes() async {
    final db = ref.read(libraryDbProvider);
    final svc = ref.read(podcastServiceProvider);

    try {
      final cached = await db.getCachedEpisodes(widget.show.feedUrl);
      if (mounted && cached.isNotEmpty) {
        setState(() {
          _episodes = cached;
          _loading = false;
        });
      }
    } catch (e) {
      AppLogger.instance.log('Load cached episodes failed: $e', level: 'D');
    }

    try {
      final result = await svc.refreshFeedIntoDb(widget.show.feedUrl, db);
      if (!mounted) return;
      if (result != null && !result.notModified) {
        setState(() {
          if (result.show != null) _showMeta = result.show;
          _episodes = result.episodes;
          _loading = false;
          _error = null;
        });
      } else {
        setState(() => _loading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_episodes.isEmpty) _error = e;
      });
    }
  }

  Future<void> _showPodcastSettings() async {
    final db = ref.read(libraryDbProvider);
    final cfg = await db.getShowSettings(widget.show.feedUrl);
    if (!mounted) return;
    final speed = cfg.defaultSpeed.clamp(0.5, 3.0);

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        constraints: modalSheetConstraints(context),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => _PodcastSettingsSheet(
          title: widget.show.title,
          initialAutoInbox: cfg.autoAddToInbox,
          initialDisableAdSkip: ref
              .read(appStorageProvider)
              .isAdSkipDisabledForFeed(widget.show.feedUrl),
          initialSpeed: speed,
          onSave:
              ({
                required bool autoAddToInbox,
                required bool disableAdSkip,
                required double defaultSpeed,
              }) async {
                await db.saveShowSettings(
                  widget.show.feedUrl,
                  autoAddToInbox: autoAddToInbox,
                  autoDownload: false,
                  defaultSpeed: defaultSpeed,
                );
                await ref
                    .read(appStorageProvider)
                    .setAdSkipDisabledForFeed(
                      widget.show.feedUrl,
                      disableAdSkip,
                    );
                ref.invalidate(podcastInboxProvider);
              },
          onKeepLatest3: () async {
            await db.clearShowInbox(widget.show.feedUrl, keepLatest: 3);
            ref.invalidate(podcastInboxProvider);
            if (mounted) {
              showAppToast(
                context,
                ref,
                l10nOf(context).podcastKeepLatest3Toast,
              );
            }
          },
          onClearInbox: () async {
            await db.clearShowInbox(widget.show.feedUrl);
            ref.invalidate(podcastInboxProvider);
            if (mounted) {
              showAppToast(
                context,
                ref,
                l10nOf(context).podcastClearedInboxToast,
              );
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final subs = ref.watch(podcastsProvider);
    final isSubscribed = subs.any((s) => s.feedUrl == widget.show.feedUrl);
    final episodeStates = ref.watch(episodeStatesProvider).value ?? const {};
    final displayShow = _showMeta ?? widget.show;
    final artUrl = displayShow.artworkUrl ?? widget.show.artworkUrl;
    final scheme = Theme.of(context).colorScheme;
    final artScheme = ref.watch(albumArtSchemeProvider(artUrl)).value;
    final headerTint =
        artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        scheme.primaryContainer.withValues(alpha: 0.35);

    final filteredEpisodes = switch (_filter) {
      _EpisodeFilter.all => _episodes,
      _EpisodeFilter.unplayed =>
        _episodes
            .where((e) => !(episodeStates[e.id]?.played ?? false))
            .toList(),
      _EpisodeFilter.downloaded =>
        _episodes
            .where(
              (e) => ref.watch(
                downloadsProvider.select((s) => s.isDownloaded(e.id)),
              ),
            )
            .toList(),
    };

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 288 + 92 * (textScale - 1.0),
            pinned: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.tune_rounded),
                tooltip: l10n.podcastSettingsTooltip,
                onPressed: _showPodcastSettings,
              ),
              IconButton(
                icon: const Icon(Icons.open_in_new_rounded),
                tooltip: l10n.commonOpenInAnotherApp,
                onPressed: () => showOpenInAnotherAppSheet(
                  context,
                  '${displayShow.title} ${displayShow.author}',
                  kind: MediaKind.podcast,
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [headerTint, scheme.surface],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 44, 20, 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          button: true,
                          label: l10n.podcastViewShowArtworkSemantics,
                          child: GestureDetector(
                            onTap: () => showFullScreenArtwork(
                              context,
                              url: artUrl,
                              title: displayShow.title,
                              kind: MediaKind.podcast,
                            ),
                            child: ArtworkImage(
                              url: highResArtworkUrl(artUrl),
                              size: 132,
                              radius: 16,
                              kind: MediaKind.podcast,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          displayShow.title,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (displayShow.author.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            displayShow.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  children: [
                    Expanded(
                      child: isSubscribed
                          ? FilledButton.tonalIcon(
                              onPressed: () => unawaited(
                                ref
                                    .read(podcastsProvider.notifier)
                                    .unsubscribe(widget.show.feedUrl),
                              ),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(l10n.menuSubscribed),
                            )
                          : FilledButton.icon(
                              onPressed: () async {
                                await ref
                                    .read(podcastsProvider.notifier)
                                    .subscribe(
                                      displayShow,
                                      initialEpisodes: _episodes,
                                    );
                              },
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: Text(l10n.menuSubscribe),
                            ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonalIcon(
                      onPressed: _episodes.isEmpty
                          ? null
                          : () => unawaited(
                              ref
                                  .read(audioHandlerProvider)
                                  .playSingle(_episodes.first),
                            ),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(l10n.podcastLatestButton),
                    ),
                  ],
                ),
                if (displayShow.description != null &&
                    displayShow.description!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    button: true,
                    label: _descExpanded
                        ? l10n.podcastCollapseDescriptionSemantics
                        : l10n.podcastExpandDescriptionSemantics,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () =>
                          setState(() => _descExpanded = !_descExpanded),
                      child: Text(
                        displayShow.description!,
                        maxLines: _descExpanded ? null : 3,
                        overflow: _descExpanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (f, label) in [
                        (
                          _EpisodeFilter.all,
                          l10n.podcastAllCount(_episodes.length),
                        ),
                        (_EpisodeFilter.unplayed, l10n.tileUnplayed),
                        (_EpisodeFilter.downloaded, l10n.downloadedLabel),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
              ]),
            ),
          ),
          if (_loading && _episodes.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null && _episodes.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.podcastRssLoadError('$_error')),
                ),
              ),
            )
          else if (filteredEpisodes.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.podcastNoMatchingEpisodes,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 150),
              sliver: SliverList.separated(
                itemCount: filteredEpisodes.length,
                separatorBuilder: (_, _) => const Divider(height: 16),
                itemBuilder: (context, index) {
                  final ep = filteredEpisodes[index];
                  final fullIdx = _episodes.indexWhere((e) => e.id == ep.id);
                  final inboxIds =
                      (ref.watch(podcastInboxProvider).value ??
                              const <AudioTrack>[])
                          .map((e) => e.id)
                          .toSet();
                  final isInInbox =
                      inboxIds.contains(ep.id) ||
                      episodeStates[ep.id]?.inboxState == 1;
                  return _PodcastEpisodeRow(
                    episode: ep,
                    show: displayShow,
                    allEpisodes: _episodes,
                    playIndex: fullIdx >= 0 ? fullIdx : 0,
                    isHiddenFromInbox: !isInInbox,
                    isPlayed: episodeStates[ep.id]?.played ?? false,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PodcastEpisodeRow extends ConsumerWidget {
  const _PodcastEpisodeRow({
    required this.episode,
    required this.show,
    required this.allEpisodes,
    required this.playIndex,
    required this.isHiddenFromInbox,
    required this.isPlayed,
  });

  final AudioTrack episode;
  final PodcastShow show;
  final List<AudioTrack> allEpisodes;
  final int playIndex;
  final bool isHiddenFromInbox;
  final bool isPlayed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final db = ref.read(libraryDbProvider);
    final isDownloaded = ref.watch(
      downloadsProvider.select((s) => s.isDownloaded(episode.id)),
    );
    final dlProgress = ref.watch(
      downloadProgressProvider.select((m) => m[episode.id]),
    );
    final savedPos = ref
        .read(audioHandlerProvider)
        .getSavedResumePosition(episode.id);

    return EdgeSafeDismissible(
      key: ValueKey('pod_${episode.id}_$isHiddenFromInbox'),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 16),
        color: AppTheme.statusSuccess.withValues(alpha: 0.22),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              color: AppTheme.statusSuccess,
            ),
            const SizedBox(width: 8),
            Text(
              isPlayed ? l10n.tileUnplayed : l10n.tilePlayed,
              style: const TextStyle(
                color: AppTheme.statusSuccess,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color:
            (!isHiddenFromInbox ? AppTheme.statusDanger : AppTheme.statusInfo)
                .withValues(alpha: 0.25),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              !isHiddenFromInbox
                  ? l10n.playerRemoveFromInbox
                  : l10n.playerAddToInbox,
              style: TextStyle(
                color: !isHiddenFromInbox
                    ? AppTheme.statusDanger
                    : AppTheme.statusInfo,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              !isHiddenFromInbox ? Icons.inbox_outlined : Icons.inbox_rounded,
              color: !isHiddenFromInbox
                  ? AppTheme.statusDanger
                  : AppTheme.statusInfo,
            ),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await db.setEpisodePlayed(episode.id, !isPlayed);
          return false;
        }
        await setPodcastEpisodeInInbox(ref, episode.id, isHiddenFromInbox);
        if (context.mounted) {
          final cL10n = l10nOf(context);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  isHiddenFromInbox
                      ? cL10n.podcastAddedToInbox(episode.title)
                      : cL10n.podcastRemovedFromInbox(episode.title),
                ),
                duration: const Duration(seconds: 2),
              ),
            );
        }
        return false;
      },
      child: Semantics(
        button: true,
        label: episode.title,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => unawaited(
            Navigator.push(
              context,
              buildZoomFadeRoute(
                PodcastEpisodeDetailScreen(
                  episode: episode,
                  show: show,
                  allEpisodes: allEpisodes,
                ),
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  episode.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: isPlayed
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
                ),
                if (episode.description != null &&
                    episode.description!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    episode.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        Icons.play_circle_filled_rounded,
                        size: 26,
                        color: scheme.primary,
                      ),
                      tooltip: l10n.podcastPlayEpisode,
                      onPressed: () => unawaited(
                        ref.read(audioHandlerProvider).playSingle(episode),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        [
                          if (episode.publishedAt != null)
                            DateFormat.yMMMd().format(
                              episode.publishedAt!.toLocal(),
                            ),
                          if (isPlayed)
                            l10n.tilePlayed
                          else if (savedPos > const Duration(seconds: 5))
                            l10n.podcastResumeDuration(
                              formatDuration(savedPos),
                              formatDuration(episode.duration),
                            )
                          else if (episode.duration > Duration.zero)
                            formatDuration(episode.duration)
                          else
                            l10n.podcastPlayEpisode,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isPlayed
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: dlProgress != null
                          ? Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    value: dlProgress,
                                    strokeWidth: 2,
                                  ),
                                ),
                                const Icon(Icons.close_rounded, size: 11),
                              ],
                            )
                          : Icon(
                              downloadIconFor(
                                isDownloaded: isDownloaded,
                                isSmart: ref.watch(
                                  downloadsProvider.select(
                                    (s) =>
                                        s.items[episode.id]?.isSmart ?? false,
                                  ),
                                ),
                              ),
                              size: 20,
                              color: downloadIconColorFor(
                                context,
                                isDownloaded: isDownloaded,
                                isSmart: ref.watch(
                                  downloadsProvider.select(
                                    (s) =>
                                        s.items[episode.id]?.isSmart ?? false,
                                  ),
                                ),
                              ),
                            ),
                      tooltip: downloadTooltipFor(
                        isDownloaded: isDownloaded,
                        isSmart: ref.watch(
                          downloadsProvider.select(
                            (s) => s.items[episode.id]?.isSmart ?? false,
                          ),
                        ),
                        isDownloading: dlProgress != null,
                        l10n: l10n,
                      ),
                      onPressed: () => unawaited(
                        handleTrackDownloadTap(context, ref, episode),
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        isHiddenFromInbox
                            ? Icons.inbox_outlined
                            : Icons.inbox_rounded,
                        size: 20,
                        color: isHiddenFromInbox
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                      ),
                      tooltip: isHiddenFromInbox
                          ? l10n.playerAddToInbox
                          : l10n.playerRemoveFromInbox,
                      onPressed: () async {
                        await setPodcastEpisodeInInbox(
                          ref,
                          episode.id,
                          isHiddenFromInbox,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PodcastSettingsSheet extends StatefulWidget {
  const _PodcastSettingsSheet({
    required this.title,
    required this.initialAutoInbox,
    required this.initialDisableAdSkip,
    required this.initialSpeed,
    required this.onSave,
    this.onKeepLatest3,
    this.onClearInbox,
  });

  final String title;
  final bool initialAutoInbox;
  final bool initialDisableAdSkip;
  final double initialSpeed;
  final Future<void> Function({
    required bool autoAddToInbox,
    required bool disableAdSkip,
    required double defaultSpeed,
  })
  onSave;
  final Future<void> Function()? onKeepLatest3;
  final Future<void> Function()? onClearInbox;

  @override
  State<_PodcastSettingsSheet> createState() => _PodcastSettingsSheetState();
}

class _PodcastSettingsSheetState extends State<_PodcastSettingsSheet> {
  late bool _autoInbox;
  late bool _disableAdSkip;
  late double _speed;
  late final TextEditingController _speedCtrl;

  @override
  void initState() {
    super.initState();
    _autoInbox = widget.initialAutoInbox;
    _disableAdSkip = widget.initialDisableAdSkip;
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
        disableAdSkip: _disableAdSkip,
        defaultSpeed: _speed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    return MediaQuery.removePadding(
      context: context,
      removeLeft: true,
      removeRight: true,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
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
                  l10n.podcastSettingsTitle(widget.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              SwitchListTile(
                title: Text(l10n.podcastAutoAddInboxTitle),
                value: _autoInbox,
                onChanged: (v) {
                  setState(() => _autoInbox = v);
                  _save();
                },
              ),
              SwitchListTile(
                title: Text(l10n.podcastDontAnalyzeAdsTitle),
                subtitle: Text(l10n.podcastDontAnalyzeAdsSubtitle),
                value: _disableAdSkip,
                onChanged: (v) {
                  setState(() => _disableAdSkip = v);
                  _save();
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.podcastDefaultSpeed,
                            style: const TextStyle(fontWeight: FontWeight.w600),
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
                    if (widget.onKeepLatest3 != null ||
                        widget.onClearInbox != null) ...[
                      const Divider(height: 20),
                      Row(
                        children: [
                          if (widget.onKeepLatest3 != null)
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  Navigator.pop(context);
                                  await widget.onKeepLatest3!();
                                },
                                child: Text(l10n.podcastKeepLatest3),
                              ),
                            ),
                          if (widget.onKeepLatest3 != null &&
                              widget.onClearInbox != null)
                            const SizedBox(width: 10),
                          if (widget.onClearInbox != null)
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  Navigator.pop(context);
                                  await widget.onClearInbox!();
                                },
                                child: Text(l10n.podcastClearInbox),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
