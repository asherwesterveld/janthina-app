import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/plugin/janthina_plugin_client.dart';
import '../../../core/providers/app_providers.dart';

/// Explainability Inspector ("Why this mix?") displaying Funnel, Included Tracks,
/// and Dropped/Rejected candidates from `?debug=true`.
Future<void> showMixInspectorSheet(
  BuildContext context, {
  required MixRoute route,
  required String mixTitle,
  SmartMixResult? selection,
  bool locallyFiltered = false,
}) async {
  if (!route.recommendation) return;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _MixInspectorBody(
      route: route,
      mixTitle: mixTitle,
      selection: selection,
      locallyFiltered: locallyFiltered,
    ),
  );
}

final _mixReportProvider = FutureProvider.autoDispose.family<
    MixDebugReport?, ({MixRoute route, SmartMixResult? selection})>(
  (ref, request) async {
    final session = ref.watch(authProvider);
    final offline = ref.watch(settingsProvider.select((s) => s.offlineMode));
    if (session == null || offline) return null;
    final client = ref.watch(janthinaPluginClientProvider);
    final selection = request.selection ?? await ref.watch(
      smartMixProvider((route: request.route, refresh: false)).future,
    );
    if (!ref.mounted || selection == null) return null;
    return client.getMixDebugReport(request.route.id, selection: selection);
  },
);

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
    final scheme = Theme.of(context).colorScheme;
    final reportAsync = ref.watch(_mixReportProvider((route: route, selection: selection)));
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: DefaultTabController(
          length: 3,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Row(
                  children: [
                    Icon(Icons.query_stats_rounded, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Why "$mixTitle"?',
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
              const TabBar(
                tabs: [
                  Tab(text: 'Funnel'),
                  Tab(text: 'Included'),
                  Tab(text: 'Dropped'),
                ],
              ),
              if (locallyFiltered)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('This report shows the server selection before local dislikes.'),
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
                            'No report is available for this exact mix selection.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      );
                    }
                    return TabBarView(
                      children: [
                        _FunnelTab(report: report),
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
  const _FunnelTab({required this.report});

  final MixDebugReport report;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _StatRow(label: 'Recipe', value: report.recipe.isEmpty ? 'Unavailable' : report.recipe),
        _StatRow(label: 'Lane', value: report.lane.isEmpty ? 'Unavailable' : report.lane.toUpperCase()),
        _StatRow(label: 'Active Tags', value: report.activeTags.join(', ')),
        if (report.audioMuseQuery != null && report.audioMuseQuery!.isNotEmpty)
          _StatRow(label: 'AudioMuse Query', value: report.audioMuseQuery!),
        _StatRow(
          label: 'Generation Time',
          value: report.generationTimeMs == null ? 'Unavailable' : '${report.generationTimeMs} ms',
        ),
        const Divider(height: 28),
        Text(
          'Candidate Funnel',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 12),
        _FunnelBar(
          label: 'Fetched',
          count: report.fetchedCount,
          maxCount: report.fetchedCount,
          color: scheme.surfaceContainerHighest,
        ),
        const SizedBox(height: 8),
        _FunnelBar(
          label: 'Filtered',
          count: report.filteredCount,
          maxCount: report.fetchedCount,
          color: scheme.secondaryContainer,
        ),
        const SizedBox(height: 8),
        _FunnelBar(
          label: 'Selected',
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
          SizedBox(
            width: 126,
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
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
        ? (count! / maxCount!).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            Text(
              count?.toString() ?? 'Unavailable',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (count != null && maxCount != null) ClipRRect(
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
    if (report.includedTracks.isEmpty) {
      return const Center(child: Text('No track breakdown available.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: report.includedTracks.length,
      itemBuilder: (context, i) {
        final t = report.includedTracks[i];
        return ListTile(
          dense: true,
          title: Text(
            t.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${t.artist} · ${t.slice.isEmpty ? 'Unavailable' : t.slice}\nCLAP ${t.clapSim?.toStringAsFixed(2) ?? 'Unavailable'} · Affinity ${t.affinity?.toStringAsFixed(2) ?? 'Unavailable'} · Recency ${t.recency?.toStringAsFixed(2) ?? 'Unavailable'} · Context ${t.context?.toStringAsFixed(2) ?? 'Unavailable'}',
            style: const TextStyle(
              fontSize: 11,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          isThreeLine: true,
          trailing: Text(
            t.score?.toStringAsFixed(2) ?? 'Unavailable',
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

class _DroppedTab extends StatelessWidget {
  const _DroppedTab({required this.report});
  final MixDebugReport report;

  @override
  Widget build(BuildContext context) {
    if (report.droppedCandidates.isEmpty) {
      return const Center(child: Text('No dropped candidates recorded.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: report.droppedCandidates.length,
      itemBuilder: (context, i) {
        final d = report.droppedCandidates[i];
        return ListTile(
          dense: true,
          title: Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(d.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              d.reason,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
          ),
        );
      },
    );
  }
}
