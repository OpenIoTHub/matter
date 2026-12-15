import 'dart:async';

import 'package:flutter/material.dart';
import 'package:matter/controls.dart';
import 'package:matter/matter.dart';

/// Rebuilds when [endpoint] reports a new attribute or online state.
class MatterListen extends StatefulWidget {
  const MatterListen({
    super.key,
    required this.endpoint,
    required this.builder,
  });

  final MatterEndpointApi endpoint;
  final Widget Function(BuildContext context) builder;

  @override
  State<MatterListen> createState() => _MatterListenState();
}

class _MatterListenState extends State<MatterListen> {
  StreamSubscription<void>? _subscription;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(MatterListen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endpoint != widget.endpoint) {
      _subscription?.cancel();
      _listen();
    }
  }

  void _listen() {
    _subscription = widget.endpoint.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

Future<void> runMatterAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$error')));
  }
}

/// Slider that sends a command when the user lets go.
class MatterCommandSlider extends StatefulWidget {
  const MatterCommandSlider({
    super.key,
    required this.icon,
    required this.label,
    required this.min,
    required this.max,
    required this.value,
    required this.enabled,
    required this.display,
    required this.onCommit,
  });

  final IconData icon;
  final String label;
  final int min;
  final int max;
  final int? value;
  final bool enabled;
  final String Function(int value) display;
  final Future<void> Function(int value) onCommit;

  @override
  State<MatterCommandSlider> createState() => _MatterCommandSliderState();
}

class _MatterCommandSliderState extends State<MatterCommandSlider> {
  int? _local;

  Future<void> _commit(int value) async {
    try {
      await widget.onCommit(value);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
        setState(() => _local = null);
      }
      return;
    }
    if (mounted && widget.value == value) setState(() => _local = null);
  }

  @override
  void didUpdateWidget(MatterCommandSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_local != null && widget.value == _local) _local = null;
  }

  @override
  Widget build(BuildContext context) {
    final shown = (_local ?? widget.value ?? widget.min).clamp(
      widget.min,
      widget.max,
    );
    final number = _local ?? widget.value;
    return Row(
      children: [
        Icon(widget.icon),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                number == null
                    ? widget.label
                    : '${widget.label}  ${widget.display(shown)}',
              ),
              Slider(
                min: widget.min.toDouble(),
                max: widget.max.toDouble(),
                value: shown.toDouble(),
                onChanged: widget.enabled
                    ? (value) => setState(() => _local = value.round())
                    : null,
                onChangeEnd: widget.enabled
                    ? (value) => _commit(value.round())
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class MatterChoiceChips extends StatelessWidget {
  const MatterChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final List<(int, String)> options;
  final int? selected;
  final bool enabled;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final (value, label) in options)
          ChoiceChip(
            label: Text(label),
            selected: selected == value,
            onSelected: enabled ? (_) => onSelected(value) : null,
          ),
      ],
    );
  }
}

class MatterMetric extends StatelessWidget {
  const MatterMetric({
    super.key,
    required this.label,
    required this.value,
    this.unit = '',
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: Text(unit.isEmpty ? value : '$value $unit'),
    );
  }
}

String matterReading(double? value, {int digits = 1}) {
  if (value == null) return '—';
  if (digits == 0) return value.round().toString();
  return value.toStringAsFixed(digits);
}

class MatterOnOffPanel extends StatefulWidget {
  const MatterOnOffPanel({
    super.key,
    required this.endpoint,
    required this.onLabel,
    required this.offLabel,
  });

  final MatterEndpointApi endpoint;
  final String onLabel;
  final String offLabel;

  @override
  State<MatterOnOffPanel> createState() => _MatterOnOffPanelState();
}

class _MatterOnOffPanelState extends State<MatterOnOffPanel> {
  bool? _pending;

  Future<void> _set(bool on) async {
    setState(() => _pending = on);
    try {
      await OnOffControl.set(widget.endpoint, on);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MatterListen(
      endpoint: widget.endpoint,
      builder: (context) {
        final known = OnOffControl.isOn(widget.endpoint);
        final on = _pending ?? known ?? false;
        final enabled =
            widget.endpoint.online && known != null && _pending == null;
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(on ? Icons.lightbulb : Icons.lightbulb_outline),
          title: Text(
            known == null ? '—' : (on ? widget.onLabel : widget.offLabel),
          ),
          value: on,
          onChanged: enabled ? _set : null,
        );
      },
    );
  }
}
