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
import '../../theme/adaptive_layout.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/detail_shared_widgets.dart';
import '../../widgets/edge_safe_dismissible.dart';
import '../../widgets/external_links.dart';
import '../../widgets/liquid_glass.dart';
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

    if (ref.read(settingsProvider).offlineMode) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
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
    final storage = ref.read(appStorageProvider);
    final cfg = await db.getShowSettings(widget.show.feedUrl);
    if (!mounted) return;
    final speed = cfg.defaultSpeed.clamp(0.5, 3.0);
    final liquidGlass = readLiquidGlassUi(ref);

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        constraints: modalSheetConstraints(context),
        backgroundColor: liquidGlass ? AppTheme.transparent : null,
        elevation: liquidGlass ? 0 : null,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => LiquidGlassSheetContainer(
          enabled: liquidGlass,
          child: _PodcastSettingsSheet(
            liquidGlass: liquidGlass,
            title: widget.show.title,
            initialAutoInbox: cfg.autoAddToInbox,
            initialDisableAdSkip: storage.isAdSkipDisabledForFeed(
              widget.show.feedUrl,
            ),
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
                  await storage.setAdSkipDisabledForFeed(
                    widget.show.feedUrl,
                    disableAdSkip,
                  );
                  if (mounted) ref.invalidate(podcastInboxProvider);
                },
            onKeepLatest3: () async {
              await db.clearShowInbox(widget.show.feedUrl, keepLatest: 3);
              if (!mounted) return;
              ref.invalidate(podcastInboxProvider);
              showAppToast(context, ref, l10nOf(context).podcastKeepLatest3Toast);
            },
            onClearInbox: () async {
              await db.clearShowInbox(widget.show.feedUrl);
              if (!mounted) return;
              ref.invalidate(podcastInboxProvider);
              showAppToast(
                context,
                ref,
                l10nOf(context).podcastClearedInboxToast,
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final subs = ref.watch(podcastsProvider);
    final isSubscribed = subs.any((s) => s.feedUrl == widget.show.feedUrl);
    final episodeStates = ref.watch(episodeStatesProvider).value ?? const {};
    final inboxList =
        ref.watch(podcastInboxProvider).value ?? const <AudioTrack>[];
    final inboxIds = {for (final e in inboxList) e.id};
    final downloads = _filter == _EpisodeFilter.downloaded
        ? ref.watch(downloadsProvider)
        : null;
    final displayShow = _showMeta ?? widget.show;
    final artUrl = displayShow.artworkUrl ?? widget.show.artworkUrl;
    final scheme = Theme.of(context).colorScheme;
    final artScheme = ref
        .watch(
          albumArtSchemeProvider((
            url: artUrl,
            brightness: Theme.of(context).brightness,
          )),
        )
        .value;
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
        _episodes.where((e) => downloads!.isDownloaded(e.id)).toList(),
    };

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0);

    final scrollView = CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 288 + 92 * (textScale - 1.0),
            pinned: true,
            backgroundColor: liquidGlass ? AppTheme.transparent : null,
            surfaceTintColor: liquidGlass ? AppTheme.transparent : null,
            leading: LiquidGlassBackButton(enabled: liquidGlass),
            actions: [
              if (liquidGlass)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: LiquidGlassActionGroup(
                    enabled: true,
                    children: [
                      LiquidGlassIconButton(
                        bare: true,
                        icon: Icons.tune_rounded,
                        tooltip: l10n.podcastSettingsTooltip,
                        onPressed: _showPodcastSettings,
                      ),
                      LiquidGlassIconButton(
                        bare: true,
                        icon: Icons.open_in_new_rounded,
                        tooltip: l10n.commonOpenInAnotherApp,
                        onPressed: () => showOpenInAnotherAppSheet(
                          context,
                          '${displayShow.title} ${displayShow.author}',
                          kind: MediaKind.podcast,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                LiquidGlassIconButton(
                  enabled: false,
                  icon: Icons.tune_rounded,
                  tooltip: l10n.podcastSettingsTooltip,
                  onPressed: _showPodcastSettings,
                ),
                LiquidGlassIconButton(
                  enabled: false,
                  icon: Icons.open_in_new_rounded,
                  tooltip: l10n.commonOpenInAnotherApp,
                  onPressed: () => showOpenInAnotherAppSheet(
                    context,
                    '${displayShow.title} ${displayShow.author}',
                    kind: MediaKind.podcast,
                  ),
                ),
              ],
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: liquidGlass
                    ? null
                    : BoxDecoration(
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
                          ? LiquidGlassButton(
                              enabled: liquidGlass,
                              style: LiquidGlassButtonStyle.tonal,
                              expand: true,
                              onPressed: () => unawaited(
                                ref
                                    .read(podcastsProvider.notifier)
                                    .unsubscribe(widget.show.feedUrl),
                              ),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(l10n.menuSubscribed),
                            )
                          : LiquidGlassButton(
                              enabled: liquidGlass,
                              expand: true,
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
                    LiquidGlassButton(
                      enabled: liquidGlass,
                      style: LiquidGlassButtonStyle.tonal,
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
                          child: liquidGlass
                              ? LiquidGlassPill(
                                  label: label,
                                  selected: _filter == f,
                                  onTap: () => setState(() => _filter = f),
                                )
                              : ChoiceChip(
                                  label: Text(label),
                                  selected: _filter == f,
                                  onSelected: (_) =>
                                      setState(() => _filter = f),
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
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.playerBottomClearance +
                    MediaQuery.paddingOf(context).bottom,
              ),
              sliver: SliverList.separated(
                itemCount: filteredEpisodes.length,
                separatorBuilder: (_, _) => const Divider(height: 16),
                itemBuilder: (context, index) {
                  final ep = filteredEpisodes[index];
                  final fullIdx = _episodes.indexWhere((e) => e.id == ep.id);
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
      );
    return Scaffold(
      body: liquidGlass
          ? DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.45, 0.80, 1.0],
                  colors: [
                    headerTint,
                    headerTint.withValues(alpha: 0.35),
                    scheme.surface.withValues(alpha: 0.94),
                    scheme.surface,
                  ],
                ),
              ),
              child: scrollView,
            )
          : scrollView,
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
    final livePos = ref.watch(
      resumePositionsProvider.select((a) => a.value?[episode.id]?.position),
    );
    final savedPos =
        livePos ??
        ref.read(audioHandlerProvider).getSavedResumePosition(episode.id);

    return EdgeSafeDismissible(
      key: ValueKey('pod_${episode.id}_$isHiddenFromInbox'),
      background: SwipeActionBackground(
        icon: Icons.check_circle_outline_rounded,
        label: isPlayed ? l10n.tileUnplayed : l10n.tilePlayed,
        color: AppTheme.statusSuccess,
        alignment: Alignment.centerLeft,
      ),
      secondaryBackground: SwipeActionBackground(
        icon: !isHiddenFromInbox ? Icons.inbox_outlined : Icons.inbox_rounded,
        label: !isHiddenFromInbox
            ? l10n.playerRemoveFromInbox
            : l10n.playerAddToInbox,
        color: !isHiddenFromInbox ? AppTheme.statusDanger : AppTheme.statusInfo,
        alignment: Alignment.centerRight,
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await db.setEpisodePlayed(episode.id, !isPlayed);
          return false;
        }
        await setPodcastEpisodeInInbox(ref, episode.id, isHiddenFromInbox);
        if (context.mounted) {
          final cL10n = l10nOf(context);
          final liquidGlass = readLiquidGlassUi(ref);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              buildLiquidGlassSnackBar(
                context,
                liquidGlass: liquidGlass,
                message: isHiddenFromInbox
                    ? cL10n.podcastAddedToInbox(episode.title)
                    : cL10n.podcastRemovedFromInbox(episode.title),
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
                    DownloadActionButton(
                      track: episode,
                      showActivePill: false,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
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
    required this.liquidGlass,
    required this.title,
    required this.initialAutoInbox,
    required this.initialDisableAdSkip,
    required this.initialSpeed,
    required this.onSave,
    this.onKeepLatest3,
    this.onClearInbox,
  });

  final bool liquidGlass;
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
        bottom: !widget.liquidGlass,
        left: false,
        right: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
            top: widget.liquidGlass ? 4 : 12,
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
                              child: LiquidGlassButton(
                                enabled: widget.liquidGlass,
                                style: LiquidGlassButtonStyle.outlined,
                                expand: true,
                                onPressed: () async {
                                  Navigator.pop(context);
                                  await widget.onKeepLatest3!();
                                },
                                label: Text(l10n.podcastKeepLatest3),
                              ),
                            ),
                          if (widget.onKeepLatest3 != null &&
                              widget.onClearInbox != null)
                            const SizedBox(width: 10),
                          if (widget.onClearInbox != null)
                            Expanded(
                              child: LiquidGlassButton(
                                enabled: widget.liquidGlass,
                                style: LiquidGlassButtonStyle.outlined,
                                expand: true,
                                onPressed: () async {
                                  Navigator.pop(context);
                                  await widget.onClearInbox!();
                                },
                                label: Text(l10n.podcastClearInbox),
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
