/// Discover Matter devices on the local network, and commission one.
///
/// With no arguments this lists what is advertising. Pass a manual pairing
/// code or an `MT:` QR payload to commission that device into a new fabric.
///
/// ```sh
/// dart run example/main.dart
/// dart run example/main.dart 34970112332
/// ```
library;

import 'dart:io';

import 'package:matter/matter.dart';

Future<void> main(List<String> args) async {
  final directory = MatterDirectory.create();
  final link = await LocalMatterLink.open();
  final controller = MatterController(fabric: directory.fabric, link: link);
  try {
    if (args.isEmpty) {
      final found = uniqueMatterEndpoints(
        await controller.discover(timeout: const Duration(seconds: 4)),
      );
      if (found.isEmpty) {
        stdout.writeln('No Matter devices found.');
        return;
      }
      for (final device in found) {
        final name = device.deviceName.isEmpty
            ? device.instance
            : device.deviceName;
        stdout.writeln(
          '$name  ${device.kind}  ${device.host}:${device.port}',
        );
      }
      return;
    }

    final added = await controller.commission(
      MatterPairingCode.parse(args.first),
    );
    final label = added.device.nodeLabel.isNotEmpty
        ? added.device.nodeLabel
        : added.device.productName;
    stdout.writeln('Commissioned ${label.isEmpty ? 'device' : label}.');
    await added.node.invoke(2, ClusterId.onOff, 0x02);
  } finally {
    await controller.close();
    await link.close();
  }
}
