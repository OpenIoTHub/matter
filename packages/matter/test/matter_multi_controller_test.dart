// 同一个 Fabric 的两个控制器（同一个账号的两台手机）对着 matter.js 实现的虚拟设备：
// 一台添加的设备另一台也能控制；两台同时订阅互不影响；早期版本添加的设备（ACL 里只有
// 添加它的那个节点 id）由原来那台手机补上管理员 CAT 之后，另一台才有权限。
//
// 运行前要装好虚拟设备的依赖：`npm ci --prefix tool/virtual_device`（仓库根目录）。
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:matter/matter.dart';
import 'package:matter/src/discovery/simple_mdns.dart';
import 'package:test/test.dart';

import 'matter_virtual_device.dart';
import 'test_util.dart';

Future<bool> _until(
  FutureOr<bool> Function() probe, {
  Duration timeout = const Duration(seconds: 30),
}) => until(probe, timeout: timeout, interval: const Duration(milliseconds: 50));

Matcher _accessDenied() => throwsA(
  isA<MatterInteractionException>().having(
    (e) => e.status,
    'status',
    ImStatus.unsupportedAccess,
  ),
);

void main() {
  // 每次运行换一对判别码（高 4 位也不同）：系统的 mDNS 缓存里可能还留着上一次运行的设备的记录
  final first = 0x100 + Random().nextInt(0x600);

  late Directory storage;
  late VirtualDevice current;
  late VirtualDevice legacy;
  late SimpleMdns mdns;
  late MatterFabric phoneAFabric;
  late MatterFabric phoneBFabric;
  late MatterController phoneA;
  late MatterController phoneB;
  late int currentNode;
  late int legacyNode;
  final logs = <String>[];

  setUpAll(() async {
    storage = Directory.systemTemp.createTempSync('oih-matter-multi-');
    current = await VirtualDevice.start(
      discriminator: first,
      storage: '${storage.path}/current',
      name: 'OIH Multi Current',
    );
    legacy = await VirtualDevice.start(
      discriminator: first + 0x800,
      storage: '${storage.path}/legacy',
      name: 'OIH Multi Legacy',
    );
    mdns = await SimpleMdns.start();
    phoneAFabric = MatterFabric.create();
    // 换手机：另一台只拿到共享的部分，自己生成节点 id 与密钥
    phoneBFabric = MatterFabric.joinShared(phoneAFabric.toSharedJson());
    phoneA = MatterController(
      fabric: phoneAFabric,
      link: LocalMatterLink(mdns),
      log: (l) => logs.add('A $l'),
    );
    phoneB = MatterController(
      fabric: phoneBFabric,
      link: LocalMatterLink(mdns),
      log: (l) => logs.add('B $l'),
    );
  });

  tearDownAll(() async {
    await phoneA.close();
    await phoneB.close();
    await mdns.close();
    await current.stop();
    await legacy.stop();
    storage.deleteSync(recursive: true);
  });

  var logMark = 0;
  tearDown(() {
    printOnFailure('--- controller log ---\n${logs.skip(logMark).join('\n')}');
    printOnFailure('--- current device ---\n${current.output.join('\n')}');
    printOnFailure('--- legacy device ---\n${legacy.output.join('\n')}');
    logMark = logs.length;
  });

  test('手机 A 添加的设备，手机 B 能读能控制', () async {
    final added = await phoneA.commission(MatterPairingCode.parse(current.qrCode));
    currentNode = added.node.nodeId;

    final node = phoneB.node(currentNode);
    final light = current.endpoint('light');
    expect(
      (await node.readAttribute(
        0,
        ClusterId.basicInformation,
        BasicInformationAttribute.productName,
      )).asString,
      'OIH Multi Current',
    );
    await node.invoke(light, ClusterId.onOff, 0x01); // On
    expect(
      await _until(() => current.sawChange('light', 'onOff', 'onOff', true)),
      isTrue,
    );
    // 设备上只有一个我们的 Fabric：两台手机是同一个 Fabric 的两个节点
    final fabrics = await node.readAttribute(
      0,
      ClusterId.operationalCredentials,
      1, // Fabrics
    );
    expect(fabrics.children, hasLength(1));
  });

  test('两台手机同时订阅：设备侧的变化两边都收到', () async {
    final a = phoneA.node(currentNode)..startMonitoring();
    final b = phoneB.node(currentNode)..startMonitoring();
    final temperature = current.endpoint('temperature');
    int? reading(MatterNode node) => node
        .attribute(temperature, ClusterId.temperatureMeasurement, 0)
        ?.asIntOrNull;
    expect(
      await _until(() => reading(a) == 2150 && reading(b) == 2150),
      isTrue,
      reason: 'A: ${a.lastError} B: ${b.lastError}',
    );
    await current.set('temperature', 'temperatureMeasurement', {
      'measuredValue': 2410,
    });
    expect(
      await _until(() => reading(a) == 2410 && reading(b) == 2410),
      isTrue,
      reason: 'A: ${a.lastError} B: ${b.lastError}',
    );
    await a.stopMonitoring();
    await b.stopMonitoring();
  });

  test('早期版本添加的设备：补上管理员 CAT 之前手机 B 没有权限', () async {
    final added = await phoneA.commission(
      MatterPairingCode.parse(legacy.qrCode),
      adminSubject: phoneAFabric.controllerNodeId,
    );
    legacyNode = added.node.nodeId;
    final light = legacy.endpoint('light');

    final denied = phoneB.node(legacyNode);
    await expectLater(denied.invoke(light, ClusterId.onOff, 0x01), _accessDenied());

    expect(
      await phoneA.node(legacyNode).grantAdministrator(phoneAFabric.adminSubject),
      isTrue,
    );
    expect(
      await phoneA.node(legacyNode).grantAdministrator(phoneAFabric.adminSubject),
      isFalse,
    );
    await phoneB.node(legacyNode).invoke(light, ClusterId.onOff, 0x01);
    expect(
      await _until(() => legacy.sawChange('light', 'onOff', 'onOff', true)),
      isTrue,
    );
    // 原来的节点 id 条目保留：手机 A 照样有权限
    await phoneA.node(legacyNode).invoke(light, ClusterId.onOff, 0x00);
    expect(
      await _until(() => legacy.sawChange('light', 'onOff', 'onOff', false)),
      isTrue,
    );
  });

  test('手机 B 也能把设备移出 Fabric', () async {
    await phoneB.node(legacyNode).removeFromFabric();
    await expectLater(
      phoneA.node(legacyNode).readAttribute(0, ClusterId.basicInformation, 1),
      throwsA(anything),
    );
  });
}
