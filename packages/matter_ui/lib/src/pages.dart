import 'dart:async';

import 'package:flutter/material.dart';
import 'package:matter/matter.dart';

import 'device_actions.dart';
import 'panels.dart';
import 'text.dart';

/// Saved devices, plus a way to commission another one on [controller].
class MatterHomePage extends StatelessWidget {
  const MatterHomePage({
    super.key,
    required this.controller,
    required this.directory,
    required this.onDirectoryChanged,
    this.text = const MatterUiText(),
    this.actions = const <Widget>[],
    this.title,
  });

  final MatterController controller;
  final MatterDirectory directory;
  final Future<void> Function(MatterDirectory directory) onDirectoryChanged;
  final MatterUiText text;
  final List<Widget> actions;
  final String? title;

  Future<void> _add(BuildContext context) async {
    final record = await Navigator.of(context).push<MatterNodeRecord>(
      MaterialPageRoute(
        builder: (context) => MatterCommissionPage(
          text: text,
          commission: (code, onProgress) async {
            final added = await controller.commission(
              MatterPairingCode.parse(code),
              onProgress: onProgress,
            );
            final device = added.device;
            final name = device.nodeLabel.isNotEmpty
                ? device.nodeLabel
                : (device.productName.isNotEmpty
                      ? device.productName
                      : text.devices);
            return MatterNodeRecord(
              nodeId: device.nodeId,
              name: name,
              addresses: [
                for (final address in added.node.addresses) address.toString(),
              ],
              vendorName: device.vendorName,
              productName: device.productName,
              vendorId: device.vendorId,
              productId: device.productId,
              serialNumber: device.serialNumber,
            );
          },
        ),
      ),
    );
    if (record == null) return;
    directory.devices.removeWhere((item) => item.nodeId == record.nodeId);
    directory.devices.add(record);
    await onDirectoryChanged(directory);
  }

  @override
  Widget build(BuildContext context) {
    final devices = directory.devices;
    return Scaffold(
      appBar: AppBar(title: Text(title ?? text.devices), actions: actions),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: Text(text.addDevice),
      ),
      body: devices.isEmpty
          ? Center(child: Text(text.noDevices))
          : ListView.separated(
              itemCount: devices.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final device = devices[index];
                final title = device.name.isEmpty ? device.key : device.name;
                final subtitle = [
                  if (device.vendorName.isNotEmpty) device.vendorName,
                  if (device.productName.isNotEmpty) device.productName,
                ].join(' ');
                return ListTile(
                  title: Text(title),
                  subtitle: Text(subtitle.isEmpty ? device.key : subtitle),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => MatterNodePage(
                          controller: controller,
                          record: device,
                          text: text,
                          onRename: (name) async {
                            _replace(
                              directory,
                              device.nodeId,
                              device.copyWith(name: name),
                            );
                            await onDirectoryChanged(directory);
                          },
                          onRemove: () async {
                            directory.devices.removeWhere(
                              (item) => item.nodeId == device.nodeId,
                            );
                            await onDirectoryChanged(directory);
                          },
                        ),
                      ),
                    );
                  },
                  trailing: PopupMenuButton<String>(
                    itemBuilder: (context) => [
                      PopupMenuItem(value: 'rename', child: Text(text.rename)),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(text.deleteDevice),
                      ),
                    ],
                    onSelected: (action) async {
                      if (action == 'rename') {
                        final name = await promptMatterName(
                          context,
                          text,
                          title,
                        );
                        if (name == null || name.isEmpty || !context.mounted) {
                          return;
                        }
                        _replace(
                          directory,
                          device.nodeId,
                          device.copyWith(name: name),
                        );
                        await onDirectoryChanged(directory);
                        return;
                      }
                      final removed = await removeMatterDevice(
                        context,
                        controller: controller,
                        record: device,
                        text: text,
                      );
                      if (!removed || !context.mounted) return;
                      directory.devices.removeWhere(
                        (item) => item.nodeId == device.nodeId,
                      );
                      await onDirectoryChanged(directory);
                    },
                  ),
                );
              },
            ),
    );
  }
}

void _replace(MatterDirectory directory, int nodeId, MatterNodeRecord record) {
  final index = directory.devices.indexWhere((item) => item.nodeId == nodeId);
  if (index < 0) {
    directory.devices.add(record);
  } else {
    directory.devices[index] = record;
  }
}

/// Asks for a pairing code and reports commissioning progress.
class MatterCommissionPage extends StatefulWidget {
  const MatterCommissionPage({
    super.key,
    required this.commission,
    this.text = const MatterUiText(),
    this.initialCode = '',
  });

  final Future<MatterNodeRecord> Function(
    String code,
    void Function(CommissioningStage stage) onProgress,
  )
  commission;
  final MatterUiText text;
  final String initialCode;

  @override
  State<MatterCommissionPage> createState() => _MatterCommissionPageState();
}

class _MatterCommissionPageState extends State<MatterCommissionPage> {
  late final TextEditingController _code = TextEditingController(
    text: widget.initialCode,
  );
  CommissioningStage? _stage;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _code.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _code.text.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _stage = null;
    });
    try {
      final record = await widget.commission(code, (stage) {
        if (mounted) setState(() => _stage = stage);
      });
      if (!mounted) return;
      Navigator.of(context).pop(record);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.text.addDevice)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _code,
            enabled: !_busy,
            decoration: InputDecoration(
              labelText: widget.text.pairingCode,
              hintText: widget.text.pairingHint,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy || _code.text.trim().isEmpty ? null : _submit,
            child: Text(
              _busy ? widget.text.commissioning : widget.text.commission,
            ),
          ),
          if (_stage != null) ...[
            const SizedBox(height: 24),
            Text(_stage!.name),
          ],
        ],
      ),
    );
  }
}

/// One commissioned node: connection state and a panel for each endpoint.
class MatterNodePage extends StatefulWidget {
  const MatterNodePage({
    super.key,
    required this.controller,
    required this.record,
    this.text = const MatterUiText(),
    this.onRename,
    this.onRemove,
  });

  final MatterController controller;
  final MatterNodeRecord record;
  final MatterUiText text;
  final Future<void> Function(String name)? onRename;
  final Future<void> Function()? onRemove;

  @override
  State<MatterNodePage> createState() => _MatterNodePageState();
}

class _MatterNodePageState extends State<MatterNodePage> {
  late final MatterNode _node = widget.controller.node(
    widget.record.nodeId,
    addresses: widget.record.datagramAddresses,
  );
  late final MatterNodeEndpoints _endpoints = MatterNodeEndpoints(_node);
  late MatterNodeRecord _record = widget.record;
  StreamSubscription<void>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = _endpoints.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    unawaited(_endpoints.close());
    super.dispose();
  }

  Future<void> _rename() async {
    final name = await promptMatterName(
      context,
      widget.text,
      _record.name.isEmpty ? _record.key : _record.name,
    );
    if (name == null || name.isEmpty || !mounted) return;
    setState(() => _record = _record.copyWith(name: name));
    await widget.onRename?.call(name);
  }

  Future<void> _remove() async {
    final removed = await removeMatterDevice(
      context,
      controller: widget.controller,
      record: _record,
      text: widget.text,
    );
    if (!removed || !mounted) return;
    await widget.onRemove?.call();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final title = _record.name.isEmpty ? _record.key : _record.name;
    final endpoints = [
      for (final info in _endpoints.endpoints)
        if (info.primaryDeviceType != null) info,
    ];
    final status = switch (_node.state) {
      MatterNodeState.connected => text.online,
      MatterNodeState.connecting => text.connecting,
      MatterNodeState.disconnected => text.offline,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: text.rename,
            onPressed: _rename,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: text.reconnect,
            onPressed: _endpoints.reconnect,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: text.remove,
            onPressed: _remove,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(status),
          if (_endpoints.lastError != null) Text('${_endpoints.lastError}'),
          if (endpoints.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          for (final info in endpoints) ...[
            const Divider(),
            Text(
              _endpoints.endpoint(info).name.isEmpty
                  ? (DeviceTypeId.name(info.primaryDeviceType!) ?? '${info.id}')
                  : _endpoints.endpoint(info).name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            matterEndpointPanel(_endpoints.endpoint(info), text: text),
          ],
        ],
      ),
    );
  }
}
