import 'package:flutter/material.dart';
import 'package:matter/matter.dart';

import 'text.dart';

/// Asks for a new device name. Returns null when the user cancels or submits a blank name.
Future<String?> promptMatterName(
  BuildContext context,
  MatterUiText text,
  String initial,
) {
  return showDialog<String>(
    context: context,
    builder: (context) => _NameDialog(text: text, initial: initial),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.text, required this.initial});

  final MatterUiText text;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    Navigator.of(context).pop(name.isEmpty ? null : name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.text.rename),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.text.renameHint),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.text.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.text.rename)),
      ],
    );
  }
}

/// Unpairs [record] when the device answers, then always offers to drop it locally.
///
/// Returns true when the caller should delete the saved record.
Future<bool> removeMatterDevice(
  BuildContext context, {
  required MatterController controller,
  required MatterNodeRecord record,
  required MatterUiText text,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(text.deleteDevice),
      content: Text(text.deleteConfirm),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(text.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(text.remove),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;

  var unpaired = false;
  Object? failure;
  try {
    await controller
        .node(record.nodeId, addresses: record.datagramAddresses)
        .removeFromFabric();
    unpaired = true;
  } catch (error) {
    failure = error;
  }
  if (!context.mounted) return false;
  if (!unpaired) {
    final localOnly = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text.deleteDevice),
        content: Text('${text.deleteOffline}\n$failure'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text.remove),
          ),
        ],
      ),
    );
    if (localOnly != true) return false;
  }
  await controller.forget(record.nodeId);
  return true;
}
