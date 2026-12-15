import 'dart:async';

import 'package:flutter/material.dart';
import 'package:matter/matter.dart';
import 'package:matter_ui/matter_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'scan_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final storage = FileMatterStorage('${support.path}/matter.json');
  final saved = await storage.read();
  final directory = saved == null
      ? MatterDirectory.create()
      : MatterDirectory.decode(saved);
  final link = await LocalMatterLink.open();
  final controller = MatterController(fabric: directory.fabric, link: link);
  final language =
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  runApp(
    MatterDevicesApp(
      storage: storage,
      directory: directory,
      controller: controller,
      link: link,
      text: language == 'zh' ? MatterUiText.zh : const MatterUiText(),
    ),
  );
}

class MatterDevicesApp extends StatefulWidget {
  const MatterDevicesApp({
    super.key,
    required this.storage,
    required this.directory,
    required this.controller,
    required this.link,
    required this.text,
  });

  final FileMatterStorage storage;
  final MatterDirectory directory;
  final MatterController controller;
  final LocalMatterLink link;
  final MatterUiText text;

  @override
  State<MatterDevicesApp> createState() => _MatterDevicesAppState();
}

class _MatterDevicesAppState extends State<MatterDevicesApp> {
  @override
  void dispose() {
    unawaited(widget.controller.close());
    unawaited(widget.link.close());
    super.dispose();
  }

  Future<void> _save() async {
    await widget.storage.write(widget.directory.encode());
    if (mounted) setState(() {});
  }

  void _remember(MatterNodeRecord record) {
    widget.directory.devices.removeWhere(
      (item) => item.nodeId == record.nodeId,
    );
    widget.directory.devices.add(record);
  }

  Future<MatterNodeRecord> _commission(
    MatterPairingCode code,
    void Function(CommissioningStage stage) onProgress, {
    MatterDiscoveredDevice? device,
  }) async {
    final added = await widget.controller.commission(
      code,
      device: device,
      onProgress: onProgress,
    );
    return matterNodeRecord(device: added.device, node: added.node);
  }

  void _open(BuildContext context, MatterNodeRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MatterNodePage(
          controller: widget.controller,
          record: record,
          text: widget.text,
          onRename: (name) async {
            _remember(record.copyWith(name: name));
            await _save();
          },
          onRemove: () async {
            widget.directory.devices.removeWhere(
              (item) => item.nodeId == record.nodeId,
            );
            await _save();
          },
        ),
      ),
    );
  }

  Future<void> _discover(BuildContext context) async {
    final selection = await Navigator.of(context).push<MatterDiscoverSelection>(
      MaterialPageRoute(
        builder: (context) => MatterDiscoverPage(
          text: widget.text,
          directory: widget.directory,
          discover: () =>
              widget.controller.discover(timeout: const Duration(seconds: 4)),
          commission: (device, code, onProgress) => _commission(
            MatterPairingCode.parse(code),
            onProgress,
            device: device,
          ),
        ),
      ),
    );
    if (selection == null || !context.mounted) return;
    if (selection.openExisting) {
      _open(context, selection.record);
      return;
    }
    _remember(selection.record);
    await _save();
  }

  Future<void> _manual(BuildContext context, {String initialCode = ''}) async {
    final record = await Navigator.of(context).push<MatterNodeRecord>(
      MaterialPageRoute(
        builder: (context) => MatterCommissionPage(
          text: widget.text,
          initialCode: initialCode,
          commission: (code, onProgress) =>
              _commission(MatterPairingCode.parse(code), onProgress),
        ),
      ),
    );
    if (record == null) return;
    _remember(record);
    await _save();
  }

  Future<void> _scan(BuildContext context) async {
    final code = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const MatterScanPage()));
    if (code == null || !context.mounted) return;
    await _manual(context, initialCode: code);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Matter Devices Controller',
      home: Builder(
        builder: (context) => MatterHomePage(
          controller: widget.controller,
          directory: widget.directory,
          onDirectoryChanged: (_) => _save(),
          text: widget.text,
          title: 'Matter Devices Controller',
          actions: [
            IconButton(
              tooltip: widget.text.discover,
              onPressed: () => _discover(context),
              icon: const Icon(Icons.wifi_find),
            ),
            IconButton(
              tooltip: widget.text.pairingCode,
              onPressed: () => _scan(context),
              icon: const Icon(Icons.qr_code_scanner),
            ),
          ],
        ),
      ),
    );
  }
}
