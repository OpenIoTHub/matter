import 'package:flutter/material.dart';
import 'package:matter/matter.dart';

import 'pages.dart';
import 'text.dart';

/// What the user picked on the discovery page.
class MatterDiscoverSelection {
  const MatterDiscoverSelection.added(this.record) : openExisting = false;

  const MatterDiscoverSelection.open(this.record) : openExisting = true;

  final MatterNodeRecord record;

  /// True when [record] was already saved and should be opened.
  final bool openExisting;
}

/// Browses the local network and commissions a device the user chooses.
class MatterDiscoverPage extends StatefulWidget {
  const MatterDiscoverPage({
    super.key,
    required this.discover,
    required this.directory,
    this.controller,
    this.commission,
  }) : assert(
         controller != null || commission != null,
         'Provide a controller or a commission callback',
       );

  final Future<List<MatterDiscoveredDevice>> Function() discover;

  /// Runs standard onboarding for the device the user picks.
  final MatterController? controller;

  /// Used when [controller] is null.
  final Future<MatterNodeRecord> Function(
    MatterDiscoveredDevice device,
    String code,
    void Function(CommissioningStage stage) onProgress,
  )?
  commission;

  final MatterDirectory directory;

  @override
  State<MatterDiscoverPage> createState() => _MatterDiscoverPageState();
}

class _MatterDiscoverPageState extends State<MatterDiscoverPage> {
  List<MatterDiscoveredDevice> _found = const [];
  Object? _error;
  bool _searching = true;

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final found = uniqueMatterEndpoints(await widget.discover());
      if (!mounted) return;
      setState(() => _found = found);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  MatterNodeRecord? _saved(MatterDiscoveredDevice device) {
    if (!device.isOperational) return null;
    final instance = device.instance.toLowerCase();
    for (final record in widget.directory.devices) {
      final expected = widget.directory.fabric
          .operationalInstanceName(record.nodeId)
          .toLowerCase();
      if (instance == expected) return record;
    }
    return null;
  }

  Future<void> _add(MatterDiscoveredDevice device) async {
    final record = await Navigator.of(context).push<MatterNodeRecord>(
      MaterialPageRoute(
        builder: (context) => widget.controller == null
            ? MatterCommissionPage(
                commission: (code, onProgress) =>
                    widget.commission!(device, code, onProgress),
              )
            : MatterCommissionPage(
                controller: widget.controller,
                device: device,
              ),
      ),
    );
    if (record == null || !mounted) return;
    Navigator.of(context).pop(MatterDiscoverSelection.added(record));
  }

  @override
  Widget build(BuildContext context) {
    final text = MatterUiText.of(context);
    final commissionable = [
      for (final device in _found)
        if (device.isCommissionable) device,
    ];
    final operational = [
      for (final device in _found)
        if (device.isOperational) device,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(text.discover),
        actions: [
          IconButton(
            tooltip: text.refresh,
            onPressed: _searching ? null : _search,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _searching && _found.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(text.searching),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('$_error'),
                  ),
                if (_found.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: Text(text.nothingFound)),
                  ),
                if (commissionable.isNotEmpty) _Header(text.readyToAdd),
                for (final device in commissionable)
                  _DeviceTile(device: device, onTap: () => _add(device)),
                if (operational.isNotEmpty) _Header(text.onNetwork),
                for (final device in operational)
                  _DeviceTile(
                    device: device,
                    onTap: () {
                      final saved = _saved(device);
                      if (saved == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(text.otherFabric)),
                        );
                        return;
                      }
                      Navigator.of(
                        context,
                      ).pop(MatterDiscoverSelection.open(saved));
                    },
                  ),
              ],
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(label, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({required this.device, required this.onTap});

  final MatterDiscoveredDevice device;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = device.deviceName.isEmpty
        ? device.instance
        : device.deviceName;
    final where = device.addresses.isEmpty
        ? '${device.host}:${device.port}'
        : device.addresses.join(', ');
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.secondaryContainer,
          foregroundColor: scheme.onSecondaryContainer,
          child: Icon(
            device.isCommissionable
                ? Icons.add_circle_outline
                : Icons.router_outlined,
          ),
        ),
        title: Text(name),
        subtitle: Text(where),
        onTap: onTap,
      ),
    );
  }
}

/// A saved node built from a successful commission.
MatterNodeRecord matterNodeRecord({
  required CommissionedDevice device,
  required MatterNode node,
  String? name,
}) {
  final label = device.nodeLabel.isNotEmpty
      ? device.nodeLabel
      : (device.productName.isNotEmpty ? device.productName : 'Matter');
  return MatterNodeRecord(
    nodeId: device.nodeId,
    name: name ?? label,
    addresses: [for (final address in node.addresses) address.toString()],
    vendorName: device.vendorName,
    productName: device.productName,
    vendorId: device.vendorId,
    productId: device.productId,
    serialNumber: device.serialNumber,
  );
}
