import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/plugin/janthina_plugin_client.dart';
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/liquid_glass.dart';

/// Human-readable description of what a mix aims for and how it scores tracks.
class MixGuide {
  const MixGuide({
    required this.summary,
    required this.goal,
    required this.howItWorks,
    required this.metrics,
  });

  final String summary;
  final String goal;
  final String howItWorks;
  final List<String> metrics;
}

MixGuide mixGuideFor(String mixId) {
  final key = mixId.trim().toLowerCase();
  return switch (key) {
    'supermix' || 'my-mix' => const MixGuide(
      summary: 'Your all-around personal mix blending recent favorites, classics, and rediscoveries.',
      goal: 'Give you an effortless queue that always sounds like you without repeating the same handful of songs.',
      howItWorks: 'Balances three slices (~35% favorites, ~15% rediscoveries, ~50% recent rotation) across up to 50 tracks with artist spacing and a slight cooldown on songs played in the last 48 hours.',
      metrics: [
        'Affinity (plays, favorites, early-skip penalty)',
        'Recency (recent listening)',
        'Context (seasonal & annual boosts)',
        'Artist spacing',
      ],
    ),
    'discover' => const MixGuide(
      summary: 'Unplayed songs from albums and genres aligned with your taste.',
      goal: 'Surface fresh tracks already in your library that you have not explored yet.',
      howItWorks: 'Learns your top 4 genres from played/favorited music, then selects tracks with 0–1 plays from albums you have barely touched.',
      metrics: [
        'Top genre match (50%)',
        'Unplayed album bonus (30%)',
        'Zero-play bonus (20%)',
        'Artist spacing',
      ],
    ),
    'forgotten-favorites' => const MixGuide(
      summary: 'Songs you loved or played heavily that have been resting for over 60 days.',
      goal: 'Bring back high-affinity favorites you have not heard in a while.',
      howItWorks: 'Filters to favorites or tracks with 8+ plays whose last play was more than 60 days ago, ranked by affinity.',
      metrics: [
        'Affinity (plays + favorite bonus − early skips)',
        'Time since last play (>60 days)',
      ],
    ),
    'deep-cuts' => const MixGuide(
      summary: 'Overlooked tracks from albums you already enjoy.',
      goal: 'Help you hear the rest of albums where you normally only play a couple of singles.',
      howItWorks: 'Looks for tracks with 0–1 plays on albums where at least 2 other tracks have already been played.',
      metrics: [
        'Other played tracks on the same album (70%)',
        'Zero-play bonus (30%)',
      ],
    ),
    'recently-added' => const MixGuide(
      summary:
          'Fresh additions from the last 30 days that you have barely played.',
      goal: 'Make sure new music you add to Jellyfin actually gets heard.',
      howItWorks: 'Pulls tracks added within the past 30 days with 3 or fewer plays, sorted newest first.',
      metrics: ['Date added (last 30 days)', 'Low play count (≤3 plays)'],
    ),
    'on-repeat' => const MixGuide(
      summary: 'The songs you keep coming back to right now.',
      goal: 'Keep your current rotation one tap away.',
      howItWorks: 'Selects tracks with at least 2 plays and weights recent listening heavily over older history.',
      metrics: ['Recency (65%)', 'Affinity (35%)'],
    ),
    'chill' ||
    'energize' ||
    'focus' ||
    'workout' ||
    'sad' ||
    'late-night' => MixGuide(
      summary:
          'A mood-matched mix tuned for a "$key" vibe using audio analysis and library metadata.',
      goal: 'Match the energy and atmosphere you asked for while keeping your taste front and center.',
      howItWorks: 'Queries AudioMuse-AI CLAP text search when available, reserving ~15% discovery slots. If AudioMuse is unavailable, falls back to genre/tag keyword matching across your library.',
      metrics: [
        'Mood / CLAP similarity (45–55%)',
        'Affinity (35–45%)',
        '48h recent-play cooldown',
        'Artist spacing',
      ],
    ),
    'kids-favorites' => const MixGuide(
      summary:
          'The top songs from your Kids lane based on plays and favorites.',
      goal: 'Keep kids music strictly separated from adult mixes while ranking fairly inside its own lane.',
      howItWorks: 'Restricts strictly to tracks tagged/classified as Kids and normalizes affinity independently from adult plays.',
      metrics: ['Kids-lane affinity', 'Artist spacing'],
    ),
    'kids-dance' => const MixGuide(
      summary: 'Upbeat, high-energy songs strictly from your Kids library.',
      goal: 'Power dance time without mixing in adult tracks.',
      howItWorks: 'Uses AudioMuse mood search (with genre/tag fallback) inside the Kids lane only.',
      metrics: ['Mood / energy match', 'Kids-lane affinity'],
    ),
    'kids-bedtime' => const MixGuide(
      summary: 'Calm, gentle tracks strictly from your Kids library.',
      goal: 'Create a quiet wind-down queue inside the Kids lane.',
      howItWorks: 'Uses AudioMuse mood search (with genre/tag fallback) inside the Kids lane only.',
      metrics: ['Calm / lullaby match', 'Kids-lane affinity'],
    ),
    'christmas' || 'kids-christmas' => const MixGuide(
      summary: 'Holiday favorites available during your configured Christmas window.',
      goal: 'Surface festive tracks seasonally while keeping them out of regular rotation the rest of the year.',
      howItWorks: 'Requires the Christmas tag (and Kids tag for Kids Christmas) and ranks by affinity plus seasonal context.',
      metrics: ['Affinity (80%)', 'Seasonal context (20%)'],
    ),
    _ => const MixGuide(
      summary: 'A personalized mix generated from your Jellyfin listening history and library.',
      goal: 'Build a balanced, non-repetitive queue tailored to your taste.',
      howItWorks: 'Scores eligible tracks using listening history, recency, context, and artist spacing up to 50 tracks.',
      metrics: ['Affinity', 'Recency', 'Context', 'Artist spacing'],
    ),
  };
}

/// Explainability Inspector ("Why this mix?") displaying guide, Funnel,
/// Included Tracks, and Dropped/Rejected candidates from `?debug=true`.
Future<void> showMixInspectorSheet(
  BuildContext context, {
  required MixRoute route,
  required String mixTitle,
  SmartMixResult? selection,
  bool locallyFiltered = false,
}) async {
  if (!route.recommendation) return;
  final liquidGlass = readLiquidGlassUiFromContext(context);
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: liquidGlass
        ? AppTheme.transparent
        : Theme.of(context).colorScheme.surfaceContainerLow,
    elevation: liquidGlass ? 0 : null,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => LiquidGlassSheetContainer(
      enabled: liquidGlass,
      child: _MixInspectorBody(
        route: route,
        mixTitle: mixTitle,
        selection: selection,
        locallyFiltered: locallyFiltered,
      ),
    ),
  );
}

final _mixReportProvider = FutureProvider.autoDispose
    .family<MixDebugReport?, ({MixRoute route, SmartMixResult? selection})>((
      ref,
      request,
    ) async {
      final session = ref.watch(authProvider);
      final offline = ref.watch(settingsProvider.select((s) => s.offlineMode));
      if (session == null || offline) return null;
      final client = ref.watch(janthinaPluginClientProvider);
      final selection =
          request.selection ??
          await ref.watch(
            smartMixProvider((route: request.route, refresh: false)).future,
          );
      if (!ref.mounted || selection == null) return null;
      return client.getMixDebugReport(request.route.id, selection: selection);
    });

class _MixInspectorBody extends ConsumerWidget {
  const _MixInspectorBody({
    required this.route,
    required this.mixTitle,
    required this.selection,
    required this.locallyFiltered,
  });

  final MixRoute route;
  final String mixTitle;
  final SmartMixResult? selection;
  final bool locallyFiltered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = watchLiquidGlassUi(ref);
    final reportAsync = ref.watch(
      _mixReportProvider((route: route, selection: selection)),
    );
    return SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: !liquidGlass,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: DefaultTabController(
          length: 3,
          child: Column(
            children: [
              if (!liquidGlass) ...[
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  liquidGlass ? 10 : 14,
                  20,
                  6,
                ),
                child: Row(
                  children: [
                    Icon(Icons.query_stats_rounded, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.inspectorWhyTitle(mixTitle),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TabBar(
                tabs: [
                  Tab(text: l10n.inspectorTabFunnel),
                  Tab(text: l10n.inspectorTabIncluded),
                  Tab(text: l10n.inspectorTabDropped),
                ],
              ),
              if (locallyFiltered)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(l10n.inspectorLocallyFilteredNote),
                ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    if (reportAsync.isLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final report = reportAsync.value;
                    if (report == null) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            l10n.inspectorNoReport,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      );
                    }
                    return TabBarView(
                      children: [
                        _FunnelTab(
                          report: report,
                          guide: mixGuideFor(route.id),
                        ),
                        _IncludedTab(report: report),
                        _DroppedTab(report: report),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FunnelTab extends StatelessWidget {
  const _FunnelTab({required this.report, required this.guide});

  final MixDebugReport report;
  final MixGuide guide;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final liquidGlass = readLiquidGlassUiFromContext(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        LiquidGlassCard(
          enabled: liquidGlass,
          enableBlur: false,
          radius: 14,
          fallbackColor: scheme.surfaceContainerHigh,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.inspectorWhatMixGoingFor,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(guide.goal, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              Text(
                l10n.inspectorHowItAchieves,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                guide.howItWorks,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.inspectorMetricsEvaluated,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in guide.metrics)
                    if (liquidGlass)
                      LiquidGlassSurface(
                        radius: 999,
                        variant: LiquidGlassVariant.clear,
                        enableBlur: false,
                        enableShadow: false,
                        tintColor: scheme.primary,
                        tintOpacity: 0.14,
                        borderColor: scheme.primary.withValues(alpha: 0.35),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          m,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : scheme.primary,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          m,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _StatRow(
          label: l10n.inspectorRecipe,
          value: report.recipe.isEmpty ? l10n.commonUnavailable : report.recipe,
        ),
        _StatRow(
          label: l10n.inspectorLane,
          value: report.lane.isEmpty
              ? l10n.commonUnavailable
              : report.lane.toUpperCase(),
        ),
        _StatRow(
          label: l10n.inspectorActiveTags,
          value: report.activeTags.join(', '),
        ),
        if (report.audioMuseQuery != null && report.audioMuseQuery!.isNotEmpty)
          _StatRow(
            label: l10n.inspectorAudioMuseQuery,
            value: report.audioMuseQuery!,
          ),
        _StatRow(
          label: l10n.inspectorGenerationTime,
          value: report.generationTimeMs == null
              ? l10n.commonUnavailable
              : l10n.inspectorGenerationTimeMs(report.generationTimeMs!),
        ),
        const Divider(height: 28),
        Text(
          l10n.inspectorCandidateFunnel,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        _FunnelBar(
          label: l10n.inspectorFetched,
          count: report.fetchedCount,
          maxCount: report.fetchedCount,
          color: scheme.surfaceContainerHighest,
        ),
        const SizedBox(height: 8),
        _FunnelBar(
          label: l10n.inspectorFiltered,
          count: report.filteredCount,
          maxCount: report.fetchedCount,
          color: scheme.secondaryContainer,
        ),
        const SizedBox(height: 8),
        _FunnelBar(
          label: l10n.inspectorSelected,
          count: report.selectedCount,
          maxCount: report.fetchedCount,
          color: scheme.primary,
        ),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _FunnelBar extends StatelessWidget {
  const _FunnelBar({
    required this.label,
    required this.count,
    required this.maxCount,
    required this.color,
  });

  final String label;
  final int? count;
  final int? maxCount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final frac = count != null && maxCount != null && maxCount! > 0
        ? (count! / maxCount!).clamp(0.0, 1.0)
        : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            Text(
              count?.toString() ?? l10nOf(context).commonUnavailable,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (count != null && maxCount != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 8,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
      ],
    );
  }
}

class _IncludedTab extends StatelessWidget {
  const _IncludedTab({required this.report});
  final MixDebugReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    if (report.includedTracks.isEmpty) {
      return Center(child: Text(l10n.inspectorNoTrackBreakdown));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: report.includedTracks.length,
      itemBuilder: (context, i) {
        final t = report.includedTracks[i];
        return ListTile(
          dense: true,
          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${t.artist} · ${t.slice.isEmpty ? l10n.commonUnavailable : t.slice}\nCLAP ${t.clapSim?.toStringAsFixed(2) ?? l10n.commonUnavailable} · Affinity ${t.affinity?.toStringAsFixed(2) ?? l10n.commonUnavailable} · Recency ${t.recency?.toStringAsFixed(2) ?? l10n.commonUnavailable} · Context ${t.context?.toStringAsFixed(2) ?? l10n.commonUnavailable}',
            style: const TextStyle(
              fontSize: 11,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          isThreeLine: true,
          trailing: Text(
            t.score?.toStringAsFixed(2) ?? l10n.commonUnavailable,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        );
      },
    );
  }
}

/// Explains why each item in the Home `For You` grid was chosen and ranked.
Future<void> showForYouInspectorSheet(
  BuildContext context, {
  String? mood,
  String? moodLabel,
}) async {
  final liquidGlass = readLiquidGlassUiFromContext(context);
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: liquidGlass
        ? AppTheme.transparent
        : Theme.of(context).colorScheme.surfaceContainerLow,
    elevation: liquidGlass ? 0 : null,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => LiquidGlassSheetContainer(
      enabled: liquidGlass,
      child: _ForYouInspectorBody(mood: mood, moodLabel: moodLabel),
    ),
  );
}

final _forYouDebugProvider = FutureProvider.autoDispose
    .family<SpeedDialResponse?, String?>((ref, mood) async {
      final session = ref.watch(authProvider);
      final offline = ref.watch(settingsProvider.select((s) => s.offlineMode));
      if (session == null || offline) return null;
      final settings = ref.read(settingsProvider);
      return ref
          .read(janthinaPluginClientProvider)
          .getSpeedDial(
            mood: mood,
            kidsQuota: settings.kidsSpeedDialQuota,
            christmasWindow: settings.christmasWindowParam,
            debug: true,
          );
    });

class _ForYouInspectorBody extends ConsumerWidget {
  const _ForYouInspectorBody({this.mood, this.moodLabel});

  final String? mood;
  final String? moodLabel;

  String _rankReason(SpeedDialTile tile, int rank) {
    if (tile.isMix) {
      final guide = mixGuideFor(tile.mixId ?? '');
      return '#$rank mix (${tile.badge ?? 'MIX'}, ${tile.lane} lane). ${guide.goal}';
    }
    return '#$rank song anchor (${tile.lane} lane). Selected for high combined Affinity (40%), Recency (25%), and Context (20%) with a fatigue cooldown (−15%) and 1-tile-per-artist diversity.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = watchLiquidGlassUi(ref);
    final title = moodLabel != null
        ? l10n.inspectorForYouMoodTitle(moodLabel!)
        : l10n.inspectorForYouTitle;
    final debugAsync = ref.watch(_forYouDebugProvider(mood));

    return SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: !liquidGlass,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: DefaultTabController(
          length: 3,
          child: Column(
            children: [
              if (!liquidGlass) ...[
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  liquidGlass ? 10 : 14,
                  20,
                  6,
                ),
                child: Row(
                  children: [
                    Icon(Icons.query_stats_rounded, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TabBar(
                tabs: [
                  Tab(text: l10n.inspectorTabHowItWorks),
                  Tab(text: l10n.inspectorTabRanked),
                  Tab(text: l10n.inspectorTabDropped),
                ],
              ),
              Expanded(
                child: debugAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(l10n.inspectorLoadError('$e')),
                    ),
                  ),
                  data: (res) {
                    if (res == null) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            l10n.inspectorOfflineUnavailable,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      );
                    }
                    final report = res.debug;
                    return TabBarView(
                      children: [
                        ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            LiquidGlassCard(
                              enabled: liquidGlass,
                              enableBlur: false,
                              radius: 14,
                              fallbackColor: scheme.surfaceContainerHigh,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.inspectorGoalHeading,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.inspectorForYouGoalBody,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    l10n.inspectorRankingRulesHeading,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.inspectorRankingRulesBody(
                                      res.kidsQuota,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: scheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (report != null) ...[
                              const SizedBox(height: 16),
                              _StatRow(
                                label: l10n.inspectorRecipe,
                                value: report.recipe,
                              ),
                              _StatRow(
                                label: l10n.inspectorLane,
                                value: report.lane.toUpperCase(),
                              ),
                              _StatRow(
                                label: l10n.inspectorActiveTags,
                                value: report.activeTags.join(', '),
                              ),
                              _StatRow(
                                label: l10n.inspectorGenerationTime,
                                value: l10n.inspectorGenerationTimeMs(
                                  report.generationTimeMs ?? 0,
                                ),
                              ),
                              const Divider(height: 24),
                              _FunnelBar(
                                label: l10n.inspectorFetched,
                                count: report.fetchedCount,
                                maxCount: report.fetchedCount,
                                color: scheme.surfaceContainerHighest,
                              ),
                              const SizedBox(height: 8),
                              _FunnelBar(
                                label: l10n.inspectorFiltered,
                                count: report.filteredCount,
                                maxCount: report.fetchedCount,
                                color: scheme.secondaryContainer,
                              ),
                              const SizedBox(height: 8),
                              _FunnelBar(
                                label: l10n.inspectorSelected,
                                count: report.selectedCount,
                                maxCount: report.fetchedCount,
                                color: scheme.primary,
                              ),
                            ],
                          ],
                        ),
                        res.tiles.isEmpty
                            ? Center(child: Text(l10n.inspectorNoSuggestions))
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                itemCount: res.tiles.length,
                                itemBuilder: (context, i) {
                                  final tile = res.tiles[i];
                                  return ListTile(
                                    leading: CircleAvatar(
                                      radius: 14,
                                      backgroundColor: scheme.primaryContainer,
                                      child: Text(
                                        '${i + 1}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: scheme.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      tile.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      _rankReason(tile, i + 1),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    isThreeLine: true,
                                    trailing: Text(
                                      tile.score.toStringAsFixed(2),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: scheme.primary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                        report == null || report.droppedCandidates.isEmpty
                            ? Center(child: Text(l10n.inspectorNoDropped))
                            : _DroppedTab(report: report),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DroppedTab extends StatelessWidget {
  const _DroppedTab({required this.report});
  final MixDebugReport report;

  @override
  Widget build(BuildContext context) {
    if (report.droppedCandidates.isEmpty) {
      return Center(child: Text(l10nOf(context).inspectorNoDropped));
    }
    final scheme = Theme.of(context).colorScheme;
    final liquidGlass = readLiquidGlassUiFromContext(context);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: report.droppedCandidates.length,
      itemBuilder: (context, i) {
        final d = report.droppedCandidates[i];
        return ListTile(
          dense: true,
          title: Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            d.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: liquidGlass
              ? LiquidGlassSurface(
                  radius: 999,
                  variant: LiquidGlassVariant.clear,
                  enableBlur: false,
                  enableShadow: false,
                  tintColor: scheme.error,
                  tintOpacity: 0.18,
                  borderColor: scheme.error.withValues(alpha: 0.42),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    d.reason,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: scheme.error,
                    ),
                  ),
                )
              : Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    d.reason,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
        );
      },
    );
  }
}
