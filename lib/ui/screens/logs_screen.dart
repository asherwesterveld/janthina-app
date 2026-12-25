import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/logging/app_logger.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';

class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key});

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  String _category = 'all';

  @override
  void initState() {
    super.initState();
    unawaited(AppLogger.instance.ensureDiskTailLoaded());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _copyLogs() async {
    final text = AppLogger.instance.formatAll(
      query: _searchCtrl.text,
      category: _category,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _showSnack(l10nOf(context).logsCopied);
  }

  Future<void> _downloadLogs() async {
    try {
      final file = await AppLogger.instance.saveExportFile();
      if (!mounted) return;
      _showSnack(l10nOf(context).logsSavedTo(file.path));
    } catch (e) {
      if (!mounted) return;
      _showSnack(l10nOf(context).logsSaveFailed('$e'));
    }
  }

  Future<void> _shareLogs() async {
    final l10n = l10nOf(context);
    try {
      final file = await AppLogger.instance.writeTempShareFile();
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: l10n.logsShareSubject),
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack(l10nOf(context).logsShareFailed('$e'));
    }
  }

  Future<void> _clearLogs() async {
    await AppLogger.instance.clear();
    if (!mounted) return;
    _showSnack(l10nOf(context).logsCleared);
  }

  void _scrollToBottom() {
    if (!_scrollCtrl.hasClients) return;
    unawaited(
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.logsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy_rounded),
            tooltip: l10n.commonCopy,
            onPressed: _copyLogs,
          ),
          IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip: l10n.logsSaveTooltip,
            onPressed: _downloadLogs,
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: l10n.commonShare,
            onPressed: _shareLogs,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: l10n.logsClearTooltip,
            onPressed: _clearLogs,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.small(
        onPressed: _scrollToBottom,
        tooltip: l10n.logsJumpToBottomTooltip,
        child: const Icon(Icons.arrow_downward_rounded),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: l10n.logsFilterHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.logsClearFilterTooltip,
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                for (final entry in [
                  ('all', l10n.commonAll),
                  ('errors', l10n.logsCategoryErrors),
                  ('cast', l10n.logsCategoryCast),
                  ('playback', l10n.logsCategoryPlayback),
                ]) ...[
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _category == entry.$1,
                    onSelected: (_) => setState(() => _category = entry.$1),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: AppLogger.instance.revisionNotifier,
              builder: (context, _, _) {
                final items = AppLogger.instance.filter(
                  query: _searchCtrl.text,
                  category: _category,
                );
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      l10n.logsEmpty,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  );
                }
                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final entry = items[i];
                    final Color color = switch (entry.level) {
                      'E' => scheme.error,
                      'W' => AppTheme.statusWarning,
                      _ => scheme.onSurface,
                    };
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: SelectableText(
                        entry.formatLine(),
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          height: 1.35,
                          color: color,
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
