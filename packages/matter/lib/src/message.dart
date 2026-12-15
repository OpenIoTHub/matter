/// Matter 报文的头部编解码（Matter Core Specification §4.4）。
///
/// 一个报文 = 报文头（明文）+ 协议头与应用负载（安全会话里是密文）+ 16 字节 MIC。
library;

import 'dart:typed_data';

/// 协议号。
abstract final class MatterProtocol {
  static const int secureChannel = 0x0000;
  static const int interactionModel = 0x0001;
}

/// Secure Channel 协议的操作码。
abstract final class SecureChannelOpcode {
  static const int standaloneAck = 0x10;
  static const int pbkdfParamRequest = 0x20;
  static const int pbkdfParamResponse = 0x21;
  static const int pake1 = 0x22;
  static const int pake2 = 0x23;
  static const int pake3 = 0x24;
  static const int sigma1 = 0x30;
  static const int sigma2 = 0x31;
  static const int sigma3 = 0x32;
  static const int sigma2Resume = 0x33;
  static const int statusReport = 0x40;
}

/// 报文格式不对。
class MatterMessageException implements Exception {
  const MatterMessageException(this.message);

  final String message;

  @override
  String toString() => 'MatterMessageException: $message';
}

/// 报文头（不加密的部分）。
class MessageHeader {
  const MessageHeader({
    required this.sessionId,
    required this.messageCounter,
    this.securityFlags = 0,
    this.sourceNodeId,
    this.destinationNodeId,
    this.destinationGroupId,
  });

  /// 接收方为这个会话分配的 id；0 是未加密会话。
  final int sessionId;

  /// 安全标志：低 2 位是会话类型（0 单播、1 组播），其余位本实现不使用。
  final int securityFlags;

  final int messageCounter;

  /// 源节点 id（8 字节，按无符号数解释）；没有时为 null。
  final int? sourceNodeId;
  final int? destinationNodeId;
  final int? destinationGroupId;

  bool get isUnsecured => sessionId == 0 && (securityFlags & 0x03) == 0;

  bool get isGroup => (securityFlags & 0x03) == 1;

  /// 编码后的长度。
  int get length =>
      8 +
      (sourceNodeId != null ? 8 : 0) +
      (destinationNodeId != null ? 8 : (destinationGroupId != null ? 2 : 0));

  Uint8List encode() {
    final out = ByteData(length);
    var flags = 0;
    if (sourceNodeId != null) flags |= 0x04;
    if (destinationNodeId != null) {
      flags |= 0x01;
    } else if (destinationGroupId != null) {
      flags |= 0x02;
    }
    out.setUint8(0, flags);
    out.setUint16(1, sessionId, Endian.little);
    out.setUint8(3, securityFlags);
    out.setUint32(4, messageCounter, Endian.little);
    var offset = 8;
    if (sourceNodeId != null) {
      out.setUint64(offset, sourceNodeId!, Endian.little);
      offset += 8;
    }
    if (destinationNodeId != null) {
      out.setUint64(offset, destinationNodeId!, Endian.little);
    } else if (destinationGroupId != null) {
      out.setUint16(offset, destinationGroupId!, Endian.little);
    }
    return out.buffer.asUint8List();
  }

  /// 解码报文头，返回头部与它占的字节数。
  static (MessageHeader, int) decode(Uint8List packet) {
    if (packet.length < 8) {
      throw const MatterMessageException('packet shorter than the header');
    }
    final data = ByteData.sublistView(packet);
    final flags = data.getUint8(0);
    if ((flags >> 4) != 0) {
      throw MatterMessageException('unsupported message version ${flags >> 4}');
    }
    final securityFlags = data.getUint8(3);
    var offset = 8;
    int? source;
    int? destination;
    int? group;
    if (flags & 0x04 != 0) {
      if (packet.length < offset + 8) {
        throw const MatterMessageException('truncated source node id');
      }
      source = data.getInt64(offset, Endian.little);
      offset += 8;
    }
    switch (flags & 0x03) {
      case 1:
        if (packet.length < offset + 8) {
          throw const MatterMessageException('truncated destination node id');
        }
        destination = data.getInt64(offset, Endian.little);
        offset += 8;
      case 2:
        if (packet.length < offset + 2) {
          throw const MatterMessageException('truncated destination group id');
        }
        group = data.getUint16(offset, Endian.little);
        offset += 2;
      case 3:
        throw const MatterMessageException('reserved DSIZ value');
    }
    if (securityFlags & 0x20 != 0) {
      // 报文扩展：长度前缀的一块数据，跳过
      if (packet.length < offset + 2) {
        throw const MatterMessageException('truncated message extensions');
      }
      final extLength = data.getUint16(offset, Endian.little);
      offset += 2 + extLength;
      if (packet.length < offset) {
        throw const MatterMessageException('truncated message extensions');
      }
    }
    return (
      MessageHeader(
        sessionId: data.getUint16(1, Endian.little),
        securityFlags: securityFlags,
        messageCounter: data.getUint32(4, Endian.little),
        sourceNodeId: source,
        destinationNodeId: destination,
        destinationGroupId: group,
      ),
      offset,
    );
  }
}

/// 协议头 + 应用负载（安全会话里被加密的部分）。
class ProtocolMessage {
  const ProtocolMessage({
    required this.protocolId,
    required this.opcode,
    required this.exchangeId,
    required this.payload,
    this.isInitiator = false,
    this.requiresAck = false,
    this.ackedMessageCounter,
    this.vendorId,
  });

  final int protocolId;
  final int opcode;
  final int exchangeId;

  /// 发送方是这个交换的发起方。
  final bool isInitiator;

  /// 要求对端确认（MRP）。
  final bool requiresAck;

  /// 顺带确认的报文计数器。
  final int? ackedMessageCounter;

  final int? vendorId;
  final Uint8List payload;

  bool get isStandaloneAck =>
      protocolId == MatterProtocol.secureChannel &&
      opcode == SecureChannelOpcode.standaloneAck;

  Uint8List encode() {
    final hasAck = ackedMessageCounter != null;
    final hasVendor = vendorId != null;
    final headerLength = 6 + (hasVendor ? 2 : 0) + (hasAck ? 4 : 0);
    final out = Uint8List(headerLength + payload.length);
    final data = ByteData.sublistView(out);
    var flags = 0;
    if (isInitiator) flags |= 0x01;
    if (hasAck) flags |= 0x02;
    if (requiresAck) flags |= 0x04;
    if (hasVendor) flags |= 0x10;
    data.setUint8(0, flags);
    data.setUint8(1, opcode);
    data.setUint16(2, exchangeId, Endian.little);
    var offset = 4;
    if (hasVendor) {
      data.setUint16(offset, vendorId!, Endian.little);
      offset += 2;
    }
    data.setUint16(offset, protocolId, Endian.little);
    offset += 2;
    if (hasAck) {
      data.setUint32(offset, ackedMessageCounter!, Endian.little);
      offset += 4;
    }
    out.setRange(offset, out.length, payload);
    return out;
  }

  static ProtocolMessage decode(Uint8List bytes) {
    if (bytes.length < 6) {
      throw const MatterMessageException('truncated protocol header');
    }
    final data = ByteData.sublistView(bytes);
    final flags = data.getUint8(0);
    final opcode = data.getUint8(1);
    final exchangeId = data.getUint16(2, Endian.little);
    var offset = 4;
    int? vendor;
    if (flags & 0x10 != 0) {
      if (bytes.length < offset + 4) {
        throw const MatterMessageException('truncated protocol header');
      }
      vendor = data.getUint16(offset, Endian.little);
      offset += 2;
    }
    final protocolId = data.getUint16(offset, Endian.little);
    offset += 2;
    int? acked;
    if (flags & 0x02 != 0) {
      if (bytes.length < offset + 4) {
        throw const MatterMessageException('truncated acknowledgement');
      }
      acked = data.getUint32(offset, Endian.little);
      offset += 4;
    }
    if (flags & 0x08 != 0) {
      // 安全扩展：长度前缀的一块数据，跳过
      if (bytes.length < offset + 2) {
        throw const MatterMessageException('truncated secured extensions');
      }
      offset += 2 + data.getUint16(offset, Endian.little);
      if (bytes.length < offset) {
        throw const MatterMessageException('truncated secured extensions');
      }
    }
    return ProtocolMessage(
      protocolId: protocolId,
      opcode: opcode,
      exchangeId: exchangeId,
      isInitiator: flags & 0x01 != 0,
      requiresAck: flags & 0x04 != 0,
      ackedMessageCounter: acked,
      vendorId: vendor,
      payload: Uint8List.sublistView(bytes, offset),
    );
  }

  @override
  String toString() =>
      'ProtocolMessage(protocol=0x${protocolId.toRadixString(16)} '
      'opcode=0x${opcode.toRadixString(16)} exchange=$exchangeId '
      '${isInitiator ? 'I' : ''}${requiresAck ? 'R' : ''}'
      '${ackedMessageCounter == null ? '' : 'A'} ${payload.length} bytes)';
}

/// Secure Channel 的 StatusReport（§4.11.1.3）。
class StatusReport {
  const StatusReport(this.generalCode, this.protocolId, this.protocolCode);

  final int generalCode;
  final int protocolId;
  final int protocolCode;

  static const int generalSuccess = 0;
  static const int generalFailure = 1;
  static const int generalBusy = 8;

  /// Secure Channel 的协议码。
  static const int sessionEstablishmentSuccess = 0;
  static const int noSharedTrustRoots = 1;
  static const int invalidParameter = 2;
  static const int closeSession = 3;
  static const int busy = 4;

  bool get isSuccess =>
      generalCode == generalSuccess &&
      protocolId == MatterProtocol.secureChannel &&
      protocolCode == sessionEstablishmentSuccess;

  bool get isCloseSession =>
      generalCode == generalSuccess &&
      protocolId == MatterProtocol.secureChannel &&
      protocolCode == closeSession;

  Uint8List encode() {
    final out = ByteData(8);
    out.setUint16(0, generalCode, Endian.little);
    out.setUint32(2, protocolId, Endian.little);
    out.setUint16(6, protocolCode, Endian.little);
    return out.buffer.asUint8List();
  }

  static StatusReport decode(Uint8List payload) {
    if (payload.length < 8) {
      throw const MatterMessageException('truncated status report');
    }
    final data = ByteData.sublistView(payload);
    return StatusReport(
      data.getUint16(0, Endian.little),
      data.getUint32(2, Endian.little),
      data.getUint16(6, Endian.little),
    );
  }

  /// 给人看的说明。
  String get description {
    if (protocolId == MatterProtocol.secureChannel) {
      final what = switch (protocolCode) {
        sessionEstablishmentSuccess => 'success',
        noSharedTrustRoots => 'no shared trust roots',
        invalidParameter => 'invalid parameter',
        closeSession => 'close session',
        busy => 'busy',
        _ => 'code $protocolCode',
      };
      return 'secure channel: $what (general code $generalCode)';
    }
    return 'general code $generalCode, protocol '
        '0x${protocolId.toRadixString(16)} code $protocolCode';
  }

  @override
  String toString() => 'StatusReport($description)';
}
