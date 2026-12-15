import 'dart:async';

import 'package:flutter/material.dart';
import 'package:matter/matter.dart';
import 'package:matter_ui/matter_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'scan_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final directory = await getApplicationSupportDirectory();
  final storage = FileMatterStorage('${directory.path}/matter.json');
  final saved = await storage.read();
  final fabric = saved == null
      ? MatterDirectory.create()
      : MatterDirectory.decode(saved);
  final link = await LocalMatterLink.open();
  final controller = MatterController(fabric: fabric.fabric, link: link);
  runApp(
    MatterExampleApp(
      storage: storage,
      directory: fabric,
      controller: controller,
      link: link,
    ),
  );
}

class MatterExampleApp extends StatefulWidget {
  const MatterExampleApp({
    super.key,
    required this.storage,
    required this.directory,
    required this.controller,
    required this.link,
  });

  final FileMatterStorage storage;
  final MatterDirectory directory;
  final MatterController controller;
  final LocalMatterLink link;

  @override
  State<MatterExampleApp> createState() => _MatterExampleAppState();
}

class _MatterExampleAppState extends State<MatterExampleApp> {
  @override
  void dispose() {
    unawaited(widget.controller.close());
    unawaited(widget.link.close());
    super.dispose();
  }

  Future<void> _save(MatterDirectory directory) async {
    await widget.storage.write(directory.encode());
    setState(() {});
  }

  Future<void> _scan(BuildContext context) async {
    final code = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const MatterScanPage()));
    if (code == null || !context.mounted) return;
    final record = await Navigator.of(context).push<MatterNodeRecord>(
      MaterialPageRoute(
        builder: (context) => MatterCommissionPage(
          initialCode: code,
          commission: (pairing, onProgress) async {
            final added = await widget.controller.commission(
              MatterPairingCode.parse(pairing),
              onProgress: onProgress,
            );
            final device = added.device;
            return MatterNodeRecord(
              nodeId: device.nodeId,
              name: device.productName.isEmpty ? 'Matter' : device.productName,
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
    widget.directory.devices.removeWhere(
      (item) => item.nodeId == record.nodeId,
    );
    widget.directory.devices.add(record);
    await _save(widget.directory);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Matter',
      localeListResolutionCallback: MatterUiLocalizations.resolve,
      localizationsDelegates: MatterUiLocalizations.delegates,
      supportedLocales: MatterUiLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => MatterHomePage(
          controller: widget.controller,
          directory: widget.directory,
          onDirectoryChanged: _save,
          actions: [
            IconButton(
              tooltip: '扫描配对码',
              onPressed: () => _scan(context),
              icon: const Icon(Icons.qr_code_scanner),
            ),
          ],
        ),
      ),
    );
  }
}
