/// Matter 命令行：在本机局域网上发现、配网并控制设备。
///
/// Install with `dart pub global activate matter`, then:
///
/// ```
/// matter discover
/// matter commission 3497-011-2332
/// matter on <node> <endpoint>
/// matter off <node> <endpoint>
/// matter read <node> <endpoint> <cluster> <attribute>
/// ```
///
/// `dart run matter:matter` runs the same commands without a global install.
///
/// 凭据写在 `--store` 指定的 JSON 里（默认 `~/.config/matter/matter.json`）。
/// 里面有 Fabric 根私钥。
library;

import 'dart:convert';
import 'dart:io';

import 'package:matter/matter.dart';

Future<void> main(List<String> args) async {
  try {
    await _run(args);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 64;
  } on MatterException catch (e) {
    stderr.writeln(e);
    exitCode = 1;
  }
}

/// 命令行能遇到的失败。协议异常原样抛出，这里只包一层用法和“没找到”。
class MatterException implements Exception {
  MatterException(this.message);

  final String message;

  @override
  String toString() => message;
}

Future<void> _run(List<String> args) async {
  final parsed = _Args.parse(args);
  if (parsed.command == 'help') {
    stdout.writeln(_usage);
    return;
  }
  final storage = FileMatterStorage(parsed.store);
  final existing = await storage.read();
  final directory = existing == null
      ? MatterDirectory.create()
      : MatterDirectory.decode(existing);
  final link = await LocalMatterLink.open();
  final controller = MatterController(fabric: directory.fabric, link: link);
  try {
    switch (parsed.command) {
      case 'discover':
        await _discover(controller, parsed);
      case 'commission':
        await _commission(
          controller,
          directory,
          storage,
          existing == null,
          parsed,
        );
      case 'list':
        _list(directory);
      case 'inspect':
        await _inspect(controller, directory, parsed);
      case 'on':
      case 'off':
        await _switch(controller, directory, parsed, parsed.command == 'on');
      case 'read':
        await _read(controller, directory, parsed);
      case 'invoke':
        await _invoke(controller, directory, parsed);
      case 'remove':
        await _remove(controller, directory, storage, parsed);
      default:
        throw FormatException(_usage);
    }
  } finally {
    await controller.close();
    await link.close();
  }
}

const String _usage = '''
Usage: matter [--store <file>] <command>

  discover [--timeout <seconds>]
  commission <pairing-code> [--name <name>]
  list
  inspect <node>
  on <node> <endpoint>
  off <node> <endpoint>
  read <node> <endpoint> <cluster> <attribute>
  invoke <node> <endpoint> <cluster> <command>
  remove <node>

<node> is a node id (hex) or the name saved at commission time.
Numbers accept decimal or 0x hex.
''';

Future<void> _discover(MatterController controller, _Args args) async {
  final timeout = Duration(seconds: args.option('timeout', 4));
  final found = await controller.discover(timeout: timeout);
  if (found.isEmpty) {
    stdout.writeln('no Matter devices found');
    return;
  }
  for (final device in uniqueMatterEndpoints(found)) {
    final name = device.deviceName.isEmpty
        ? device.instance
        : device.deviceName;
    stdout.writeln(
      '$name  ${device.kind}  discriminator=${device.discriminator ?? '-'}  '
      '${device.host}:${device.port}  ${device.addresses.join(',')}',
    );
  }
}

Future<void> _commission(
  MatterController controller,
  MatterDirectory directory,
  FileMatterStorage storage,
  bool fresh,
  _Args args,
) async {
  final code = args.positional(0, 'pairing code');
  final added = await controller.commission(
    MatterPairingCode.parse(code),
    onProgress: (stage) => stderr.writeln(stage.name),
  );
  final device = added.device;
  final name =
      args.optional('name') ??
      (device.nodeLabel.isNotEmpty
          ? device.nodeLabel
          : (device.productName.isNotEmpty
                ? device.productName
                : 'Matter device'));
  final record = MatterNodeRecord(
    nodeId: device.nodeId,
    name: name,
    addresses: [for (final address in added.node.addresses) address.toString()],
    vendorName: device.vendorName,
    productName: device.productName,
    vendorId: device.vendorId,
    productId: device.productId,
    serialNumber: device.serialNumber,
  );
  directory.devices.removeWhere((item) => item.nodeId == record.nodeId);
  directory.devices.add(record);
  await storage.write(directory.encode());
  stdout.writeln('commissioned ${record.key}  $name');
  if (fresh) stdout.writeln('saved ${storage.path}');
}

Future<void> _switch(
  MatterController controller,
  MatterDirectory directory,
  _Args args,
  bool on,
) async {
  final record = _node(directory, args.positional(0, 'node'));
  final endpoint = _number(args.positional(1, 'endpoint'));
  final node = controller.node(
    record.nodeId,
    addresses: record.datagramAddresses,
  );
  await node.invoke(endpoint, ClusterId.onOff, on ? 0x01 : 0x00);
  final value = await node.readAttribute(endpoint, ClusterId.onOff, 0);
  stdout.writeln(value.asBool ? 'on' : 'off');
}

Future<void> _read(
  MatterController controller,
  MatterDirectory directory,
  _Args args,
) async {
  final record = _node(directory, args.positional(0, 'node'));
  final endpoint = _number(args.positional(1, 'endpoint'));
  final cluster = _number(args.positional(2, 'cluster'));
  final attribute = _number(args.positional(3, 'attribute'));
  final node = controller.node(
    record.nodeId,
    addresses: record.datagramAddresses,
  );
  final value = await node.readAttribute(endpoint, cluster, attribute);
  stdout.writeln(jsonEncode(value.toDart()));
}

void _list(MatterDirectory directory) {
  if (directory.devices.isEmpty) {
    stdout.writeln('no devices yet');
    return;
  }
  for (final device in directory.devices) {
    final details = [
      if (device.vendorName.isNotEmpty) device.vendorName,
      if (device.productName.isNotEmpty) device.productName,
    ].join(' ');
    stdout.writeln('${device.key}  ${device.name}  $details'.trimRight());
  }
}

Future<void> _inspect(
  MatterController controller,
  MatterDirectory directory,
  _Args args,
) async {
  final record = _node(directory, args.positional(0, 'node'));
  final node = controller.node(
    record.nodeId,
    addresses: record.datagramAddresses,
  );
  final endpoints = await node.readStructure();
  for (final ep in endpoints) {
    final types = [
      for (final t in ep.deviceTypes)
        DeviceTypeId.name(t) ?? '0x${t.toRadixString(16)}',
    ].join(', ');
    final clusters = [
      for (final c in ep.serverClusters)
        ClusterId.name(c) ?? '0x${c.toRadixString(16)}',
    ].join(', ');
    final label = node.endpointLabel(ep.id);
    final suffix = label.isEmpty ? '' : '  ($label)';
    stdout.writeln('endpoint ${ep.id}$suffix  [$types]');
    stdout.writeln('  clusters: $clusters');
  }
}

Future<void> _invoke(
  MatterController controller,
  MatterDirectory directory,
  _Args args,
) async {
  final record = _node(directory, args.positional(0, 'node'));
  final endpoint = _number(args.positional(1, 'endpoint'));
  final cluster = _number(args.positional(2, 'cluster'));
  final command = _number(args.positional(3, 'command'));
  final node = controller.node(
    record.nodeId,
    addresses: record.datagramAddresses,
  );
  final result = await node.invoke(endpoint, cluster, command);
  stdout.writeln(
    result.fields == null ? 'ok' : jsonEncode(result.fields!.toDart()),
  );
}

Future<void> _remove(
  MatterController controller,
  MatterDirectory directory,
  FileMatterStorage storage,
  _Args args,
) async {
  final record = _node(directory, args.positional(0, 'node'));
  final node = controller.node(
    record.nodeId,
    addresses: record.datagramAddresses,
  );
  await node.removeFromFabric();
  directory.devices.removeWhere((item) => item.nodeId == record.nodeId);
  await storage.write(directory.encode());
  stdout.writeln('removed ${record.key}');
}

MatterNodeRecord _node(MatterDirectory directory, String token) {
  if (directory.devices.isEmpty) {
    throw MatterException('no devices yet; commission one first');
  }
  final hex = RegExp(r'^[0-9a-fA-F]{1,16}$');
  if (hex.hasMatch(token)) {
    final id = parseHex64(token);
    final found = directory.find(id);
    if (found != null) return found;
  }
  final named = [
    for (final device in directory.devices)
      if (device.name == token) device,
  ];
  if (named.length == 1) return named.single;
  if (named.length > 1) {
    throw MatterException('more than one device is named "$token"');
  }
  throw MatterException('unknown device "$token"');
}

int _number(String text) {
  final hex = text.startsWith('0x') || text.startsWith('0X');
  final parsed = int.tryParse(
    hex ? text.substring(2) : text,
    radix: hex ? 16 : 10,
  );
  if (parsed == null) throw FormatException('not a number: $text');
  return parsed;
}

class _Args {
  _Args(this.command, this.store, this._rest);

  final String command;
  final String store;
  final List<String> _rest;

  static _Args parse(List<String> args) {
    var store = _defaultStore();
    final rest = <String>[];
    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      if (arg == '--help' || arg == '-h') {
        return _Args('help', store, const []);
      }
      if (arg == '--store') {
        if (i + 1 >= args.length) {
          throw const FormatException('missing --store path');
        }
        store = args[++i];
        continue;
      }
      rest.add(arg);
    }
    if (rest.isEmpty) return _Args('help', store, const []);
    return _Args(rest.first, store, rest.sublist(1));
  }

  String positional(int index, String name) {
    if (index >= _rest.length || _rest[index].startsWith('--')) {
      throw FormatException('missing $name\n$_usage');
    }
    return _rest[index];
  }

  String? optional(String name) {
    final flag = '--$name';
    for (var i = 0; i < _rest.length; i++) {
      if (_rest[i] == flag && i + 1 < _rest.length) return _rest[i + 1];
    }
    return null;
  }

  int option(String name, int fallback) {
    final value = optional(name);
    if (value == null) return fallback;
    return _number(value);
  }
}

String _defaultStore() {
  final home =
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  if (home == null || home.isEmpty) return 'matter.json';
  return '$home/.config/matter/matter.json';
}
