import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/plugin/janthina_plugin_client.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';

class MediaRequestsScreen extends ConsumerStatefulWidget {
  const MediaRequestsScreen({super.key});

  @override
  ConsumerState<MediaRequestsScreen> createState() =>
      _MediaRequestsScreenState();
}

class _MediaRequestsScreenState extends ConsumerState<MediaRequestsScreen> {
  late Future<List<MediaRequestItem>> _future;
  String _filter = 'all';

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

  Future<void> _openRequestDialog({MediaRequestItem? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final artistCtrl = TextEditingController(text: existing?.artist ?? '');
    final albumCtrl = TextEditingController(text: existing?.album ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dL10n = l10nOf(ctx);
        return AlertDialog(
          title: Text(
            existing == null ? dL10n.requestsNew : dL10n.requestsEdit,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: dL10n.requestsTitleRequired,
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: artistCtrl,
                  decoration: InputDecoration(
                    labelText: dL10n.requestsArtistLabel,
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: albumCtrl,
                  decoration: InputDecoration(
                    labelText: dL10n.requestsAlbumLabel,
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(
                    labelText: dL10n.requestsNotesLabel,
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(dL10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: Text(dL10n.commonSave),
            ),
          ],
        );
      },
    );

    if (saved == true && mounted) {
      final plugin = ref.read(janthinaPluginClientProvider);
      if (existing == null) {
        await plugin.submitMediaRequest(
          title: titleCtrl.text.trim(),
          artist: artistCtrl.text.trim(),
          album: albumCtrl.text.trim().isEmpty ? null : albumCtrl.text.trim(),
          notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
        );
      } else {
        await plugin.updateMediaRequest(
          existing.id,
          title: titleCtrl.text.trim(),
          artist: artistCtrl.text.trim(),
          album: albumCtrl.text.trim(),
          notes: notesCtrl.text.trim(),
        );
      }
      if (mounted) _reload();
    }

    titleCtrl.dispose();
    artistCtrl.dispose();
    albumCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.requestsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.requestsRefreshTooltip,
            onPressed: _reload,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => unawaited(_openRequestDialog()),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.commonRequest),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (final entry in [
                  ('all', l10n.commonAll),
                  ('pending', l10n.requestsPending),
                  ('fulfilled', l10n.requestsFulfilled),
                ]) ...[
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _filter == entry.$1,
                    onSelected: (_) => setState(() => _filter = entry.$1),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<MediaRequestItem>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(l10n.requestsLoadError('${snap.error}')),
                          const SizedBox(height: 12),
                          FilledButton.tonal(
                            onPressed: _reload,
                            child: Text(l10n.commonRetry),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final all = snap.data ?? const [];
                final items = all.where((r) {
                  if (_filter == 'pending') return !r.isFulfilled;
                  if (_filter == 'fulfilled') return r.isFulfilled;
                  return true;
                }).toList();

                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      all.isEmpty
                          ? l10n.requestsEmptyAll
                          : l10n.requestsEmptyFiltered(
                              _filter == 'pending'
                                  ? l10n.requestsPending.toLowerCase()
                                  : l10n.requestsFulfilled.toLowerCase(),
                            ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    final fulfilled = item.isFulfilled;
                    return Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  if (item.artist.isNotEmpty ||
                                      (item.album?.isNotEmpty ?? false))
                                    Text(
                                      [
                                        if (item.artist.isNotEmpty) item.artist,
                                        if (item.album?.isNotEmpty ?? false)
                                          item.album!,
                                      ].join(' • '),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  if (item.notes != null &&
                                      item.notes!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        item.notes!,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: fulfilled
                                          ? AppTheme.statusSuccess.withValues(
                                              alpha: 0.2,
                                            )
                                          : scheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      fulfilled
                                          ? l10n.requestsFulfilled
                                          : l10n.requestsPending,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: fulfilled
                                            ? AppTheme.statusSuccess
                                            : scheme.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.commonEdit,
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  unawaited(_openRequestDialog(existing: item)),
                            ),
                            IconButton(
                              tooltip: l10n.commonDelete,
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () async {
                                await ref
                                    .read(janthinaPluginClientProvider)
                                    .deleteMediaRequest(item.id);
                                if (mounted) _reload();
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
