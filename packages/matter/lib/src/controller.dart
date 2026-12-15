/// Matter 控制器：访问端在一条链路（[MatterLink]）上添加并控制设备的入口。
///
/// [MatterController] 管理报文通道与会话；[MatterNode] 是一台已经加入 Fabric 的设备——
/// 按需建立 CASE 会话，提供读 / 写 / 调用，并用一个通配订阅维护它全部属性的缓存。
/// 设备具体怎么控制（哪个簇、哪条命令、界面长什么样）不在这里，由应用里的设备插件决定。
library;

import 'dart:async';

import 'case.dart';
import 'clusters.dart';
import 'commissioning.dart';
import 'exchange.dart';
import 'fabric.dart';
import 'interaction.dart';
import 'link.dart';
import 'message.dart';
import 'pairing_code.dart';
import 'session.dart';
import 'tlv.dart';

/// 局域网里没有找到要找的设备。
class MatterDeviceNotFoundException implements Exception {
  const MatterDeviceNotFoundException(this.message);

  final String message;

  @override
  String toString() => 'MatterDeviceNotFoundException: $message';
}

/// 配对码对得上不止一台设备（数字配对码只带判别码的高 4 位）：需要用户挑一台。
class MatterAmbiguousDeviceException implements Exception {
  const MatterAmbiguousDeviceException(this.candidates);

  final List<MatterDiscoveredDevice> candidates;

  @override
  String toString() =>
      'MatterAmbiguousDeviceException: ${candidates.length} devices match '
      'the pairing code';
}

/// 一条链路上的 Matter 控制器。
class MatterController {
  MatterController({required this.fabric, required this.link, MatterLogger? log})
    : log = log ?? ((_) {});

  final MatterFabric fabric;
  final MatterLink link;
  final MatterLogger log;

  MatterExchangeManager? _manager;
  Future<MatterExchangeManager>? _opening;
  final Map<int, MatterNode> _nodes = <int, MatterNode>{};
  bool _closed = false;

  bool get isClosed => _closed;

  /// 报文通道与交换管理器；通道断了（隧道会话重建）时换一个新的，安全会话照旧可用。
  Future<MatterExchangeManager> _ready() {
    if (_closed) {
      return Future.error(const MatterSessionClosedException('controller closed'));
    }
    final manager = _manager;
    if (manager != null && !manager.channel.isClosed) {
      return Future.value(manager);
    }
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  Future<MatterExchangeManager> _open() async {
    final channel = await link.openDatagram();
    if (_closed) {
      await channel.close();
      throw const MatterSessionClosedException('controller closed');
    }
    final existing = _manager;
    if (existing != null) {
      await existing.rebind(channel);
      log('matter: datagram channel reopened');
      // 设备只在收到我们的报文时才会更新它记住的地址：让各节点尽快说句话
      for (final node in _nodes.values) {
        node._channelChanged();
      }
      return existing;
    }
    return _manager = MatterExchangeManager(
      channel,
      profile: link.profile,
      log: log,
    );
  }

  /// 浏览链路那一头的局域网。
  Future<List<MatterDiscoveredDevice>> discover({
    List<String> kinds = MatterDeviceKinds.all,
    Duration timeout = const Duration(seconds: 3),
  }) => link.discover(kinds: kinds, timeout: timeout);

  /// 找出和配对码对得上的、处于配网模式的设备。
  Future<List<MatterDiscoveredDevice>> findCommissionable(
    MatterPairingCode code, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final found = await link.discover(
      kinds: const [MatterDeviceKinds.commissionable],
      timeout: timeout,
    );
    final matches = <MatterDiscoveredDevice>[];
    for (final device in uniqueMatterEndpoints(found)) {
      if (!device.isCommissionable) continue;
      final discriminator = device.discriminator;
      if (discriminator == null || !code.matchesDiscriminator(discriminator)) {
        continue;
      }
      if (device.datagramAddresses().isEmpty) continue;
      matches.add(device);
    }
    // 二维码和 21 位配对码带厂商与产品 id：对得上的优先
    final vendor = code.vendorId;
    if (matches.length > 1 && vendor != null && vendor != 0) {
      final exact = [
        for (final d in matches)
          if (d.vendorId == vendor &&
              (code.productId == null ||
                  code.productId == 0 ||
                  d.productId == code.productId))
            d,
      ];
      if (exact.isNotEmpty) return exact;
    }
    return matches;
  }

  /// 用配对码把设备加入 Fabric。
  ///
  /// [device] 不给时先在局域网里找：没找到抛 [MatterDeviceNotFoundException]，
  /// 对得上不止一台抛 [MatterAmbiguousDeviceException]（让用户选定后带着 [device] 再调）。
  /// [adminSubject] 见 [MatterCommissioner.commission]。
  /// 成功后返回的 [MatterNode] 已经连接。
  Future<({MatterNode node, CommissionedDevice device})> commission(
    MatterPairingCode code, {
    MatterDiscoveredDevice? device,
    void Function(CommissioningStage stage)? onProgress,
    Duration discoveryTimeout = const Duration(seconds: 4),
    int? adminSubject,
  }) async {
    var target = device;
    if (target == null) {
      final matches = await findCommissionable(code, timeout: discoveryTimeout);
      if (matches.isEmpty) {
        throw const MatterDeviceNotFoundException(
          'no device in pairing mode matches the pairing code',
        );
      }
      if (matches.length > 1) throw MatterAmbiguousDeviceException(matches);
      target = matches.first;
    }
    final addresses = target.datagramAddresses();
    if (addresses.isEmpty) {
      throw const MatterDeviceNotFoundException(
        'the device did not advertise a usable address',
      );
    }
    final manager = await _ready();
    final commissioned = await MatterCommissioner(
      manager: manager,
      fabric: fabric,
      link: link,
      onProgress: onProgress,
      log: log,
    ).commission(
      addresses: addresses,
      passcode: code.passcode,
      peerParameters: target.sessionParameters,
      adminSubject: adminSubject,
    );
    final created = node(commissioned.nodeId, addresses: commissioned.addresses);
    created._adopt(manager, commissioned.session);
    return (node: created, device: commissioned);
  }

  /// Fabric 里节点 id 为 [nodeId] 的设备。[addresses] 是上次已知的地址（可以为空，
  /// 连接时会重新发现）。同一个节点 id 总是返回同一个对象。
  MatterNode node(
    int nodeId, {
    List<DatagramAddress> addresses = const <DatagramAddress>[],
  }) {
    final existing = _nodes[nodeId];
    if (existing != null) {
      if (existing.addresses.isEmpty && addresses.isNotEmpty) {
        existing.addresses = List.of(addresses);
      }
      return existing;
    }
    return _nodes[nodeId] = MatterNode._(this, nodeId, List.of(addresses));
  }

  /// 不再使用某个节点（不会把设备从 Fabric 里移除，见 [MatterNode.removeFromFabric]）。
  Future<void> forget(int nodeId) async {
    await _nodes.remove(nodeId)?.close();
  }

  /// 关闭全部会话与通道。
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final node in _nodes.values.toList()) {
      await node.close();
    }
    _nodes.clear();
    await _manager?.close();
    _manager = null;
  }
}

/// 节点的连接状态。
enum MatterNodeState { disconnected, connecting, connected }

/// 节点上的一个端点（从 Descriptor 簇读出来的）。
class MatterEndpointInfo {
  const MatterEndpointInfo({
    required this.id,
    required this.deviceTypes,
    required this.serverClusters,
    required this.parts,
  });

  final int id;

  /// 设备类型 id 列表。
  final List<int> deviceTypes;

  /// 这个端点上的服务端簇。
  final List<int> serverClusters;

  /// 下属端点。
  final List<int> parts;

  /// 第一个不是"工具类"的设备类型：这个端点是什么设备。只有工具类时返回 null。
  int? get primaryDeviceType {
    for (final type in deviceTypes) {
      if (!DeviceTypeId.utility.contains(type)) return type;
    }
    return null;
  }

  bool hasCluster(int cluster) => serverClusters.contains(cluster);

  @override
  String toString() =>
      'MatterEndpointInfo($id types=$deviceTypes clusters=$serverClusters)';
}

/// 同时进行的请求数上限：受限设备能同时处理的交换不多。
const int _maxConcurrentRequests = 4;

/// 一台已经加入 Fabric 的设备。
class MatterNode {
  MatterNode._(this._controller, this.nodeId, this.addresses);

  final MatterController _controller;
  final int nodeId;

  /// 已知的运营地址；连接成功或重新发现后更新。
  List<DatagramAddress> addresses;

  /// [addresses] 变化时调用（让应用把它存起来，下次不用等发现）。
  void Function(List<DatagramAddress> addresses)? onAddressesChanged;

  SecureSession? _session;
  InteractionClient? _client;
  Future<InteractionClient>? _connecting;
  SessionParameters _parameters = const SessionParameters();
  bool _closed = false;

  MatterNodeState _state = MatterNodeState.disconnected;
  final StreamController<MatterNodeState> _states =
      StreamController<MatterNodeState>.broadcast();

  /// 属性缓存：由读操作和订阅上报填充。
  final Map<AttributePath, TlvElement> _attributes =
      <AttributePath, TlvElement>{};
  final StreamController<List<AttributeReport>> _changes =
      StreamController<List<AttributeReport>>.broadcast();

  // 监视（通配订阅 + 自动重连）
  bool _monitoring = false;
  Future<void>? _monitorLoop;
  Completer<void>? _wakeMonitor;
  MatterSubscription? _subscription;
  Object? _lastError;

  int _running = 0;
  final List<Completer<void>> _waiting = <Completer<void>>[];

  MatterNodeState get state => _state;

  /// 连接状态的变化。
  Stream<MatterNodeState> get states => _states.stream;

  /// 最近一次连接或订阅失败的原因；连上之后清空。
  Object? get lastError => _lastError;

  bool get isClosed => _closed;

  /// 属性缓存的只读视图。
  Map<AttributePath, TlvElement> get attributes =>
      Map<AttributePath, TlvElement>.unmodifiable(_attributes);

  /// 属性变化（订阅上报、读到了新值）。
  Stream<List<AttributeReport>> get changes => _changes.stream;

  /// 缓存里某个属性的值；还没有时为 null。
  TlvElement? attribute(int endpoint, int cluster, int attribute) =>
      _attributes[AttributePath(
        endpoint: endpoint,
        cluster: cluster,
        attribute: attribute,
      )];

  void _setState(MatterNodeState state) {
    if (_state == state) return;
    _state = state;
    if (!_states.isClosed) _states.add(state);
  }

  void _apply(ReportData data) {
    final changed = <AttributeReport>[];
    for (final report in data.attributes) {
      final value = report.value;
      if (!report.isSuccess || value == null) continue;
      _attributes[report.path] = value;
      changed.add(report);
    }
    if (changed.isNotEmpty && !_changes.isClosed) _changes.add(changed);
  }

  /// 配网刚结束时把已经建立好的会话交给节点。
  void _adopt(MatterExchangeManager manager, SecureSession session) {
    _session = session;
    _client = InteractionClient(manager, session);
    _parameters = session.peerParameters;
    _setState(MatterNodeState.connected);
    _rememberAddress(session);
  }

  void _rememberAddress(SecureSession session) {
    final peer = session.peerAddress;
    if (peer == null) return;
    if (addresses.isNotEmpty && addresses.first == peer) return;
    addresses = [
      peer,
      for (final a in addresses)
        if (a != peer) a,
    ];
    onAddressesChanged?.call(List.unmodifiable(addresses));
  }

  /// 报文通道换了：设备还记着旧地址，订阅的上报到不了我们。读一个很小的属性，
  /// 让设备从这个报文学到新地址。
  void _channelChanged() {
    final client = _client;
    if (client == null || _closed) return;
    unawaited(() async {
      try {
        await client.readAttribute(
          0,
          ClusterId.descriptor,
          GlobalAttribute.clusterRevision,
          timeout: const Duration(seconds: 15),
        );
      } catch (_) {
        _dropSession();
      }
    }());
  }

  void _dropSession([Object? error]) {
    final session = _session;
    final client = _client;
    _session = null;
    _client = null;
    client?.close();
    if (session != null) {
      _controller._manager?.removeSession(session, reason: error);
    }
    if (error != null) _lastError = error;
    if (!_closed) _setState(MatterNodeState.disconnected);
    _wakeMonitor?.complete();
    _wakeMonitor = null;
  }

  /// 在局域网里重新找这个节点的地址。找不到时返回 null，不抛异常。
  Future<List<DatagramAddress>?> _resolve() async {
    final instance = _controller.fabric
        .operationalInstanceName(nodeId)
        .toUpperCase();
    try {
      final found = await _controller.link.discover(
        kinds: const [MatterDeviceKinds.operational],
        timeout: const Duration(milliseconds: 2500),
      );
      for (final device in found) {
        if (device.instance.toUpperCase() != instance) continue;
        final resolved = device.datagramAddresses();
        if (resolved.isEmpty) continue;
        _parameters = device.sessionParameters;
        return resolved;
      }
    } catch (e) {
      _controller.log('matter: node ${_hex(nodeId)}: discovery failed: $e');
    }
    return null;
  }

  static String _hex(int id) => id.toUnsigned(64).toRadixString(16);

  /// 确保有一个可用的 CASE 会话。已知地址连不上时重新发现；设备不在线抛
  /// [MatterTimeoutException] 或 [MatterDeviceNotFoundException]，设备已经不在我们的
  /// Fabric 里抛 [MatterStatusException]。
  Future<void> connect() async {
    await _ensureClient();
  }

  Future<InteractionClient> _ensureClient() {
    if (_closed) {
      return Future.error(const MatterSessionClosedException('node closed'));
    }
    final client = _client;
    final session = _session;
    if (client != null && session != null && !session.isClosed) {
      return Future.value(client);
    }
    return _connecting ??= _connect().whenComplete(() => _connecting = null);
  }

  Future<InteractionClient> _connect() async {
    _dropSession();
    _setState(MatterNodeState.connecting);
    try {
      final manager = await _controller._ready();
      // 已知地址直接试，同时重新发现：地址变了（DHCP）的话不用等用户再点一次
      final discovery = _resolve();
      final known = List<DatagramAddress>.of(addresses);
      SecureSession? session;
      Object? failure;
      if (known.isNotEmpty) {
        try {
          session = await establishCase(
            manager,
            known,
            _controller.fabric,
            nodeId,
            peerParameters: _parameters,
          );
        } on MatterTimeoutException catch (e) {
          failure = e;
        }
      }
      if (session == null) {
        final resolved = await discovery;
        final fresh = resolved == null
            ? const <DatagramAddress>[]
            : [
                for (final a in resolved)
                  if (!known.contains(a)) a,
              ];
        if (fresh.isEmpty && known.isEmpty) {
          throw const MatterDeviceNotFoundException(
            'the device was not found on the network',
          );
        }
        if (fresh.isEmpty) throw failure!;
        session = await establishCase(
          manager,
          resolved!,
          _controller.fabric,
          nodeId,
          peerParameters: _parameters,
        );
        addresses = List.of(resolved);
      }
      if (_closed) {
        manager.removeSession(session);
        throw const MatterSessionClosedException('node closed');
      }
      _session = session;
      final client = _client = InteractionClient(manager, session);
      _lastError = null;
      _rememberAddress(session);
      _setState(MatterNodeState.connected);
      return client;
    } catch (e) {
      _lastError = e;
      _setState(MatterNodeState.disconnected);
      rethrow;
    }
  }

  Future<void> _acquire() async {
    if (_running < _maxConcurrentRequests) {
      _running++;
      return;
    }
    final waiter = Completer<void>();
    _waiting.add(waiter);
    await waiter.future;
  }

  void _release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeAt(0).complete();
    } else {
      _running--;
    }
  }

  /// 在会话上执行一次操作。请求没有送到（会话已经失效：设备重启过、地址变了）时
  /// 重建会话再试一次；请求送到了但应答没回来时不重试。
  Future<T> _run<T>(Future<T> Function(InteractionClient client) operation) async {
    await _acquire();
    try {
      for (var attempt = 0; ; attempt++) {
        final client = await _ensureClient();
        try {
          return await operation(client);
        } on MatterTimeoutException catch (e) {
          if (identical(client, _client)) _dropSession(e);
          if (e.delivered || attempt > 0) rethrow;
        } on MatterSessionClosedException catch (e) {
          if (identical(client, _client)) _dropSession(e);
          if (attempt > 0) rethrow;
        }
      }
    } finally {
      _release();
    }
  }

  /// 读一批属性（可以带通配）；结果同时进入缓存。
  Future<ReportData> read(
    List<AttributePath> paths, {
    bool fabricFiltered = true,
  }) async {
    final data = await _run(
      (client) => client.read(paths, fabricFiltered: fabricFiltered),
    );
    _apply(data);
    return data;
  }

  /// 读一个属性；结果同时进入缓存。
  Future<TlvElement> readAttribute(int endpoint, int cluster, int attribute) async {
    final value = await _run(
      (client) => client.readAttribute(endpoint, cluster, attribute),
    );
    _apply(
      ReportData([
        AttributeReport(
          endpoint: endpoint,
          cluster: cluster,
          attribute: attribute,
          value: value,
        ),
      ], const <EventReport>[]),
    );
    return value;
  }

  /// 写一个属性。
  Future<void> writeAttribute(
    int endpoint,
    int cluster,
    int attribute,
    TlvElement value, {
    Duration? timed,
  }) => _run(
    (client) =>
        client.writeAttribute(endpoint, cluster, attribute, value, timed: timed),
  );

  /// 调用一条命令。
  Future<InvokeResult> invoke(
    int endpoint,
    int cluster,
    int command, {
    TlvElement? fields,
    Duration? timed,
  }) => _run(
    (client) =>
        client.invoke(endpoint, cluster, command, fields: fields, timed: timed),
  );

  /// 节点的端点结构（来自缓存里的 Descriptor 簇；先 [readStructure] 或 [startMonitoring]）。
  List<MatterEndpointInfo> get endpoints {
    final ids = <int>{
      for (final path in _attributes.keys)
        if (path.cluster == ClusterId.descriptor) path.endpoint!,
    }.toList()..sort();
    List<int> ints(int endpoint, int attributeId) {
      final value = attribute(endpoint, ClusterId.descriptor, attributeId);
      if (value == null) return const <int>[];
      return [for (final item in value.children) ?item.asIntOrNull];
    }

    return [
      for (final id in ids)
        MatterEndpointInfo(
          id: id,
          deviceTypes: [
            for (final item
                in attribute(
                      id,
                      ClusterId.descriptor,
                      DescriptorAttribute.deviceTypeList,
                    )?.children ??
                    const <TlvElement>[])
              ?item[0]?.asIntOrNull,
          ],
          serverClusters: ints(id, DescriptorAttribute.serverList),
          parts: ints(id, DescriptorAttribute.partsList),
        ),
    ];
  }

  /// 读节点的结构与基本信息（各端点的 Descriptor、根端点的 Basic Information、
  /// 桥接设备的 Bridged Device Basic Information）。
  Future<List<MatterEndpointInfo>> readStructure() async {
    await read(const [
      AttributePath(cluster: ClusterId.descriptor),
      AttributePath(endpoint: 0, cluster: ClusterId.basicInformation),
      AttributePath(cluster: ClusterId.bridgedDeviceBasicInformation),
    ]);
    return endpoints;
  }

  /// 端点的显示名：桥接设备自己的名字，其次产品名，都没有时返回空串。
  String endpointLabel(int endpoint) {
    for (final (cluster, id) in const [
      (
        ClusterId.bridgedDeviceBasicInformation,
        BasicInformationAttribute.nodeLabel,
      ),
      (
        ClusterId.bridgedDeviceBasicInformation,
        BasicInformationAttribute.productName,
      ),
    ]) {
      final value = attribute(endpoint, cluster, id);
      if (value != null && value.type == TlvType.string && value.asString.isNotEmpty) {
        return value.asString;
      }
    }
    return '';
  }

  /// 开始监视：订阅节点的全部属性，断了自动重连、重新订阅。状态见 [states]，
  /// 数据见 [attributes] 与 [changes]。可以重复调用。
  void startMonitoring() {
    if (_closed || _monitoring) return;
    _monitoring = true;
    _monitorLoop = _monitor();
  }

  /// 停止监视（会话保留，读写照常可用）。
  Future<void> stopMonitoring() async {
    if (!_monitoring) return;
    _monitoring = false;
    _subscription?.cancel();
    _wakeMonitor?.complete();
    _wakeMonitor = null;
    await _monitorLoop;
    _monitorLoop = null;
  }

  /// 不等退避时间，立刻重新连接（应用回到前台、用户下拉刷新）。
  void reconnectNow() {
    _wakeMonitor?.complete();
    _wakeMonitor = null;
  }

  Future<void> _monitor() async {
    var delay = const Duration(seconds: 2);
    while (_monitoring && !_closed) {
      try {
        if (_attributes.isEmpty) await readStructure();
        final subscription = await _run(
          (client) => client.subscribe(
            const [AttributePath()],
            maxInterval: const Duration(seconds: 60),
            keepSubscriptions: false,
          ),
        );
        if (!_monitoring || _closed) {
          subscription.cancel();
          break;
        }
        _subscription = subscription;
        _apply(subscription.initial);
        delay = const Duration(seconds: 2);
        try {
          await for (final report in subscription.reports) {
            _apply(report);
          }
        } finally {
          _subscription = null;
        }
        if (!_monitoring || _closed) break;
        // 订阅正常结束 = 会话没了；下面重连
        _dropSession();
      } catch (e) {
        if (!_monitoring || _closed) break;
        _controller.log('matter: node ${_hex(nodeId)}: monitoring failed: $e');
        if (e is MatterTimeoutException || e is MatterSessionClosedException) {
          _dropSession(e);
        } else {
          _lastError = e;
        }
        // 设备已经不认我们了：重试没有意义，等用户处理
        if (e is MatterStatusException &&
            e.status.protocolCode == StatusReport.noSharedTrustRoots) {
          delay = const Duration(minutes: 5);
        }
      }
      if (!_monitoring || _closed) break;
      final wake = _wakeMonitor = Completer<void>();
      await Future.any<void>([wake.future, Future<void>.delayed(delay)]);
      if (identical(_wakeMonitor, wake)) _wakeMonitor = null;
      delay = delay * 2;
      if (delay > const Duration(seconds: 60)) {
        delay = const Duration(seconds: 60);
      }
    }
  }

  /// 把设备从我们的 Fabric 里移除（设备删除我们给它的凭据；别的生态不受影响）。
  Future<void> removeFromFabric() async {
    final index = await readAttribute(
      0,
      ClusterId.operationalCredentials,
      5, // CurrentFabricIndex
    );
    try {
      await invoke(
        0,
        ClusterId.operationalCredentials,
        0x0a, // RemoveFabric
        fields: TlvElement.struct([TlvElement.uint(index.asInt, tag: 0)]),
      );
    } on MatterTimeoutException {
      // 设备删掉凭据的同时也关掉了会话，应答可能回不来
    } on MatterSessionClosedException {
      // 同上
    }
    _dropSession();
  }

  /// 关闭这个节点的会话与订阅。
  Future<void> close() async {
    if (_closed) return;
    await stopMonitoring();
    _closed = true;
    _dropSession();
    for (final waiter in _waiting) {
      waiter.completeError(const MatterSessionClosedException('node closed'));
    }
    _waiting.clear();
    await _states.close();
    await _changes.close();
  }
}
