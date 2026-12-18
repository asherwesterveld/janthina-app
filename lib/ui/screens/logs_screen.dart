import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/logging/app_logger.dart';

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _copyLogs() async {
    final text = AppLogger.instance.formatAll(
      query: _searchCtrl.text,
      category: _category,
    );
    await Clipboard.setData(ClipboardData(text: text));
    _showSnack('Copied logs to clipboard');
  }

  Future<void> _downloadLogs() async {
    try {
      final file = await AppLogger.instance.saveExportFile();
      _showSnack('Saved logs to ${file.path}');
    } catch (e) {
      _showSnack('Failed to save logs: $e');
    }
  }

  Future<void> _shareLogs() async {
    try {
      final file = await AppLogger.instance.writeTempShareFile();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Janthina App Logs',
        ),
      );
    } catch (e) {
      _showSnack('Failed to share logs: $e');
    }
  }

  Future<void> _clearLogs() async {
    await AppLogger.instance.clear();
    _showSnack('Logs cleared');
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
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('App Logs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy_rounded),
            tooltip: 'Copy',
            onPressed: _copyLogs,
          ),
          IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip: 'Save log file',
            onPressed: _downloadLogs,
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: 'Share',
            onPressed: _shareLogs,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: 'Clear logs',
            onPressed: _clearLogs,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.small(
        onPressed: _scrollToBottom,
        tooltip: 'Jump to bottom',
        child: const Icon(Icons.arrow_downward_rounded),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Filter logs…',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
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
                for (final entry in const [
                  ('all', 'All'),
                  ('errors', 'Errors'),
                  ('cast', 'Cast'),
                  ('playback', 'Playback'),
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
                      'No log entries',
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
                      'W' => Colors.amber,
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
