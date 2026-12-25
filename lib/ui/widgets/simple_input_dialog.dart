import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';

class SimpleInputDialog extends StatefulWidget {
  const SimpleInputDialog({
    super.key,
    required this.title,
    required this.hintText,
    required this.actionLabel,
    this.isUrl = false,
  });

  final String title;
  final String hintText;
  final String actionLabel;
  final bool isUrl;

  @override
  State<SimpleInputDialog> createState() => _SimpleInputDialogState();
}

class _SimpleInputDialogState extends State<SimpleInputDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        autocorrect: !widget.isUrl,
        enableSuggestions: !widget.isUrl,
        keyboardType: widget.isUrl ? TextInputType.url : TextInputType.text,
        inputFormatters: widget.isUrl
            ? [FilteringTextInputFormatter.deny(RegExp(r'\s'))]
            : null,
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
        decoration: InputDecoration(hintText: widget.hintText),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10nOf(context).commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}
