import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/plugin/janthina_plugin_client.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../widgets/liquid_glass.dart';

class ListeningStatsScreen extends ConsumerStatefulWidget {
  const ListeningStatsScreen({super.key});

  @override
  ConsumerState<ListeningStatsScreen> createState() =>
      _ListeningStatsScreenState();
}

class _ListeningStatsScreenState extends ConsumerState<ListeningStatsScreen> {
  String _period = 'month';
  Future<ListeningStatsResult?>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = ref
        .read(janthinaPluginClientProvider)
        .getListeningStats(period: _period);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(l10n.statsTitle),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: LiquidGlassSegmentedControl<String>(
              enabled: liquidGlass,
              segments: [
                LiquidGlassSegment(
                  value: 'month',
                  label: l10n.statsPeriodMonth,
                ),
                LiquidGlassSegment(value: 'year', label: l10n.statsPeriodYear),
                LiquidGlassSegment(value: 'all', label: l10n.statsPeriodAll),
              ],
              selected: _period,
              onChanged: (next) {
                setState(() {
                  _period = next;
                  _load();
                });
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<ListeningStatsResult?>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final stats = snap.data;
                if (stats == null || stats.totalPlays == 0) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.statsEmpty,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    setState(_load);
                    await _future;
                  },
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      120 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      if (stats.isPartialPeriod)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            l10n.statsPartialNote,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: LiquidGlassCard(
                              enabled: liquidGlass,
                              enableBlur: false,
                              radius: 14,
                              fallbackColor: Theme.of(context).cardTheme.color,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  Text(
                                    '${stats.totalPlays}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: scheme.primary,
                                        ),
                                  ),
                                  Text(l10n.statsTotalPlays),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: LiquidGlassCard(
                              enabled: liquidGlass,
                              enableBlur: false,
                              radius: 14,
                              fallbackColor: Theme.of(context).cardTheme.color,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  Text(
                                    '${stats.estimatedMinutes}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: scheme.primary,
                                        ),
                                  ),
                                  Text(l10n.statsTotalMinutes),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (stats.topTracks.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          l10n.statsTopTracks,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        for (var i = 0; i < stats.topTracks.length; i++)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                            title: Text(stats.topTracks[i].name),
                            trailing: Text('${stats.topTracks[i].plays}'),
                          ),
                      ],
                      if (stats.topArtists.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          l10n.statsTopArtists,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        for (var i = 0; i < stats.topArtists.length; i++)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                            title: Text(stats.topArtists[i].name),
                            trailing: Text('${stats.topArtists[i].plays}'),
                          ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
