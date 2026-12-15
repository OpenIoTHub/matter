/// 一个端点上的读、写和命令。界面与簇操作都只看见这个接口。
library;

import 'dart:async';

import 'clusters.dart';
import 'controller.dart';
import 'interaction.dart';
import 'tlv.dart';

/// 节点上的一个端点。
///
/// 路径都是数字：簇 id、属性 id、命令 id 见 Matter Application Cluster Specification，
/// 常用的在 [ClusterId] 等常量类里。值是 TLV。
abstract interface class MatterEndpointApi {
  /// 端点号。
  int get endpointId;

  /// 端点的显示名。
  String get name;

  /// 这个端点的设备类型 id（Descriptor 簇的 DeviceTypeList）。
  List<int> get deviceTypes;

  /// 这个端点上的服务端簇。
  List<int> get serverClusters;

  /// 设备当前是否连得上。连不上时缓存里仍是最后一次的值。
  bool get online;

  /// 属性值或 [online] 变化时通知。
  Stream<void> get changes;

  /// 缓存里的属性值；还没有读到时为 null。
  TlvElement? attribute(int cluster, int attribute);

  /// 缓存里某个簇的全部属性：属性 id → 值。
  Map<int, TlvElement> attributesOf(int cluster);

  /// 调用一条命令。设备拒绝时抛 [MatterInteractionException]。
  Future<InvokeResult> invoke(
    int cluster,
    int command, {
    TlvElement? fields,
    Duration? timed,
  });

  /// 写一个属性。
  Future<void> write(int cluster, int attribute, TlvElement value);

  /// 立即从设备读一个属性（同时更新缓存）。
  Future<TlvElement> read(int cluster, int attribute);
}

/// [MatterEndpointApi] 上常用的取值方法。
extension MatterEndpointValues on MatterEndpointApi {
  bool hasCluster(int cluster) => serverClusters.contains(cluster);

  /// 第一个不是工具类的设备类型；只有工具类时为 null。
  int? get primaryDeviceType {
    for (final type in deviceTypes) {
      if (!DeviceTypeId.utility.contains(type)) return type;
    }
    return null;
  }

  bool? boolAttribute(int cluster, int attribute) {
    final value = this.attribute(cluster, attribute)?.value;
    return value is bool ? value : null;
  }

  int? intAttribute(int cluster, int attribute) =>
      this.attribute(cluster, attribute)?.asIntOrNull;

  String? stringAttribute(int cluster, int attribute) {
    final value = this.attribute(cluster, attribute)?.value;
    return value is String ? value : null;
  }
}

/// 把一台 [MatterNode] 的状态流与属性变化流合成一个流，并为每个端点提供 [MatterEndpointApi]。
///
/// 创建时开始监视节点（订阅全部属性、断了自动重连），[close] 时停止。
class MatterNodeEndpoints {
  MatterNodeEndpoints(this.node, {this.nameOf}) {
    _states = node.states.listen((_) => _emit());
    _reports = node.changes.listen((_) => _emit());
    node.startMonitoring();
  }

  final MatterNode node;

  /// 用户给端点起的名字（没有时返回 null）。
  final String? Function(int endpoint)? nameOf;

  final StreamController<void> _changes = StreamController<void>.broadcast();
  late final StreamSubscription<MatterNodeState> _states;
  late final StreamSubscription<List<AttributeReport>> _reports;
  bool _closed = false;

  Stream<void> get changes => _changes.stream;

  bool get online => node.state == MatterNodeState.connected;

  Object? get lastError => node.lastError;

  List<MatterEndpointInfo> get endpoints => node.endpoints;

  MatterEndpointApi endpoint(MatterEndpointInfo info) =>
      _NodeEndpoint(this, info);

  void reconnect() => node.reconnectNow();

  void _emit() {
    if (!_closed && !_changes.isClosed) _changes.add(null);
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _states.cancel();
    await _reports.cancel();
    await node.stopMonitoring();
    await _changes.close();
  }
}

class _NodeEndpoint implements MatterEndpointApi {
  _NodeEndpoint(this._view, this._info);

  final MatterNodeEndpoints _view;
  final MatterEndpointInfo _info;

  MatterNode get _node => _view.node;

  @override
  int get endpointId => _info.id;

  @override
  String get name {
    final custom = _view.nameOf?.call(_info.id);
    if (custom != null && custom.isNotEmpty) return custom;
    final label = _node.endpointLabel(_info.id);
    if (label.isNotEmpty) return label;
    final type = _info.primaryDeviceType;
    return type == null ? '' : (DeviceTypeId.name(type) ?? '');
  }

  @override
  List<int> get deviceTypes => _info.deviceTypes;

  @override
  List<int> get serverClusters => _info.serverClusters;

  @override
  bool get online => _view.online;

  @override
  Stream<void> get changes => _view.changes;

  @override
  TlvElement? attribute(int cluster, int attribute) =>
      _node.attribute(_info.id, cluster, attribute);

  @override
  Map<int, TlvElement> attributesOf(int cluster) => {
    for (final entry in _node.attributes.entries)
      if (entry.key.endpoint == _info.id && entry.key.cluster == cluster)
        entry.key.attribute!: entry.value,
  };

  @override
  Future<InvokeResult> invoke(
    int cluster,
    int command, {
    TlvElement? fields,
    Duration? timed,
  }) => _node.invoke(_info.id, cluster, command, fields: fields, timed: timed);

  @override
  Future<void> write(int cluster, int attribute, TlvElement value) =>
      _node.writeAttribute(_info.id, cluster, attribute, value);

  @override
  Future<TlvElement> read(int cluster, int attribute) =>
      _node.readAttribute(_info.id, cluster, attribute);
}
