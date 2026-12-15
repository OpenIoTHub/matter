/// Matter TLV 编解码（Matter Core Specification 附录 A）。
///
/// 解码结果是一棵 [TlvElement] 树；编码时由调用方用带类型的构造函数给出每个值
/// （`uint` 与 `sint` 在线上是两种类型，设备按数据模型严格校验，不能靠数值猜）。
library;

import 'dart:convert';
import 'dart:typed_data';

/// TLV 元素的类型。
enum TlvType {
  signed,
  unsigned,
  boolean,
  float32,
  float64,
  string,
  bytes,
  nil,
  struct,
  array,
  list,
}

/// TLV 数据不合法。
class TlvException implements Exception {
  const TlvException(this.message);

  final String message;

  @override
  String toString() => 'TlvException: $message';
}

/// 一个 TLV 元素。
///
/// [tag] 为 null 表示匿名标签，0–255 是上下文标签；带 profile 的标签（本实现只读不写）
/// 解码为 `0x1_0000_0000 | profile 部分 << 32 | 标签号`，不会与上下文标签混淆。
///
/// [value] 的 Dart 类型：整数为 `int`（8 字节无符号数超过 2^63 时按补码回绕为负数），
/// 布尔 `bool`，浮点 `double`，字符串 `String`，字节串 `Uint8List`，空值 `null`，
/// 容器（结构 / 数组 / 列表）为 `List<TlvElement>`。
class TlvElement {
  const TlvElement(this.type, this.value, {this.tag});

  /// 无符号整数。
  const TlvElement.uint(int value, {int? tag})
    : this(TlvType.unsigned, value, tag: tag);

  /// 有符号整数。
  const TlvElement.sint(int value, {int? tag})
    : this(TlvType.signed, value, tag: tag);

  const TlvElement.boolean(bool value, {int? tag})
    : this(TlvType.boolean, value, tag: tag);

  const TlvElement.float32(double value, {int? tag})
    : this(TlvType.float32, value, tag: tag);

  const TlvElement.float64(double value, {int? tag})
    : this(TlvType.float64, value, tag: tag);

  const TlvElement.string(String value, {int? tag})
    : this(TlvType.string, value, tag: tag);

  const TlvElement.bytes(Uint8List value, {int? tag})
    : this(TlvType.bytes, value, tag: tag);

  const TlvElement.nil({int? tag}) : this(TlvType.nil, null, tag: tag);

  /// 结构：成员带上下文标签。
  const TlvElement.struct(List<TlvElement> children, {int? tag})
    : this(TlvType.struct, children, tag: tag);

  /// 数组：成员都是匿名的。
  const TlvElement.array(List<TlvElement> children, {int? tag})
    : this(TlvType.array, children, tag: tag);

  /// 列表：成员可以带标签也可以匿名，顺序有意义（路径用它）。
  const TlvElement.list(List<TlvElement> children, {int? tag})
    : this(TlvType.list, children, tag: tag);

  /// 用 `{标签: 元素}` 写一个结构；值为 null 的成员略去（可选字段）。
  factory TlvElement.fields(Map<int, TlvElement?> fields, {int? tag}) =>
      TlvElement.struct([
        for (final entry in fields.entries)
          if (entry.value != null) entry.value!.withTag(entry.key),
      ], tag: tag);

  final int? tag;
  final TlvType type;
  final Object? value;

  bool get isContainer =>
      type == TlvType.struct || type == TlvType.array || type == TlvType.list;

  bool get isNull => type == TlvType.nil;

  /// 同一个值换一个标签。
  TlvElement withTag(int? tag) =>
      tag == this.tag ? this : TlvElement(type, value, tag: tag);

  /// 容器的成员；不是容器时为空。
  List<TlvElement> get children =>
      isContainer ? value! as List<TlvElement> : const <TlvElement>[];

  /// 容器里上下文标签为 [tag] 的第一个成员。
  TlvElement? operator [](int tag) {
    for (final child in children) {
      if (child.tag == tag) return child;
    }
    return null;
  }

  /// 必须存在的成员。
  TlvElement field(int tag) =>
      this[tag] ?? (throw TlvException('missing field $tag'));

  int get asInt {
    final v = value;
    if ((type == TlvType.unsigned || type == TlvType.signed) && v is int) {
      return v;
    }
    throw TlvException('expected an integer, got ${type.name}');
  }

  int? get asIntOrNull =>
      (type == TlvType.unsigned || type == TlvType.signed) ? value as int : null;

  bool get asBool {
    final v = value;
    if (v is bool) return v;
    throw TlvException('expected a boolean, got ${type.name}');
  }

  double get asDouble {
    final v = value;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    throw TlvException('expected a number, got ${type.name}');
  }

  String get asString {
    final v = value;
    if (type == TlvType.string && v is String) return v;
    throw TlvException('expected a string, got ${type.name}');
  }

  Uint8List get asBytes {
    final v = value;
    if (type == TlvType.bytes && v is Uint8List) return v;
    throw TlvException('expected a byte string, got ${type.name}');
  }

  /// 转成普通的 Dart 值：结构是 `Map<int, Object?>`（键为上下文标签；匿名成员按出现顺序
  /// 用负数下标 -1、-2…），数组与列表是 `List<Object?>`。给界面和日志用。
  Object? toDart() {
    switch (type) {
      case TlvType.struct:
        final out = <int, Object?>{};
        var anonymous = 0;
        for (final child in children) {
          out[child.tag ?? --anonymous] = child.toDart();
        }
        return out;
      case TlvType.array:
      case TlvType.list:
        return [for (final child in children) child.toDart()];
      default:
        return value;
    }
  }

  /// 编码为 TLV 字节。
  Uint8List encode() {
    final out = BytesBuilder(copy: false);
    _write(out, this);
    return out.takeBytes();
  }

  /// 解码恰好一个元素；后面有多余的字节算错误。
  static TlvElement decode(Uint8List bytes) {
    final reader = _Reader(bytes);
    final element = reader.readElement(0);
    if (element == null) throw const TlvException('unexpected end of container');
    if (reader.offset != bytes.length) {
      throw TlvException(
        '${bytes.length - reader.offset} trailing bytes after the element',
      );
    }
    return element;
  }

  @override
  String toString() {
    final prefix = tag == null ? '' : '$tag: ';
    switch (type) {
      case TlvType.struct:
        return '$prefix{${children.join(', ')}}';
      case TlvType.array:
        return '$prefix[${children.join(', ')}]';
      case TlvType.list:
        return '$prefix[[${children.join(', ')}]]';
      case TlvType.bytes:
        return '$prefix${_hex(value! as Uint8List)}';
      case TlvType.string:
        return '$prefix"$value"';
      case TlvType.nil:
        return '${prefix}null';
      default:
        return '$prefix$value';
    }
  }
}

String _hex(Uint8List bytes) {
  final sb = StringBuffer('h\'');
  for (final b in bytes) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  sb.write('\'');
  return sb.toString();
}

const int _typeSigned = 0x00;
const int _typeUnsigned = 0x04;
const int _typeFalse = 0x08;
const int _typeTrue = 0x09;
const int _typeFloat32 = 0x0a;
const int _typeFloat64 = 0x0b;
const int _typeString = 0x0c;
const int _typeBytes = 0x10;
const int _typeNull = 0x14;
const int _typeStruct = 0x15;
const int _typeArray = 0x16;
const int _typeList = 0x17;
const int _typeEnd = 0x18;

/// 带 profile 的标签在 [TlvElement.tag] 里的标记位。
const int tlvProfileTagFlag = 0x100000000;

/// 嵌套层数上限：防止恶意数据把栈耗尽。
const int _maxDepth = 32;

void _writeControl(BytesBuilder out, int? tag, int type) {
  if (tag == null) {
    out.addByte(type);
  } else if (tag >= 0 && tag <= 0xff) {
    out.addByte(0x20 | type);
    out.addByte(tag);
  } else {
    throw TlvException('only anonymous and context tags can be written: $tag');
  }
}

/// 第 [i] 种宽度（1、2、4、8 字节）的小端整数。
void _writeLe(BytesBuilder out, int value, int widthIndex) {
  final width = 1 << widthIndex;
  final data = ByteData(8)..setUint64(0, value, Endian.little);
  out.add(data.buffer.asUint8List(0, width));
}

int _unsignedWidth(int v) {
  if (v < 0) return 3; // ≥ 2^63
  if (v <= 0xff) return 0;
  if (v <= 0xffff) return 1;
  if (v <= 0xffffffff) return 2;
  return 3;
}

int _signedWidth(int v) {
  if (v >= -0x80 && v <= 0x7f) return 0;
  if (v >= -0x8000 && v <= 0x7fff) return 1;
  if (v >= -0x80000000 && v <= 0x7fffffff) return 2;
  return 3;
}

void _write(BytesBuilder out, TlvElement e) {
  switch (e.type) {
    case TlvType.unsigned:
      final v = e.value! as int;
      final w = _unsignedWidth(v);
      _writeControl(out, e.tag, _typeUnsigned + w);
      _writeLe(out, v, w);
    case TlvType.signed:
      final v = e.value! as int;
      final w = _signedWidth(v);
      _writeControl(out, e.tag, _typeSigned + w);
      _writeLe(out, v, w);
    case TlvType.boolean:
      _writeControl(out, e.tag, (e.value! as bool) ? _typeTrue : _typeFalse);
    case TlvType.float32:
      _writeControl(out, e.tag, _typeFloat32);
      final data = ByteData(4)
        ..setFloat32(0, e.value! as double, Endian.little);
      out.add(data.buffer.asUint8List());
    case TlvType.float64:
      _writeControl(out, e.tag, _typeFloat64);
      final data = ByteData(8)
        ..setFloat64(0, e.value! as double, Endian.little);
      out.add(data.buffer.asUint8List());
    case TlvType.string:
      final bytes = utf8.encode(e.value! as String);
      final w = _unsignedWidth(bytes.length);
      _writeControl(out, e.tag, _typeString + w);
      _writeLe(out, bytes.length, w);
      out.add(bytes);
    case TlvType.bytes:
      final bytes = e.value! as Uint8List;
      final w = _unsignedWidth(bytes.length);
      _writeControl(out, e.tag, _typeBytes + w);
      _writeLe(out, bytes.length, w);
      out.add(bytes);
    case TlvType.nil:
      _writeControl(out, e.tag, _typeNull);
    case TlvType.struct:
    case TlvType.array:
    case TlvType.list:
      _writeControl(
        out,
        e.tag,
        e.type == TlvType.struct
            ? _typeStruct
            : (e.type == TlvType.array ? _typeArray : _typeList),
      );
      for (final child in e.children) {
        _write(out, child);
      }
      out.addByte(_typeEnd);
  }
}

class _Reader {
  _Reader(this.bytes)
    : _data = ByteData.sublistView(bytes);

  final Uint8List bytes;
  final ByteData _data;
  int offset = 0;

  void _need(int n) {
    if (n < 0 || offset + n > bytes.length) {
      throw const TlvException('truncated TLV');
    }
  }

  int _u8() {
    _need(1);
    return bytes[offset++];
  }

  int _le(int width, {bool signed = false}) {
    _need(width);
    final int v;
    switch (width) {
      case 1:
        v = signed ? _data.getInt8(offset) : _data.getUint8(offset);
      case 2:
        v = signed
            ? _data.getInt16(offset, Endian.little)
            : _data.getUint16(offset, Endian.little);
      case 4:
        v = signed
            ? _data.getInt32(offset, Endian.little)
            : _data.getUint32(offset, Endian.little);
      default:
        // 8 字节无符号数超过 2^63 时回绕为负数
        v = _data.getInt64(offset, Endian.little);
    }
    offset += width;
    return v;
  }

  /// 读一个元素；遇到容器结束标记时返回 null。
  TlvElement? readElement(int depth) {
    final control = _u8();
    final tagControl = control >> 5;
    final type = control & 0x1f;
    int? tag;
    switch (tagControl) {
      case 0:
        tag = null;
      case 1:
        tag = _u8();
      case 2 || 4:
        tag = tlvProfileTagFlag | (tagControl << 40) | _le(2);
      case 3 || 5:
        tag = tlvProfileTagFlag | (tagControl << 40) | (_le(4) & 0xffffffff);
      case 6:
        final profile = _le(4) & 0xffffffff;
        tag = tlvProfileTagFlag | (tagControl << 40) | (profile << 8) | _le(2);
      default:
        final profile = _le(4) & 0xffffffff;
        tag =
            tlvProfileTagFlag |
            (tagControl << 40) |
            (profile << 8) |
            (_le(4) & 0xff);
    }
    if (type == _typeEnd) {
      if (tagControl != 0) {
        throw const TlvException('end-of-container with a tag');
      }
      return null;
    }
    if (type < _typeUnsigned) {
      return TlvElement.sint(_le(1 << type, signed: true), tag: tag);
    }
    if (type < _typeFalse) {
      return TlvElement.uint(_le(1 << (type - _typeUnsigned)), tag: tag);
    }
    switch (type) {
      case _typeFalse:
        return TlvElement.boolean(false, tag: tag);
      case _typeTrue:
        return TlvElement.boolean(true, tag: tag);
      case _typeFloat32:
        _need(4);
        final v = _data.getFloat32(offset, Endian.little);
        offset += 4;
        return TlvElement.float32(v, tag: tag);
      case _typeFloat64:
        _need(8);
        final v = _data.getFloat64(offset, Endian.little);
        offset += 8;
        return TlvElement.float64(v, tag: tag);
      case _typeNull:
        return TlvElement.nil(tag: tag);
      case _typeStruct || _typeArray || _typeList:
        if (depth >= _maxDepth) {
          throw const TlvException('TLV nested too deeply');
        }
        final children = <TlvElement>[];
        while (true) {
          final child = readElement(depth + 1);
          if (child == null) break;
          children.add(child);
        }
        return TlvElement(
          type == _typeStruct
              ? TlvType.struct
              : (type == _typeArray ? TlvType.array : TlvType.list),
          children,
          tag: tag,
        );
    }
    if (type >= _typeString && type < _typeNull) {
      final isBytes = type >= _typeBytes;
      final width = 1 << ((type - (isBytes ? _typeBytes : _typeString)) & 3);
      final length = _le(width);
      if (length < 0) throw const TlvException('string length out of range');
      _need(length);
      final data = Uint8List.sublistView(bytes, offset, offset + length);
      offset += length;
      if (isBytes) {
        return TlvElement.bytes(Uint8List.fromList(data), tag: tag);
      }
      final String text;
      try {
        text = utf8.decode(data);
      } on FormatException {
        throw const TlvException('string is not valid UTF-8');
      }
      return TlvElement.string(text, tag: tag);
    }
    throw TlvException('unknown TLV element type 0x${type.toRadixString(16)}');
  }
}
