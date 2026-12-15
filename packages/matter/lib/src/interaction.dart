/// 交互模型（Interaction Model，Matter Core Specification 第 8、10 章）的客户端：
/// 读属性、写属性、调用命令、订阅。
///
/// 这一层与具体的簇无关：路径是数字，值是 TLV。各类设备怎么用这些数字，是应用里插件的事。
library;

import 'dart:async';
import 'dart:typed_data';

import 'exchange.dart';
import 'message.dart';
import 'session.dart';
import 'tlv.dart';

/// 交互模型的操作码。
abstract final class ImOpcode {
  static const int statusResponse = 0x01;
  static const int readRequest = 0x02;
  static const int subscribeRequest = 0x03;
  static const int subscribeResponse = 0x04;
  static const int reportData = 0x05;
  static const int writeRequest = 0x06;
  static const int writeResponse = 0x07;
  static const int invokeRequest = 0x08;
  static const int invokeResponse = 0x09;
  static const int timedRequest = 0x0a;
}

/// 我们声明支持的交互模型版本。
const int interactionModelRevision = 12;

/// 交互模型的状态码（§8.10）。
abstract final class ImStatus {
  static const int success = 0x00;
  static const int failure = 0x01;
  static const int invalidSubscription = 0x7d;
  static const int unsupportedAccess = 0x7e;
  static const int unsupportedEndpoint = 0x7f;
  static const int invalidAction = 0x80;
  static const int unsupportedCommand = 0x81;
  static const int invalidCommand = 0x85;
  static const int unsupportedAttribute = 0x86;
  static const int constraintError = 0x87;
  static const int unsupportedWrite = 0x88;
  static const int resourceExhausted = 0x89;
  static const int notFound = 0x8b;
  static const int unreportableAttribute = 0x8c;
  static const int invalidDataType = 0x8d;
  static const int unsupportedRead = 0x8f;
  static const int dataVersionMismatch = 0x92;
  static const int timeout = 0x94;
  static const int busy = 0x9c;
  static const int unsupportedCluster = 0xc3;
  static const int needsTimedInteraction = 0xc6;
  static const int unsupportedEvent = 0xc7;
  static const int pathsExhausted = 0xc8;
  static const int timedRequestMismatch = 0xc9;
  static const int failsafeRequired = 0xca;
  static const int invalidInState = 0xcb;
  static const int noCommandResponse = 0xcc;

  /// 状态码的名字（给日志和错误提示用）。
  static String name(int status) => switch (status) {
    success => 'success',
    failure => 'failure',
    invalidSubscription => 'invalid subscription',
    unsupportedAccess => 'access denied',
    unsupportedEndpoint => 'unsupported endpoint',
    invalidAction => 'invalid action',
    unsupportedCommand => 'unsupported command',
    invalidCommand => 'invalid command',
    unsupportedAttribute => 'unsupported attribute',
    constraintError => 'constraint error',
    unsupportedWrite => 'attribute is not writable',
    resourceExhausted => 'resource exhausted',
    notFound => 'not found',
    unreportableAttribute => 'unreportable attribute',
    invalidDataType => 'invalid data type',
    unsupportedRead => 'attribute is not readable',
    dataVersionMismatch => 'data version mismatch',
    timeout => 'timeout',
    busy => 'busy',
    unsupportedCluster => 'unsupported cluster',
    needsTimedInteraction => 'needs a timed interaction',
    unsupportedEvent => 'unsupported event',
    pathsExhausted => 'too many paths',
    timedRequestMismatch => 'timed request mismatch',
    failsafeRequired => 'fail-safe required',
    invalidInState => 'invalid in the current state',
    noCommandResponse => 'no command response',
    _ => 'status 0x${status.toRadixString(16)}',
  };
}

/// 设备用状态码拒绝了一次读 / 写 / 调用。
class MatterInteractionException implements Exception {
  const MatterInteractionException(this.status, {this.clusterStatus, this.what});

  final int status;

  /// 簇自己定义的状态码（有的话）。
  final int? clusterStatus;

  /// 是在做什么的时候被拒绝的。
  final String? what;

  @override
  String toString() {
    final cluster = clusterStatus == null ? '' : ' (cluster status $clusterStatus)';
    final prefix = what == null ? '' : '$what: ';
    return 'MatterInteractionException: $prefix${ImStatus.name(status)}$cluster';
  }
}

/// 属性路径；为 null 的部分是通配。
class AttributePath {
  const AttributePath({this.endpoint, this.cluster, this.attribute});

  final int? endpoint;
  final int? cluster;
  final int? attribute;

  TlvElement toTlv({int? tag}) => TlvElement.list([
    if (endpoint != null) TlvElement.uint(endpoint!, tag: 2),
    if (cluster != null) TlvElement.uint(cluster!, tag: 3),
    if (attribute != null) TlvElement.uint(attribute!, tag: 4),
  ], tag: tag);

  @override
  bool operator ==(Object other) =>
      other is AttributePath &&
      other.endpoint == endpoint &&
      other.cluster == cluster &&
      other.attribute == attribute;

  @override
  int get hashCode => Object.hash(endpoint, cluster, attribute);

  @override
  String toString() =>
      '${endpoint ?? '*'}/${_hex(cluster)}/${_hex(attribute)}';
}

String _hex(int? v) => v == null ? '*' : '0x${v.toRadixString(16)}';

/// 事件路径；为 null 的部分是通配。
class EventPath {
  const EventPath({this.endpoint, this.cluster, this.event, this.urgent = false});

  final int? endpoint;
  final int? cluster;
  final int? event;
  final bool urgent;

  TlvElement toTlv({int? tag}) => TlvElement.list([
    if (endpoint != null) TlvElement.uint(endpoint!, tag: 1),
    if (cluster != null) TlvElement.uint(cluster!, tag: 2),
    if (event != null) TlvElement.uint(event!, tag: 3),
    if (urgent) const TlvElement.boolean(true, tag: 4),
  ], tag: tag);
}

/// 一个属性的上报：值，或者读它时的错误。
class AttributeReport {
  const AttributeReport({
    required this.endpoint,
    required this.cluster,
    required this.attribute,
    this.value,
    this.dataVersion,
    this.status = ImStatus.success,
    this.clusterStatus,
  });

  final int endpoint;
  final int cluster;
  final int attribute;

  /// 属性的值；[status] 不是成功时为 null。
  final TlvElement? value;
  final int? dataVersion;
  final int status;
  final int? clusterStatus;

  bool get isSuccess => status == ImStatus.success;

  AttributePath get path =>
      AttributePath(endpoint: endpoint, cluster: cluster, attribute: attribute);

  @override
  String toString() => isSuccess
      ? 'AttributeReport($path = $value)'
      : 'AttributeReport($path: ${ImStatus.name(status)})';
}

/// 一个事件的上报。
class EventReport {
  const EventReport({
    required this.endpoint,
    required this.cluster,
    required this.event,
    required this.number,
    this.priority = 0,
    this.data,
  });

  final int endpoint;
  final int cluster;
  final int event;

  /// 事件序号（单调递增）。
  final int number;
  final int priority;
  final TlvElement? data;

  @override
  String toString() =>
      'EventReport($endpoint/${_hex(cluster)}/${_hex(event)} #$number $data)';
}

/// 一次上报的内容。
class ReportData {
  const ReportData(this.attributes, this.events);

  final List<AttributeReport> attributes;
  final List<EventReport> events;

  bool get isEmpty => attributes.isEmpty && events.isEmpty;
}

/// 一次命令调用的结果。
class InvokeResult {
  const InvokeResult({this.responseCommand, this.fields});

  /// 设备回了一条应答命令时它的命令号；只回状态时为 null。
  final int? responseCommand;

  /// 应答命令的字段。
  final TlvElement? fields;
}

Uint8List _statusResponse(int status) => TlvElement.struct([
  TlvElement.uint(status, tag: 0),
  const TlvElement.uint(interactionModelRevision, tag: 0xff),
]).encode();

/// 把一串（可能分了块的）上报合并起来：列表类型的属性会被拆成"整体 + 逐项追加"发送。
class _ReportCollector {
  final Map<AttributePath, AttributeReport> _attributes =
      <AttributePath, AttributeReport>{};
  final List<EventReport> _events = <EventReport>[];

  void add(TlvElement report) {
    for (final item in report[1]?.children ?? const <TlvElement>[]) {
      final status = item[0];
      final data = item[1];
      if (data != null) {
        _addData(data);
      } else if (status != null) {
        _addStatus(status);
      }
    }
    for (final item in report[2]?.children ?? const <TlvElement>[]) {
      final data = item[1];
      if (data == null) continue;
      final path = data[0];
      final endpoint = path?[1]?.asIntOrNull;
      final cluster = path?[2]?.asIntOrNull;
      final event = path?[3]?.asIntOrNull;
      if (endpoint == null || cluster == null || event == null) continue;
      _events.add(
        EventReport(
          endpoint: endpoint,
          cluster: cluster,
          event: event,
          number: data[1]?.asIntOrNull ?? 0,
          priority: data[2]?.asIntOrNull ?? 0,
          data: data[7]?.withTag(null),
        ),
      );
    }
  }

  void _addData(TlvElement data) {
    final path = data[1];
    final endpoint = path?[2]?.asIntOrNull;
    final cluster = path?[3]?.asIntOrNull;
    final attribute = path?[4]?.asIntOrNull;
    final value = data[2];
    if (endpoint == null ||
        cluster == null ||
        attribute == null ||
        value == null) {
      return;
    }
    final key = AttributePath(
      endpoint: endpoint,
      cluster: cluster,
      attribute: attribute,
    );
    final version = data[0]?.asIntOrNull;
    final listIndex = path?[5];
    if (listIndex != null && listIndex.isNull) {
      // 往已有的列表里追加一项
      final previous = _attributes[key]?.value;
      final items = <TlvElement>[
        if (previous != null && previous.type == TlvType.array)
          ...previous.children,
        value.withTag(null),
      ];
      _attributes[key] = AttributeReport(
        endpoint: endpoint,
        cluster: cluster,
        attribute: attribute,
        value: TlvElement.array(items),
        dataVersion: version,
      );
      return;
    }
    _attributes[key] = AttributeReport(
      endpoint: endpoint,
      cluster: cluster,
      attribute: attribute,
      value: value.withTag(null),
      dataVersion: version,
    );
  }

  void _addStatus(TlvElement status) {
    final path = status[0];
    final endpoint = path?[2]?.asIntOrNull;
    final cluster = path?[3]?.asIntOrNull;
    final attribute = path?[4]?.asIntOrNull;
    if (endpoint == null || cluster == null || attribute == null) return;
    final ib = status[1];
    _attributes[AttributePath(
      endpoint: endpoint,
      cluster: cluster,
      attribute: attribute,
    )] = AttributeReport(
      endpoint: endpoint,
      cluster: cluster,
      attribute: attribute,
      status: ib?[0]?.asIntOrNull ?? ImStatus.failure,
      clusterStatus: ib?[1]?.asIntOrNull,
    );
  }

  ReportData take() {
    final data = ReportData(
      _attributes.values.toList(),
      List<EventReport>.of(_events),
    );
    _attributes.clear();
    _events.clear();
    return data;
  }
}

/// 一个订阅。设备在属性变化时上报，没有变化时也会按 [maxInterval] 定期发一个空的上报。
class MatterSubscription {
  MatterSubscription._(this._client, this.id, this.maxInterval, this.initial);

  final InteractionClient _client;

  /// 设备分配的订阅 id。
  final int id;

  /// 设备两次上报之间的最长间隔。
  final Duration maxInterval;

  /// 订阅建立时设备发来的全部当前值。
  final ReportData initial;

  final StreamController<ReportData> _reports =
      StreamController<ReportData>.broadcast();
  Timer? _liveness;
  bool _closed = false;

  /// 订阅建立之后的上报。设备在 [maxInterval] 加余量之内没有任何上报时，这个流以
  /// [MatterTimeoutException] 结束（订阅已经失效，需要重新订阅）；会话关闭时正常结束。
  Stream<ReportData> get reports => _reports.stream;

  bool get isClosed => _closed;

  void _touch() {
    _liveness?.cancel();
    if (_closed) return;
    // 余量：一次上报可能要重传几轮才到
    final limit =
        maxInterval +
        const Duration(seconds: 20) +
        _client._manager.profile.extraLatency * 4;
    _liveness = Timer(limit, () {
      _end(
        MatterTimeoutException(
          'no report from the device for ${limit.inSeconds} s',
        ),
      );
    });
  }

  void _deliver(ReportData data) {
    if (_closed) return;
    _touch();
    if (!data.isEmpty) _reports.add(data);
  }

  void _end([Object? error]) {
    if (_closed) return;
    _closed = true;
    _liveness?.cancel();
    _client._subscriptions.remove(id);
    if (error != null) _reports.addError(error);
    unawaited(_reports.close());
  }

  /// 本端不再关心这个订阅。设备下一次上报时会被告知订阅已取消。
  void cancel() => _end();
}

/// 在一个安全会话上的交互模型客户端。
class InteractionClient {
  InteractionClient(this._manager, this.session) {
    _manager.setUnsolicitedHandler(session, _onUnsolicited);
  }

  final MatterExchangeManager _manager;
  final MatterSession session;
  final Map<int, MatterSubscription> _subscriptions =
      <int, MatterSubscription>{};

  bool _closed = false;

  /// 会话结束：全部订阅随之结束。
  void close() {
    if (_closed) return;
    _closed = true;
    _manager.setUnsolicitedHandler(session, null);
    for (final subscription in _subscriptions.values.toList()) {
      subscription._end();
    }
  }

  Exchange _exchange() =>
      _manager.newExchange(session, MatterProtocol.interactionModel);

  int _status(ProtocolMessage message) {
    try {
      return TlvElement.decode(message.payload)[0]?.asIntOrNull ??
          ImStatus.failure;
    } on TlvException {
      return ImStatus.failure;
    }
  }

  TlvElement _decode(ProtocolMessage message) {
    try {
      return TlvElement.decode(message.payload);
    } on TlvException catch (e) {
      throw MatterMessageException(
        'malformed interaction model message: ${e.message}',
      );
    }
  }

  /// 读一批属性（路径可以带通配）。读不了的属性在结果里带着错误状态，不抛异常。
  Future<ReportData> read(
    List<AttributePath> attributes, {
    List<EventPath> events = const <EventPath>[],
    bool fabricFiltered = true,
    Duration? timeout,
  }) async {
    final exchange = _exchange();
    try {
      await exchange.send(
        ImOpcode.readRequest,
        TlvElement.struct([
          if (attributes.isNotEmpty)
            TlvElement.array([for (final p in attributes) p.toTlv()], tag: 0),
          if (events.isNotEmpty)
            TlvElement.array([for (final p in events) p.toTlv()], tag: 1),
          TlvElement.boolean(fabricFiltered, tag: 3),
          const TlvElement.uint(interactionModelRevision, tag: 0xff),
        ]).encode(),
      );
      final collector = _ReportCollector();
      while (true) {
        final message = await exchange.receive(timeout: timeout);
        if (message.opcode == ImOpcode.statusResponse) {
          throw MatterInteractionException(_status(message), what: 'read');
        }
        if (message.opcode != ImOpcode.reportData) {
          throw MatterMessageException('expected ReportData, got $message');
        }
        final report = _decode(message);
        collector.add(report);
        final more = report[3]?.asBool ?? false;
        final suppress = report[4]?.asBool ?? false;
        if (more || !suppress) {
          await exchange.send(
            ImOpcode.statusResponse,
            _statusResponse(ImStatus.success),
          );
        }
        if (!more) break;
      }
      return collector.take();
    } finally {
      await exchange.close();
    }
  }

  /// 读一个属性的值。设备报告错误时抛 [MatterInteractionException]。
  Future<TlvElement> readAttribute(
    int endpoint,
    int cluster,
    int attribute, {
    Duration? timeout,
  }) async {
    final path = AttributePath(
      endpoint: endpoint,
      cluster: cluster,
      attribute: attribute,
    );
    final data = await read([path], timeout: timeout);
    for (final report in data.attributes) {
      if (report.path != path) continue;
      if (!report.isSuccess) {
        throw MatterInteractionException(
          report.status,
          clusterStatus: report.clusterStatus,
          what: 'read $path',
        );
      }
      return report.value!;
    }
    throw MatterInteractionException(
      ImStatus.unsupportedAttribute,
      what: 'read $path',
    );
  }

  /// 需要"限时交互"的写 / 调用：先发 TimedRequest。
  Future<void> _timed(Exchange exchange, Duration window) async {
    await exchange.send(
      ImOpcode.timedRequest,
      TlvElement.struct([
        TlvElement.uint(window.inMilliseconds.clamp(1, 0xffff), tag: 0),
        const TlvElement.uint(interactionModelRevision, tag: 0xff),
      ]).encode(),
    );
    final reply = await exchange.receive();
    if (reply.opcode != ImOpcode.statusResponse) {
      throw MatterMessageException('expected StatusResponse, got $reply');
    }
    final status = _status(reply);
    if (status != ImStatus.success) {
      throw MatterInteractionException(status, what: 'timed request');
    }
  }

  /// 写一个属性。[timed] 不为 null 时按限时交互发送（门锁之类的簇要求这样）。
  /// 设备拒绝时抛 [MatterInteractionException]。
  Future<void> writeAttribute(
    int endpoint,
    int cluster,
    int attribute,
    TlvElement value, {
    Duration? timed,
  }) async {
    final path = AttributePath(
      endpoint: endpoint,
      cluster: cluster,
      attribute: attribute,
    );
    final exchange = _exchange();
    try {
      if (timed != null) await _timed(exchange, timed);
      await exchange.send(
        ImOpcode.writeRequest,
        TlvElement.struct([
          const TlvElement.boolean(false, tag: 0),
          TlvElement.boolean(timed != null, tag: 1),
          TlvElement.array([
            TlvElement.struct([path.toTlv(tag: 1), value.withTag(2)]),
          ], tag: 2),
          const TlvElement.boolean(false, tag: 3),
          const TlvElement.uint(interactionModelRevision, tag: 0xff),
        ]).encode(),
      );
      final reply = await exchange.receive();
      if (reply.opcode == ImOpcode.statusResponse) {
        throw MatterInteractionException(_status(reply), what: 'write $path');
      }
      if (reply.opcode != ImOpcode.writeResponse) {
        throw MatterMessageException('expected WriteResponse, got $reply');
      }
      for (final item in _decode(reply)[0]?.children ?? const <TlvElement>[]) {
        final status = item[1]?[0]?.asIntOrNull ?? ImStatus.failure;
        if (status != ImStatus.success) {
          throw MatterInteractionException(
            status,
            clusterStatus: item[1]?[1]?.asIntOrNull,
            what: 'write $path',
          );
        }
      }
    } finally {
      await exchange.close();
    }
  }

  /// 调用一条命令。[fields] 是命令的参数结构（没有参数时不给）；[timed] 不为 null 时按
  /// 限时交互发送。设备回了应答命令就返回它的字段；设备报告错误时抛
  /// [MatterInteractionException]。
  Future<InvokeResult> invoke(
    int endpoint,
    int cluster,
    int command, {
    TlvElement? fields,
    Duration? timed,
    Duration? timeout,
  }) async {
    final what = 'invoke $endpoint/${_hex(cluster)}/${_hex(command)}';
    final exchange = _exchange();
    try {
      if (timed != null) await _timed(exchange, timed);
      await exchange.send(
        ImOpcode.invokeRequest,
        TlvElement.struct([
          const TlvElement.boolean(false, tag: 0),
          TlvElement.boolean(timed != null, tag: 1),
          TlvElement.array([
            TlvElement.struct([
              TlvElement.list([
                TlvElement.uint(endpoint, tag: 0),
                TlvElement.uint(cluster, tag: 1),
                TlvElement.uint(command, tag: 2),
              ], tag: 0),
              (fields ?? const TlvElement.struct(<TlvElement>[])).withTag(1),
            ]),
          ], tag: 2),
          const TlvElement.uint(interactionModelRevision, tag: 0xff),
        ]).encode(),
      );
      final reply = await exchange.receive(timeout: timeout);
      if (reply.opcode == ImOpcode.statusResponse) {
        throw MatterInteractionException(_status(reply), what: what);
      }
      if (reply.opcode != ImOpcode.invokeResponse) {
        throw MatterMessageException('expected InvokeResponse, got $reply');
      }
      final responses = _decode(reply)[1]?.children ?? const <TlvElement>[];
      if (responses.isEmpty) return const InvokeResult();
      final response = responses.first;
      final status = response[1];
      if (status != null) {
        final code = status[1]?[0]?.asIntOrNull ?? ImStatus.failure;
        if (code != ImStatus.success) {
          throw MatterInteractionException(
            code,
            clusterStatus: status[1]?[1]?.asIntOrNull,
            what: what,
          );
        }
        return const InvokeResult();
      }
      final data = response[0];
      return InvokeResult(
        responseCommand: data?[0]?[2]?.asIntOrNull,
        fields: data?[1]?.withTag(null),
      );
    } finally {
      await exchange.close();
    }
  }

  /// 订阅一批属性（和事件）。[minInterval] / [maxInterval] 是希望的上报间隔范围，
  /// 设备可能把最长间隔调大。[keepSubscriptions] 为 false 时设备先取消这个会话上
  /// 已有的订阅。
  Future<MatterSubscription> subscribe(
    List<AttributePath> attributes, {
    List<EventPath> events = const <EventPath>[],
    Duration minInterval = Duration.zero,
    Duration maxInterval = const Duration(seconds: 60),
    bool keepSubscriptions = true,
    bool fabricFiltered = true,
  }) async {
    final exchange = _exchange();
    try {
      await exchange.send(
        ImOpcode.subscribeRequest,
        TlvElement.struct([
          TlvElement.boolean(keepSubscriptions, tag: 0),
          TlvElement.uint(minInterval.inSeconds.clamp(0, 0xffff), tag: 1),
          TlvElement.uint(maxInterval.inSeconds.clamp(1, 0xffff), tag: 2),
          if (attributes.isNotEmpty)
            TlvElement.array([for (final p in attributes) p.toTlv()], tag: 3),
          if (events.isNotEmpty)
            TlvElement.array([for (final p in events) p.toTlv()], tag: 4),
          TlvElement.boolean(fabricFiltered, tag: 7),
          const TlvElement.uint(interactionModelRevision, tag: 0xff),
        ]).encode(),
      );
      final collector = _ReportCollector();
      while (true) {
        final message = await exchange.receive();
        switch (message.opcode) {
          case ImOpcode.statusResponse:
            throw MatterInteractionException(
              _status(message),
              what: 'subscribe',
            );
          case ImOpcode.reportData:
            collector.add(_decode(message));
            await exchange.send(
              ImOpcode.statusResponse,
              _statusResponse(ImStatus.success),
            );
          case ImOpcode.subscribeResponse:
            final response = _decode(message);
            final id = response.field(0).asInt;
            final subscription = MatterSubscription._(
              this,
              id,
              Duration(seconds: response[2]?.asIntOrNull ?? maxInterval.inSeconds),
              collector.take(),
            );
            if (_closed) throw const MatterSessionClosedException();
            _subscriptions[id]?._end();
            _subscriptions[id] = subscription;
            subscription._touch();
            return subscription;
          default:
            throw MatterMessageException('unexpected $message while subscribing');
        }
      }
    } on TlvException catch (e) {
      throw MatterMessageException(
        'malformed subscribe response: ${e.message}',
      );
    } finally {
      await exchange.close();
    }
  }

  /// 设备主动发起的交换：订阅的上报。
  void _onUnsolicited(Exchange exchange, ProtocolMessage first) {
    unawaited(_handleReport(exchange, first));
  }

  Future<void> _handleReport(Exchange exchange, ProtocolMessage first) async {
    try {
      if (first.protocolId != MatterProtocol.interactionModel ||
          first.opcode != ImOpcode.reportData) {
        return;
      }
      var report = _decode(first);
      final subscription = _subscriptions[report[0]?.asIntOrNull];
      if (subscription == null) {
        // 不认识的订阅（已经取消，或者是上一次连接留下的）：让设备把它停掉
        await exchange.send(
          ImOpcode.statusResponse,
          _statusResponse(ImStatus.invalidSubscription),
        );
        return;
      }
      final collector = _ReportCollector();
      while (true) {
        collector.add(report);
        final more = report[3]?.asBool ?? false;
        final suppress = report[4]?.asBool ?? false;
        if (more || !suppress) {
          await exchange.send(
            ImOpcode.statusResponse,
            _statusResponse(ImStatus.success),
          );
        }
        if (!more) break;
        final next = await exchange.receive();
        if (next.opcode != ImOpcode.reportData) break;
        report = _decode(next);
      }
      subscription._deliver(collector.take());
    } catch (e) {
      _manager.log('matter: subscription report failed: $e');
    } finally {
      await exchange.close();
    }
  }
}
