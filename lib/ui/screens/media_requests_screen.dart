import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/plugin/janthina_plugin_client.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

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
    final result =
        await showDialog<
          ({String title, String artist, String album, String notes})
        >(
          context: context,
          builder: (_) => _MediaRequestDialog(existing: existing),
        );

    if (result != null && mounted) {
      final plugin = ref.read(janthinaPluginClientProvider);
      if (existing == null) {
        await plugin.submitMediaRequest(
          title: result.title,
          artist: result.artist,
          album: result.album.isEmpty ? null : result.album,
          notes: result.notes.isEmpty ? null : result.notes,
        );
      } else {
        await plugin.updateMediaRequest(
          existing.id,
          title: result.title,
          artist: result.artist,
          album: result.album,
          notes: result.notes,
        );
      }
      if (mounted) _reload();
    }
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
        title: Text(l10n.requestsTitle),
        actions: [
          LiquidGlassIconButton(
            enabled: liquidGlass,
            icon: Icons.refresh_rounded,
            tooltip: l10n.requestsRefreshTooltip,
            onPressed: _reload,
          ),
        ],
      ),
      floatingActionButton: LiquidGlassFloatingActionButton(
        enabled: liquidGlass,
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
                  if (liquidGlass)
                    LiquidGlassPill(
                      label: entry.$2,
                      selected: _filter == entry.$1,
                      onTap: () => setState(() => _filter = entry.$1),
                    )
                  else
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
                          LiquidGlassButton(
                            enabled: liquidGlass,
                            style: LiquidGlassButtonStyle.tonal,
                            onPressed: _reload,
                            label: Text(l10n.commonRetry),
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
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    120 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    final fulfilled = item.isFulfilled;
                    final badgeColor = fulfilled
                        ? AppTheme.statusSuccess
                        : scheme.primary;
                    final badgeLabel = Text(
                      fulfilled
                          ? l10n.requestsFulfilled
                          : l10n.requestsPending,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: fulfilled
                            ? AppTheme.statusSuccess
                            : (liquidGlass
                                  ? scheme.onSurface
                                  : scheme.onPrimaryContainer),
                      ),
                    );
                    return LiquidGlassCard(
                      enabled: liquidGlass,
                      enableBlur: false,
                      radius: 14,
                      fallbackColor: Theme.of(context).cardTheme.color,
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
                                if (liquidGlass)
                                  LiquidGlassSurface(
                                    variant: LiquidGlassVariant.clear,
                                    radius: 12,
                                    enableBlur: false,
                                    enableShadow: false,
                                    tintColor: badgeColor,
                                    tintOpacity: 0.24,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    child: badgeLabel,
                                  )
                                else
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
                                    child: badgeLabel,
                                  ),
                              ],
                            ),
                          ),
                          LiquidGlassIconButton(
                            enabled: liquidGlass,
                            tooltip: l10n.commonEdit,
                            icon: Icons.edit_outlined,
                            onPressed: () =>
                                unawaited(_openRequestDialog(existing: item)),
                          ),
                          LiquidGlassIconButton(
                            enabled: liquidGlass,
                            tooltip: l10n.commonDelete,
                            icon: Icons.delete_outline_rounded,
                            onPressed: () async {
                              await ref
                                  .read(janthinaPluginClientProvider)
                                  .deleteMediaRequest(item.id);
                              if (mounted) _reload();
                            },
                          ),
                        ],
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

class _MediaRequestDialog extends StatefulWidget {
  const _MediaRequestDialog({this.existing});

  final MediaRequestItem? existing;

  @override
  State<_MediaRequestDialog> createState() => _MediaRequestDialogState();
}

class _MediaRequestDialogState extends State<_MediaRequestDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _artistCtrl;
  late final TextEditingController _albumCtrl;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _artistCtrl = TextEditingController(text: widget.existing?.artist ?? '');
    _albumCtrl = TextEditingController(text: widget.existing?.album ?? '');
    _notesCtrl = TextEditingController(text: widget.existing?.notes ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    _albumCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dL10n = l10nOf(context);
    final liquidGlass = readLiquidGlassUiFromContext(context);
    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _titleCtrl,
          decoration: InputDecoration(labelText: dL10n.requestsTitleRequired),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _artistCtrl,
          decoration: InputDecoration(labelText: dL10n.requestsArtistLabel),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _albumCtrl,
          decoration: InputDecoration(labelText: dL10n.requestsAlbumLabel),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _notesCtrl,
          decoration: InputDecoration(labelText: dL10n.requestsNotesLabel),
          maxLines: 2,
        ),
      ],
    );
    return LiquidGlassDialog(
      enabled: liquidGlass,
      title: Text(
        widget.existing == null ? dL10n.requestsNew : dL10n.requestsEdit,
      ),
      content: liquidGlass ? fields : SingleChildScrollView(child: fields),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(dL10n.commonCancel),
        ),
        LiquidGlassButton(
          enabled: liquidGlass,
          onPressed: () {
            final title = _titleCtrl.text.trim();
            if (title.isEmpty) return;
            Navigator.pop(context, (
              title: title,
              artist: _artistCtrl.text.trim(),
              album: _albumCtrl.text.trim(),
              notes: _notesCtrl.text.trim(),
            ));
          },
          label: Text(dL10n.commonSave),
        ),
      ],
    );
  }
}
