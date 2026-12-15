// Matter 控制器的端到端测试：对端是 matter.js 实现的虚拟设备（tool/virtual_device）。
//
// 运行前要装好虚拟设备的依赖：`npm ci --prefix tool/virtual_device`（仓库根目录）。
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:matter/matter.dart';
import 'package:matter/src/discovery/simple_mdns.dart';
import 'package:test/test.dart';

import 'matter_virtual_device.dart';
import 'test_util.dart';

Future<bool> _until(FutureOr<bool> Function() probe,
        {Duration timeout = const Duration(seconds: 30)}) =>
    until(probe, timeout: timeout, interval: const Duration(milliseconds: 50));

/// 一整套控制流程；两条链路共用。
void _controllerSuite({
  required String label,
  required int discriminator,
  required Future<MatterLink> Function() openLink,
  Future<void> Function()? dropTransport,
}) {
  late Directory storage;
  late VirtualDevice device;
  late MatterLink link;
  late MatterFabric fabric;
  late MatterController controller;
  late MatterNode node;
  final logs = <String>[];

  int ep(String name) => device.endpoint(name);

  setUpAll(() async {
    storage = Directory.systemTemp.createTempSync('oih-matter-e2e-');
    device = await VirtualDevice.start(
      discriminator: discriminator,
      storage: storage.path,
      name: 'OIH E2E $label',
    );
    link = await openLink();
    fabric = MatterFabric.create();
    controller = MatterController(fabric: fabric, link: link, log: logs.add);
  });

  tearDownAll(() async {
    await controller.close();
    await device.stop();
    storage.deleteSync(recursive: true);
  });

  var logMark = 0;
  var outputMark = 0;
  tearDown(() {
    // 只打印这个测试期间新增的部分
    printOnFailure('--- controller log ---\n${logs.skip(logMark).join('\n')}');
    printOnFailure(
        '--- device output ---\n${device.output.skip(outputMark).join('\n')}');
    logMark = logs.length;
    outputMark = device.output.length;
  });

  test('设备给出的配对码能解析；局域网里能发现它', () async {
    expect(device.commissioned, isFalse);
    final manual = MatterPairingCode.parse(device.manualCode);
    expect(manual.passcode, 20202021);
    expect(manual.shortDiscriminator, discriminator >> 8);
    final qr = MatterPairingCode.parse(device.qrCode);
    expect(qr.passcode, 20202021);
    expect(qr.longDiscriminator, discriminator);
    expect(qr.vendorId, 0xfff1);
    expect(qr.productId, 0x8000);

    List<MatterDiscoveredDevice> found = const [];
    expect(
      await _until(() async {
        found = await controller.findCommissionable(qr);
        return found.isNotEmpty;
      }),
      isTrue,
      reason: 'the device was not discovered',
    );
    final entry = found.single;
    expect(entry.port, device.port);
    expect(entry.discriminator, discriminator);
    expect(entry.commissioningMode, 1);
    expect(entry.vendorId, 0xfff1);
    expect(entry.productId, 0x8000);
    expect(entry.deviceName, 'OIH E2E $label');
    expect(entry.datagramAddresses(), isNotEmpty);
  });

  test('配对口令不对：PASE 失败，设备不受影响', () async {
    final wrong = MatterPairingCode(
      passcode: 20202022,
      shortDiscriminator: discriminator >> 8,
      longDiscriminator: discriminator,
    );
    await expectLater(
      controller.commission(wrong),
      throwsA(isA<MatterPairingCodeException>()),
    );
  });

  test('用二维码把设备加入 Fabric', () async {
    final stages = <CommissioningStage>[];
    final added = await controller.commission(
      MatterPairingCode.parse(device.qrCode),
      onProgress: stages.add,
    );
    node = added.node;
    expect(stages, CommissioningStage.values);
    expect(node.state, MatterNodeState.connected);
    expect(node.addresses, isNotEmpty);
    expect(added.device.nodeId, node.nodeId);
    expect(added.device.vendorName, 'OpenIoTHub');
    expect(added.device.productName, 'OIH E2E $label');
    expect(added.device.vendorId, 0xfff1);
    expect(added.device.productId, 0x8000);
    expect(added.device.attestation.vendorId, 0xfff1);
    expect(added.device.attestation.trustAnchorVerified, isFalse);
    expect(controller.node(node.nodeId), same(node));
    // 加入之后设备不再处于配网模式。设备撤回通告的那个报文要是丢了，旧记录会在
    // mDNS 缓存里留到 TTL（120 秒）到期，所以最多等这么久
    expect(
      await _until(
          () async => (await controller.findCommissionable(
                MatterPairingCode.parse(device.qrCode),
                timeout: const Duration(seconds: 1),
              ))
                  .isEmpty,
          timeout: const Duration(seconds: 150)),
      isTrue,
    );
  });

  test('读出节点的结构：端点、设备类型、名字', () async {
    final endpoints = await node.readStructure();
    MatterEndpointInfo info(String name) =>
        endpoints.firstWhere((e) => e.id == ep(name));
    expect(endpoints.first.id, 0);
    expect(endpoints.first.deviceTypes, contains(DeviceTypeId.rootNode));
    expect(endpoints.first.primaryDeviceType, isNull);
    expect(info('light').primaryDeviceType, DeviceTypeId.onOffLight);
    expect(info('dimmer').primaryDeviceType, DeviceTypeId.dimmableLight);
    expect(info('color').primaryDeviceType, DeviceTypeId.extendedColorLight);
    expect(info('plug').primaryDeviceType, DeviceTypeId.onOffPlugInUnit);
    expect(info('temperature').primaryDeviceType, DeviceTypeId.temperatureSensor);
    expect(info('humidity').primaryDeviceType, DeviceTypeId.humiditySensor);
    expect(info('contact').primaryDeviceType, DeviceTypeId.contactSensor);
    expect(info('occupancy').primaryDeviceType, DeviceTypeId.occupancySensor);
    expect(info('light').hasCluster(ClusterId.onOff), isTrue);
    expect(info('light').hasCluster(ClusterId.levelControl), isFalse);
    expect(info('dimmer').hasCluster(ClusterId.levelControl), isTrue);
    expect(info('color').hasCluster(ClusterId.colorControl), isTrue);
    expect(info('light').deviceTypes, contains(DeviceTypeId.bridgedNode));
    expect(node.endpointLabel(ep('light')), 'Ceiling Light');
    expect(node.endpointLabel(ep('temperature')), 'Room Temperature');
    expect(node.endpointLabel(0), '');
    // 聚合器端点列出它下面的全部设备
    final aggregator = endpoints
        .firstWhere((e) => e.deviceTypes.contains(DeviceTypeId.aggregator));
    expect(aggregator.parts, containsAll([ep('light'), ep('occupancy')]));
    expect(
      node.attribute(0, ClusterId.basicInformation,
              BasicInformationAttribute.vendorName)!
          .asString,
      'OpenIoTHub',
    );
  });

  test('订阅：属性缓存里有全部当前值', () async {
    node.startMonitoring();
    expect(
      await _until(() =>
          node.attribute(ep('temperature'), ClusterId.temperatureMeasurement, 0) !=
              null &&
          node.attribute(ep('light'), ClusterId.onOff, 0) != null),
      isTrue,
      reason: 'no priming report: ${node.lastError}',
    );
    expect(
      node.attribute(ep('temperature'), ClusterId.temperatureMeasurement, 0)!
          .asInt,
      2150,
    );
    expect(
      node.attribute(ep('humidity'), ClusterId.relativeHumidityMeasurement, 0)!
          .asInt,
      4520,
    );
    expect(node.attribute(ep('contact'), ClusterId.booleanState, 0)!.asBool, isTrue);
    expect(node.attribute(ep('light'), ClusterId.onOff, 0)!.asBool, isFalse);
    expect(node.attributes.length, greaterThan(200));
  });

  test('调用命令：开灯、调光、调色温；结果经订阅回到缓存', () async {
    final changes = <AttributeReport>[];
    final subscription = node.changes.listen(changes.addAll);
    addTearDown(subscription.cancel);

    await node.invoke(ep('light'), ClusterId.onOff, 0x01); // On
    expect(
      await _until(
          () => node.attribute(ep('light'), ClusterId.onOff, 0)!.asBool),
      isTrue,
    );
    expect(device.sawChange('light', 'onOff', 'onOff', true), isTrue);
    await node.invoke(ep('light'), ClusterId.onOff, 0x02); // Toggle
    expect(
      await _until(
          () => !node.attribute(ep('light'), ClusterId.onOff, 0)!.asBool),
      isTrue,
    );

    // MoveToLevelWithOnOff(level 128, 立即)
    await node.invoke(
      ep('dimmer'),
      ClusterId.levelControl,
      0x04,
      fields: TlvElement.struct(const [
        TlvElement.uint(128, tag: 0),
        TlvElement.uint(0, tag: 1),
        TlvElement.uint(0, tag: 2),
        TlvElement.uint(0, tag: 3),
      ]),
    );
    expect(
      await _until(() =>
          node.attribute(ep('dimmer'), ClusterId.levelControl, 0)?.asIntOrNull ==
              128 &&
          node.attribute(ep('dimmer'), ClusterId.onOff, 0)!.asBool),
      isTrue,
    );

    // MoveToColorTemperature(250 mireds, 立即)
    await node.invoke(
      ep('color'),
      ClusterId.colorControl,
      0x0a,
      fields: TlvElement.struct(const [
        TlvElement.uint(250, tag: 0),
        TlvElement.uint(0, tag: 1),
        TlvElement.uint(0, tag: 2),
        TlvElement.uint(0, tag: 3),
      ]),
    );
    expect(
      await _until(() =>
          node.attribute(ep('color'), ClusterId.colorControl, 7)?.asIntOrNull ==
          250),
      isTrue,
    );
    expect(
      changes.any((c) =>
          c.endpoint == ep('light') && c.cluster == ClusterId.onOff && c.attribute == 0),
      isTrue,
    );
  });

  test('写属性；设备拒绝时得到状态码', () async {
    // LevelControl.OnLevel（可空的 uint8）
    await node.writeAttribute(
      ep('dimmer'),
      ClusterId.levelControl,
      0x11,
      const TlvElement.uint(200),
    );
    expect(
      (await node.readAttribute(ep('dimmer'), ClusterId.levelControl, 0x11)).asInt,
      200,
    );
    await node.writeAttribute(
      ep('dimmer'),
      ClusterId.levelControl,
      0x11,
      const TlvElement.nil(),
    );
    expect(
      (await node.readAttribute(ep('dimmer'), ClusterId.levelControl, 0x11)).isNull,
      isTrue,
    );
    // 根端点的节点名
    await node.writeAttribute(
      0,
      ClusterId.basicInformation,
      BasicInformationAttribute.nodeLabel,
      const TlvElement.string('书房的桥'),
    );
    expect(
      (await node.readAttribute(0, ClusterId.basicInformation,
              BasicInformationAttribute.nodeLabel))
          .asString,
      '书房的桥',
    );

    // 只读属性
    await expectLater(
      node.writeAttribute(
        ep('light'),
        ClusterId.onOff,
        0,
        const TlvElement.boolean(true),
      ),
      throwsA(isA<MatterInteractionException>()
          .having((e) => e.status, 'status', ImStatus.unsupportedWrite)),
    );
    // 类型不对
    await expectLater(
      node.writeAttribute(
        ep('dimmer'),
        ClusterId.levelControl,
        0x11,
        const TlvElement.string('bright'),
      ),
      throwsA(isA<MatterInteractionException>()),
    );
    // 没有的命令、没有的属性、没有的端点
    await expectLater(
      node.invoke(ep('light'), ClusterId.onOff, 0x7f),
      throwsA(isA<MatterInteractionException>()
          .having((e) => e.status, 'status', ImStatus.unsupportedCommand)),
    );
    await expectLater(
      node.readAttribute(ep('light'), ClusterId.onOff, 0x3fff),
      throwsA(isA<MatterInteractionException>()
          .having((e) => e.status, 'status', ImStatus.unsupportedAttribute)),
    );
    await expectLater(
      node.readAttribute(999, ClusterId.onOff, 0),
      throwsA(isA<MatterInteractionException>()
          .having((e) => e.status, 'status', ImStatus.unsupportedEndpoint)),
    );
  });

  test('设备侧的变化（传感器读数、物理按键）经订阅上报', () async {
    await device.set('temperature', 'temperatureMeasurement', {'measuredValue': 2315});
    await device.set('contact', 'booleanState', {'stateValue': false});
    await device.set('plug', 'onOff', {'onOff': true});
    expect(
      await _until(() =>
          node
                  .attribute(ep('temperature'), ClusterId.temperatureMeasurement, 0)!
                  .asInt ==
              2315 &&
          !node.attribute(ep('contact'), ClusterId.booleanState, 0)!.asBool &&
          node.attribute(ep('plug'), ClusterId.onOff, 0)!.asBool),
      isTrue,
    );
  });

  test('并发的请求互不干扰', () async {
    final results = await Future.wait([
      for (var i = 0; i < 12; i++)
        node.readAttribute(
          ep(const ['light', 'dimmer', 'color', 'plug'][i % 4]),
          ClusterId.onOff,
          0,
        ),
    ]);
    expect(results.every((v) => v.type == TlvType.boolean), isTrue);
  });

  if (dropTransport != null) {
    test('报文通道断开重建之后，会话照常可用，订阅继续上报', () async {
      await dropTransport();
      expect(
        (await node.readAttribute(ep('light'), ClusterId.onOff, 0)).type,
        TlvType.boolean,
      );
      await device.set('temperature', 'temperatureMeasurement', {'measuredValue': 1990});
      expect(
        await _until(
          () =>
              node
                  .attribute(ep('temperature'), ClusterId.temperatureMeasurement, 0)!
                  .asInt ==
              1990,
          timeout: const Duration(seconds: 90),
        ),
        isTrue,
        reason: 'no report after the channel was reopened: ${node.lastError}',
      );
    });
  }

  test('设备重启：监视自动重连并重新订阅', () async {
    final states = <MatterNodeState>[];
    final subscription = node.states.listen(states.add);
    addTearDown(subscription.cancel);
    await device.restart();
    expect(device.commissioned, isTrue);
    // 旧会话已经失效：下一次操作发现之后重建
    await node.invoke(ep('plug'), ClusterId.onOff, 0x00); // Off
    expect(node.state, MatterNodeState.connected);
    expect(states, contains(MatterNodeState.disconnected));
    node.reconnectNow();
    await device.set('humidity', 'relativeHumidityMeasurement', {'measuredValue': 6100});
    expect(
      await _until(
        () =>
            node
                .attribute(ep('humidity'), ClusterId.relativeHumidityMeasurement, 0)!
                .asInt ==
            6100,
        timeout: const Duration(seconds: 90),
      ),
      isTrue,
      reason: 'monitoring did not recover: ${node.lastError}',
    );
  });

  test('换一个控制器实例（应用重启）：凭存下来的 Fabric 与节点 id 直接连上', () async {
    final saved = jsonDecode(jsonEncode(fabric.toJson())) as Map<String, dynamic>;
    final nodeId = node.nodeId;
    final addresses = List<DatagramAddress>.of(node.addresses);
    await controller.close();

    controller = MatterController(
      fabric: MatterFabric.fromJson(saved),
      link: link,
      log: logs.add,
    );
    // 不给地址：靠运营发现找到设备
    final rediscovered = controller.node(nodeId);
    expect(rediscovered.state, MatterNodeState.disconnected);
    await rediscovered.connect();
    expect(rediscovered.state, MatterNodeState.connected);
    expect(rediscovered.addresses, isNotEmpty);
    expect(
      (await rediscovered.readAttribute(
              0, ClusterId.basicInformation, BasicInformationAttribute.nodeLabel))
          .asString,
      '书房的桥',
    );
    await controller.close();

    // 给上次的地址：不用等发现
    controller = MatterController(
      fabric: MatterFabric.fromJson(saved),
      link: link,
      log: logs.add,
    );
    node = controller.node(nodeId, addresses: addresses);
    final remembered = <List<DatagramAddress>>[];
    node.onAddressesChanged = remembered.add;
    await node.invoke(ep('light'), ClusterId.onOff, 0x01);
    expect(
      (await node.readAttribute(ep('light'), ClusterId.onOff, 0)).asBool,
      isTrue,
    );
  });

  test('别的 Fabric 的控制器连不上这台设备', () async {
    final stranger = MatterController(
      fabric: MatterFabric.create(),
      link: link,
      log: logs.add,
    );
    addTearDown(stranger.close);
    await expectLater(
      stranger.node(node.nodeId, addresses: node.addresses).connect(),
      throwsA(anyOf(
        isA<MatterStatusException>(),
        isA<MatterDeviceNotFoundException>(),
        isA<MatterTimeoutException>(),
      )),
    );
  });

  test('从 Fabric 里移除：设备回到配网模式，旧凭据失效', () async {
    await node.removeFromFabric();
    expect(node.state, MatterNodeState.disconnected);
    final code = MatterPairingCode.parse(device.qrCode);
    expect(
      await _until(
        () async => (await controller.findCommissionable(code)).isNotEmpty,
        timeout: const Duration(seconds: 60),
      ),
      isTrue,
      reason: 'the device did not reopen its commissioning window',
    );
    await expectLater(
      node.connect(),
      throwsA(anyOf(
        isA<MatterStatusException>(),
        isA<MatterDeviceNotFoundException>(),
        isA<MatterTimeoutException>(),
      )),
    );
    // 可以再加回来
    final again = await controller.commission(code);
    expect(again.node.state, MatterNodeState.connected);
    expect(again.node.nodeId, isNot(node.nodeId));
    expect(
      (await again.node.readAttribute(ep('light'), ClusterId.onOff, 0)).type,
      TlvType.boolean,
    );
  });
}

void main() {
  // 每次运行换一个判别码（高 4 位也不同）：系统的 mDNS 缓存里可能还留着上一次运行的记录。
  final discriminator = 0x100 + Random().nextInt(0x600);

  group('本机局域网直连', () {
    late SimpleMdns mdns;

    setUpAll(() async {
      mdns = await SimpleMdns.start();
    });

    tearDownAll(() async {
      await mdns.close();
    });

    _controllerSuite(
      label: 'Direct',
      discriminator: discriminator,
      openLink: () async => LocalMatterLink(mdns),
    );
  });
}
