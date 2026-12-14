import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/plugin/janthina_plugin_client.dart';
import '../../core/providers/app_providers.dart';

class MediaRequestsScreen extends ConsumerStatefulWidget {
  const MediaRequestsScreen({super.key});

  @override
  ConsumerState<MediaRequestsScreen> createState() =>
      _MediaRequestsScreenState();
}

class _MediaRequestsScreenState extends ConsumerState<MediaRequestsScreen> {
  late Future<List<MediaRequestItem>> _future;
  String _filter = 'all';
  bool _syncing = false;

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

  Future<void> _syncWithSheet() async {
    setState(() => _syncing = true);
    try {
      final updated = await ref
          .read(janthinaPluginClientProvider)
          .syncMediaRequestsWithSheet();
      if (!mounted) return;
      setState(() {
        _future = Future.value(updated);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Synced requests with Google Sheet')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sheet sync failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _openRequestDialog({MediaRequestItem? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final artistCtrl = TextEditingController(text: existing?.artist ?? '');
    final albumCtrl = TextEditingController(text: existing?.album ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'New Request' : 'Edit Request'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title *'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: artistCtrl,
                decoration: const InputDecoration(labelText: 'Artist'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: albumCtrl,
                decoration: const InputDecoration(labelText: 'Album'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes (edition, quality, etc.)',
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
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
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Media Requests'),
        actions: [
          IconButton(
            icon: _syncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
            tooltip: 'Sync with Google Sheet',
            onPressed: _syncing ? null : _syncWithSheet,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => unawaited(_openRequestDialog()),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Request'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (final entry in const [
                  ('all', 'All'),
                  ('pending', 'Pending'),
                  ('fulfilled', 'Fulfilled'),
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
                          Text('Error loading requests: ${snap.error}'),
                          const SizedBox(height: 12),
                          FilledButton.tonal(
                            onPressed: _reload,
                            child: const Text('Retry'),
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
                          ? 'No requests yet.\nTap + Request or request unowned music in Search.'
                          : 'No $_filter requests.',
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
                                          ? Colors.green.withValues(alpha: 0.2)
                                          : scheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      fulfilled ? 'Fulfilled' : 'Pending',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: fulfilled
                                            ? Colors.greenAccent
                                            : scheme.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: fulfilled
                                  ? 'Reopen request'
                                  : 'Mark fulfilled',
                              icon: Icon(
                                fulfilled
                                    ? Icons.check_circle_rounded
                                    : Icons.check_circle_outline_rounded,
                                color: fulfilled ? Colors.greenAccent : null,
                              ),
                              onPressed: () async {
                                await ref
                                    .read(janthinaPluginClientProvider)
                                    .updateMediaRequest(
                                      item.id,
                                      status:
                                          fulfilled ? 'pending' : 'fulfilled',
                                    );
                                if (mounted) _reload();
                              },
                            ),
                            IconButton(
                              tooltip: 'Edit',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => unawaited(
                                _openRequestDialog(existing: item),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete',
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
