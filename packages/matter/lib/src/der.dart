/// 最小的 ASN.1 DER 编解码：够用来生成 Matter 证书对应的 X.509 待签名部分、
/// 解析设备的 CSR 与设备证明证书（DAC / PAI）。
library;

import 'dart:convert';
import 'dart:typed_data';

/// DER 数据不合法。
class DerException implements Exception {
  const DerException(this.message);

  final String message;

  @override
  String toString() => 'DerException: $message';
}

/// 常用的标签。
abstract final class DerTag {
  static const int boolean = 0x01;
  static const int integer = 0x02;
  static const int bitString = 0x03;
  static const int octetString = 0x04;
  static const int oid = 0x06;
  static const int utf8String = 0x0c;
  static const int printableString = 0x13;
  static const int ia5String = 0x16;
  static const int utcTime = 0x17;
  static const int generalizedTime = 0x18;
  static const int sequence = 0x30;
  static const int set = 0x31;

  /// 上下文相关、构造类型的 `[n]`。
  static int context(int n) => 0xa0 | n;
}

/// 一个 TLV：标签 + 内容。
Uint8List der(int tag, List<int> content) {
  final length = content.length;
  final out = BytesBuilder(copy: false)..addByte(tag);
  if (length < 0x80) {
    out.addByte(length);
  } else if (length <= 0xff) {
    out
      ..addByte(0x81)
      ..addByte(length);
  } else if (length <= 0xffff) {
    out
      ..addByte(0x82)
      ..addByte(length >> 8)
      ..addByte(length & 0xff);
  } else {
    throw const DerException('content too long');
  }
  out.add(content);
  return out.takeBytes();
}

/// 把若干段拼成一个构造类型（SEQUENCE、SET、`[n]`）。
Uint8List derConstructed(int tag, List<List<int>> parts) =>
    der(tag, [for (final part in parts) ...part]);

Uint8List derSequence(List<List<int>> parts) =>
    derConstructed(DerTag.sequence, parts);

/// 非负整数：内容是大端字节，最高位为 1 时前面补一个 0。
Uint8List derUnsignedInteger(List<int> bigEndian) {
  var start = 0;
  while (start < bigEndian.length - 1 && bigEndian[start] == 0) {
    start++;
  }
  final trimmed = bigEndian.sublist(start);
  if (trimmed.isEmpty) return der(DerTag.integer, const [0]);
  return der(DerTag.integer, [if (trimmed[0] & 0x80 != 0) 0, ...trimmed]);
}

Uint8List derSmallInteger(int value) {
  if (value < 0 || value > 0x7fffffff) {
    throw const DerException('integer out of range');
  }
  final bytes = <int>[];
  var v = value;
  do {
    bytes.insert(0, v & 0xff);
    v >>= 8;
  } while (v > 0);
  return derUnsignedInteger(bytes);
}

/// 点分形式的 OID。
Uint8List derOid(String dotted) {
  final arcs = [for (final part in dotted.split('.')) int.parse(part)];
  if (arcs.length < 2) throw DerException('bad OID $dotted');
  final content = <int>[arcs[0] * 40 + arcs[1]];
  for (final arc in arcs.skip(2)) {
    final chunk = <int>[arc & 0x7f];
    var v = arc >> 7;
    while (v > 0) {
      chunk.insert(0, 0x80 | (v & 0x7f));
      v >>= 7;
    }
    content.addAll(chunk);
  }
  return der(DerTag.oid, content);
}

Uint8List derUtf8String(String text) =>
    der(DerTag.utf8String, utf8.encode(text));

Uint8List derPrintableString(String text) =>
    der(DerTag.printableString, ascii.encode(text));

Uint8List derIa5String(String text) =>
    der(DerTag.ia5String, ascii.encode(text));

Uint8List derOctetString(List<int> bytes) => der(DerTag.octetString, bytes);

/// BIT STRING，[unusedBits] 是最后一个字节里没用到的位数。
Uint8List derBitString(List<int> bytes, {int unusedBits = 0}) =>
    der(DerTag.bitString, [unusedBits, ...bytes]);

Uint8List derBoolean(bool value) =>
    der(DerTag.boolean, [value ? 0xff : 0x00]);

String _two(int v) => v.toString().padLeft(2, '0');

/// 时间：2050 年之前用 UTCTime，之后用 GeneralizedTime（RFC 5280 §4.1.2.5）。
Uint8List derTime(DateTime time) {
  final t = time.toUtc();
  final tail =
      '${_two(t.month)}${_two(t.day)}${_two(t.hour)}${_two(t.minute)}'
      '${_two(t.second)}Z';
  if (t.year >= 1950 && t.year < 2050) {
    return der(DerTag.utcTime, ascii.encode('${_two(t.year % 100)}$tail'));
  }
  return der(
    DerTag.generalizedTime,
    ascii.encode('${t.year.toString().padLeft(4, '0')}$tail'),
  );
}

/// 解析出来的一个节点。
class DerNode {
  DerNode._(this.tag, this.bytes, this.content);

  final int tag;

  /// 整个节点（标签 + 长度 + 内容）。
  final Uint8List bytes;

  /// 内容部分。
  final Uint8List content;

  bool get isConstructed => tag & 0x20 != 0;

  List<DerNode>? _children;

  /// 构造类型的子节点。
  List<DerNode> get children {
    final cached = _children;
    if (cached != null) return cached;
    if (!isConstructed) return _children = const <DerNode>[];
    final out = <DerNode>[];
    var offset = 0;
    while (offset < content.length) {
      final child = parse(Uint8List.sublistView(content, offset));
      out.add(child);
      offset += child.bytes.length;
    }
    return _children = out;
  }

  /// BIT STRING 的数据（去掉"未用位数"那个字节）。
  Uint8List get bitStringBytes {
    if (tag != DerTag.bitString || content.isEmpty) {
      throw const DerException('not a BIT STRING');
    }
    return Uint8List.sublistView(content, 1);
  }

  /// 文本类型的内容。
  String get text => utf8.decode(content, allowMalformed: true);

  /// OID 的点分形式。
  String get oid {
    if (tag != DerTag.oid || content.isEmpty) {
      throw const DerException('not an OID');
    }
    final arcs = <int>[content[0] ~/ 40, content[0] % 40];
    var value = 0;
    for (final b in content.skip(1)) {
      value = (value << 7) | (b & 0x7f);
      if (b & 0x80 == 0) {
        arcs.add(value);
        value = 0;
      }
    }
    return arcs.join('.');
  }

  /// 解析 [data] 开头的一个节点（后面可以有别的数据）。
  static DerNode parse(Uint8List data) {
    if (data.length < 2) throw const DerException('truncated DER');
    final tag = data[0];
    if (tag & 0x1f == 0x1f) {
      throw const DerException('multi-byte tags are not supported');
    }
    var offset = 2;
    var length = data[1];
    if (length & 0x80 != 0) {
      final count = length & 0x7f;
      if (count == 0 || count > 3 || data.length < 2 + count) {
        throw const DerException('unsupported DER length');
      }
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | data[2 + i];
      }
      offset += count;
    }
    if (data.length < offset + length) {
      throw const DerException('truncated DER');
    }
    return DerNode._(
      tag,
      Uint8List.sublistView(data, 0, offset + length),
      Uint8List.sublistView(data, offset, offset + length),
    );
  }
}

/// ECDSA 签名：DER 的 `SEQUENCE { r, s }` → 64 字节的 `r || s`。
Uint8List ecdsaSignatureFromDer(Uint8List signature) {
  final node = DerNode.parse(signature);
  final parts = node.children;
  if (node.tag != DerTag.sequence || parts.length != 2) {
    throw const DerException('malformed ECDSA signature');
  }
  final out = Uint8List(64);
  for (var i = 0; i < 2; i++) {
    var bytes = parts[i].content;
    while (bytes.length > 32 && bytes[0] == 0) {
      bytes = Uint8List.sublistView(bytes, 1);
    }
    if (bytes.length > 32) throw const DerException('signature too long');
    out.setRange(i * 32 + 32 - bytes.length, i * 32 + 32, bytes);
  }
  return out;
}
