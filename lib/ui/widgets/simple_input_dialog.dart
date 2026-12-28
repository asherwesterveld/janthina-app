import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import 'liquid_glass.dart';

class SimpleInputDialog extends ConsumerStatefulWidget {
  const SimpleInputDialog({
    super.key,
    required this.title,
    required this.hintText,
    required this.actionLabel,
    this.initialText,
    this.labelText,
    this.isUrl = false,
    this.maxLines = 1,
    this.minLines,
    this.outlinedBorder = false,
  });

  final String title;
  final String hintText;
  final String actionLabel;
  final String? initialText;
  final String? labelText;
  final bool isUrl;
  final int maxLines;
  final int? minLines;
  final bool outlinedBorder;

  @override
  ConsumerState<SimpleInputDialog> createState() => _SimpleInputDialogState();
}

class _SimpleInputDialogState extends ConsumerState<SimpleInputDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialText ?? '');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final liquidGlass = watchLiquidGlassUi(ref);
    return LiquidGlassDialog(
      enabled: liquidGlass,
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        autocorrect: !widget.isUrl,
        enableSuggestions: !widget.isUrl,
        maxLines: widget.maxLines,
        minLines: widget.minLines,
        keyboardType: widget.isUrl
            ? TextInputType.url
            : (widget.maxLines > 1
                  ? TextInputType.multiline
                  : TextInputType.text),
        inputFormatters: widget.isUrl
            ? [FilteringTextInputFormatter.deny(RegExp(r'\s'))]
            : null,
        onSubmitted: widget.maxLines == 1
            ? (v) => Navigator.pop(context, v.trim())
            : null,
        decoration: InputDecoration(
          hintText: widget.hintText,
          labelText: widget.labelText,
          border: widget.outlinedBorder ? const OutlineInputBorder() : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10nOf(context).commonCancel),
        ),
        LiquidGlassButton(
          enabled: liquidGlass,
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          label: Text(widget.actionLabel),
        ),
      ],
    );
  }
}
