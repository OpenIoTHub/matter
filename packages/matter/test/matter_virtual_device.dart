// matter.js 实现的虚拟 Matter 设备（tool/virtual_device）的进程封装：启动、读它打印的
// 配对码与端点号、在设备侧改状态、重启。
//
// 运行前要装好依赖：`npm ci --prefix tool/virtual_device`（在仓库根目录）。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 虚拟设备目录。测试从 `packages/matter` 启动时是仓库根下的 `tool/virtual_device`。
String get matterDeviceDirectory {
  const fromPackage = '../../tool/virtual_device';
  if (File('$fromPackage/package.json').existsSync()) return fromPackage;
  if (File('tool/virtual_device/package.json').existsSync()) {
    return 'tool/virtual_device';
  }
  return fromPackage;
}

Future<int> _freeUdpPort() async {
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final port = socket.port;
  socket.close();
  return port;
}

/// 一台运行中的虚拟设备。
class VirtualDevice {
  VirtualDevice._(this.port, this.discriminator, this.storage, this.name);

  final int port;
  final int discriminator;
  final String storage;
  final String name;

  late Process _process;
  late Map<String, dynamic> ready;
  final List<Map<String, dynamic>> events = <Map<String, dynamic>>[];
  final List<String> output = <String>[];
  final StreamController<(String, Map<String, dynamic>)> _lines =
      StreamController<(String, Map<String, dynamic>)>.broadcast();

  static Future<VirtualDevice> start({
    required int discriminator,
    required String storage,
    required String name,
    int? port,
  }) async {
    if (!Directory('$matterDeviceDirectory/node_modules').existsSync()) {
      throw StateError(
        'the virtual Matter device is not installed: '
        'run `npm ci --prefix tests/matter/device` in the repository root',
      );
    }
    final device = VirtualDevice._(
      port ?? await _freeUdpPort(),
      discriminator,
      storage,
      name,
    );
    await device._spawn();
    return device;
  }

  Future<void> _spawn() async {
    final environment = Map<String, String>.of(Platform.environment)
      ..removeWhere((key, _) => key.toLowerCase().endsWith('_proxy'))
      ..addAll({
        'OIH_MATTER_PORT': '$port',
        'OIH_MATTER_DISCRIMINATOR': '$discriminator',
        'OIH_MATTER_STORAGE': storage,
        'OIH_MATTER_NAME': name,
        'OIH_MATTER_UNIQUE_ID': 'oih-e2e-$discriminator',
        'OIH_MATTER_EXIT_ON_EOF': '1',
      });
    _process = await Process.start(
      'node',
      ['device.mjs'],
      workingDirectory: matterDeviceDirectory,
      environment: environment,
      includeParentEnvironment: false,
    );
    final readyLine = Completer<Map<String, dynamic>>();
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      output.add(line);
      final space = line.indexOf(' ');
      if (space <= 0) return;
      final kind = line.substring(0, space);
      if (!const {'READY', 'EVENT', 'DONE', 'ERROR'}.contains(kind)) return;
      final data = jsonDecode(line.substring(space + 1)) as Map<String, dynamic>;
      if (kind == 'READY') {
        readyLine.complete(data);
      } else {
        if (kind == 'EVENT') events.add(data);
        _lines.add((kind, data));
      }
    });
    _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(output.add);
    unawaited(_process.exitCode.then((code) {
      if (!readyLine.isCompleted) {
        readyLine.completeError(
          StateError('device exited with $code:\n${output.join('\n')}'),
        );
      }
    }));
    ready = await readyLine.future.timeout(const Duration(seconds: 60));
  }

  String get manualCode => ready['manualPairingCode'] as String;
  String get qrCode => ready['qrPairingCode'] as String;
  bool get commissioned => ready['commissioned'] as bool;

  /// 端点名 → 端点号。
  int endpoint(String name) => (ready['endpoints'] as Map)[name] as int;

  /// 在设备侧改一个簇的状态（物理按键、传感器读数变化）。
  Future<void> set(String endpoint, String cluster, Map<String, Object?> state) async {
    final line = 'set $endpoint $cluster ${jsonEncode(state)}';
    final done = _lines.stream
        .firstWhere((l) => (l.$1 == 'DONE' || l.$1 == 'ERROR') && l.$2['line'] == line)
        .timeout(const Duration(seconds: 20));
    _process.stdin.writeln(line);
    await _process.stdin.flush();
    final (kind, data) = await done;
    if (kind == 'ERROR') throw StateError('device: ${data['message']}');
  }

  /// 设备侧是否看到过这次属性变化。
  bool sawChange(String endpoint, String cluster, String attribute, Object? value) =>
      events.any((e) =>
          e['endpoint'] == endpoint &&
          e['cluster'] == cluster &&
          e['attribute'] == attribute &&
          jsonEncode(e['value']) == jsonEncode(value));

  Future<void> stop() async {
    _process.stdin.writeln('quit');
    await _process.stdin.flush();
    await _process.exitCode.timeout(const Duration(seconds: 20), onTimeout: () {
      _process.kill(ProcessSignal.sigkill);
      return -1;
    });
  }

  /// 同一份存储、同一个端口重新启动（设备断电再上电）。
  Future<void> restart() async {
    await stop();
    events.clear();
    await _spawn();
  }
}
