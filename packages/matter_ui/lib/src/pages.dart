import 'dart:async';

import 'package:flutter/material.dart';
import 'package:matter/controls.dart';
import 'package:matter/matter.dart';

import 'commissioning.dart';
import 'device_actions.dart';
import 'panels.dart';
import 'text.dart';
import 'widgets.dart';

/// Saved devices, plus a way to commission another one on [controller].
class MatterHomePage extends StatelessWidget {
  const MatterHomePage({
    super.key,
    required this.controller,
    required this.directory,
    required this.onDirectoryChanged,
    this.actions = const <Widget>[],
    this.title,
  });

  final MatterController controller;
  final MatterDirectory directory;
  final Future<void> Function(MatterDirectory directory) onDirectoryChanged;
  final List<Widget> actions;
  final String? title;

  Future<void> _add(BuildContext context) async {
    final record = await Navigator.of(context).push<MatterNodeRecord>(
      MaterialPageRoute(
        builder: (context) => MatterCommissionPage(controller: controller),
      ),
    );
    if (record == null) return;
    directory.devices.removeWhere((item) => item.nodeId == record.nodeId);
    directory.devices.add(record);
    await onDirectoryChanged(directory);
  }

  @override
  Widget build(BuildContext context) {
    final text = MatterUiText.of(context);
    final devices = directory.devices;
    return Scaffold(
      appBar: AppBar(title: Text(title ?? text.devices), actions: actions),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: Text(text.addDevice),
      ),
      body: devices.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.devices_other_outlined,
                      size: 56,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      text.noDevices,
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: devices.length,
              itemBuilder: (context, index) {
                final device = devices[index];
                final title = device.name.isEmpty ? device.key : device.name;
                final subtitle = [
                  if (device.vendorName.isNotEmpty) device.vendorName,
                  if (device.productName.isNotEmpty) device.productName,
                ].join(' ');
                final scheme = Theme.of(context).colorScheme;
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                      child: const Icon(Icons.hub_outlined),
                    ),
                    title: Text(title),
                    subtitle: Text(subtitle.isEmpty ? device.key : subtitle),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => MatterNodePage(
                            controller: controller,
                            record: device,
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
                        PopupMenuItem(
                          value: 'rename',
                          child: Text(text.rename),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(text.deleteDevice),
                        ),
                      ],
                      onSelected: (action) async {
                        if (action == 'rename') {
                          final name = await promptMatterName(context, title);
                          if (name == null ||
                              name.isEmpty ||
                              !context.mounted) {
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
                        );
                        if (!removed || !context.mounted) return;
                        directory.devices.removeWhere(
                          (item) => item.nodeId == device.nodeId,
                        );
                        await onDirectoryChanged(directory);
                      },
                    ),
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

/// Standard Matter onboarding: parse the code, then commission on the network.
///
/// Pass [controller] to run [MatterStandardCommissioning]. [commission] remains
/// for a caller that already owns the session.
class MatterCommissionPage extends StatefulWidget {
  const MatterCommissionPage({
    super.key,
    this.controller,
    this.commission,
    this.device,
    this.initialCode = '',
  }) : assert(
         controller != null || commission != null,
         'Provide a controller or a commission callback',
       );

  final MatterController? controller;

  /// Used when [controller] is null.
  final Future<MatterNodeRecord> Function(
    String code,
    void Function(CommissioningStage stage) onProgress,
  )?
  commission;

  /// A device the user already picked. Skips discriminator search.
  final MatterDiscoveredDevice? device;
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
  MatterOnboardingIssue? _issue;
  List<MatterDiscoveredDevice>? _candidates;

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

  Future<void> _submit({MatterDiscoveredDevice? chosen}) async {
    final code = _code.text.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _stage = null;
      _issue = null;
      if (chosen != null) _candidates = null;
    });
    try {
      final record = widget.controller == null
          ? await widget.commission!(code, (stage) {
              if (mounted) setState(() => _stage = stage);
            })
          : await MatterStandardCommissioning.commission(
              controller: widget.controller!,
              payload: code,
              device: chosen ?? widget.device,
              onProgress: (stage) {
                if (mounted) setState(() => _stage = stage);
              },
            );
      if (!mounted) return;
      Navigator.of(context).pop(record);
    } on MatterAmbiguousDeviceException catch (error) {
      if (mounted) setState(() => _candidates = error.candidates);
    } on MatterOnboardingException catch (error) {
      if (mounted) setState(() => _issue = error.issue);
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
    final text = MatterUiText.of(context);
    final parsed = MatterPairingCode.tryParse(_code.text);
    final scheme = Theme.of(context).colorScheme;
    final candidates = _candidates;
    return Scaffold(
      appBar: AppBar(title: Text(text.addDevice)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Text(
            text.pairingHint,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: text.pairingCode,
              prefixIcon: const Icon(Icons.pin_outlined),
              errorText: _issue == MatterOnboardingIssue.invalidCode
                  ? text.invalidPairing
                  : null,
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (parsed != null) ...[
            const SizedBox(height: 16),
            _FlowNote(code: parsed, text: text),
          ],
          if (_issue == MatterOnboardingIssue.notOnNetwork) ...[
            const SizedBox(height: 12),
            Text(text.networkHint, style: TextStyle(color: scheme.error)),
          ],
          if (candidates != null) ...[
            const SizedBox(height: 16),
            Text(
              text.chooseDevice,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final device in candidates)
              Card(
                margin: const EdgeInsets.only(top: 8),
                child: ListTile(
                  title: Text(
                    device.deviceName.isEmpty
                        ? device.instance
                        : device.deviceName,
                  ),
                  subtitle: Text(
                    device.addresses.isEmpty
                        ? '${device.host}:${device.port}'
                        : device.addresses.join(', '),
                  ),
                  onTap: _busy ? null : () => _submit(chosen: device),
                ),
              ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _busy || _code.text.trim().isEmpty
                ? null
                : () => _submit(),
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.link),
            label: Text(_busy ? text.commissioning : text.commission),
          ),
          if (_stage != null) ...[
            const SizedBox(height: 24),
            for (final stage in CommissioningStage.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      stage.index < _stage!.index
                          ? Icons.check_circle
                          : stage == _stage
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: stage.index <= _stage!.index
                          ? scheme.primary
                          : scheme.outline,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(text.stageLabel(stage))),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _FlowNote extends StatelessWidget {
  const _FlowNote({required this.code, required this.text});

  final MatterPairingCode code;
  final MatterUiText text;

  @override
  Widget build(BuildContext context) {
    final message = switch (code.commissioningFlow) {
      1 => text.userIntent,
      2 => text.customFlow,
      _ => null,
    };
    final capabilities = code.discoveryCapabilities;
    final offNetwork = capabilities != null && (capabilities & 4) == 0;
    if (message == null && !offNetwork) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (message != null) Text(message),
        if (offNetwork) ...[
          if (message != null) const SizedBox(height: 8),
          Text(text.networkHint),
        ],
      ],
    );
  }
}

/// One commissioned node: connection state and a panel for each endpoint.
class MatterNodePage extends StatefulWidget {
  const MatterNodePage({
    super.key,
    required this.controller,
    required this.record,
    this.onRename,
    this.onRemove,
  });

  final MatterController controller;
  final MatterNodeRecord record;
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
    );
    if (!removed || !mounted) return;
    await widget.onRemove?.call();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = MatterUiText.of(context);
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _StatusChip(label: status, state: _node.state),
          if (_endpoints.lastError != null) ...[
            const SizedBox(height: 12),
            Text(
              '${_endpoints.lastError}',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (endpoints.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: _node.state == MatterNodeState.disconnected
                    ? FilledButton.icon(
                        onPressed: _endpoints.reconnect,
                        icon: const Icon(Icons.refresh),
                        label: Text(text.reconnect),
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          for (final info in endpoints) ...[
            const SizedBox(height: 12),
            () {
              final ep = _endpoints.endpoint(info);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ep.name.isEmpty
                                  ? (DeviceTypeId.name(
                                          info.primaryDeviceType!,
                                        ) ??
                                        '${info.id}')
                                  : ep.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (ep.hasCluster(ClusterId.identify))
                            IconButton(
                              tooltip: text.identify,
                              visualDensity: VisualDensity.compact,
                              onPressed: ep.online
                                  ? () => runMatterAction(
                                      context,
                                      () => IdentifyControl.identify(ep),
                                    )
                                  : null,
                              icon: const Icon(Icons.flare_outlined, size: 20),
                            ),
                        ],
                      ),
                      matterEndpointPanel(context, ep),
                    ],
                  ),
                ),
              );
            }(),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.state});

  final String label;
  final MatterNodeState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (state) {
      MatterNodeState.connected => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      MatterNodeState.connecting => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      MatterNodeState.disconnected => (
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
    };
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}
