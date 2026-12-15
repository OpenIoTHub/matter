/// Matter 配对码（Matter Core Specification §5.1）：二维码里的 `MT:` 字符串，
/// 以及包装上印的 11 位 / 21 位数字。
library;

import 'dart:typed_data';

/// 配对码不合法。
class MatterPairingCodeFormatException extends FormatException {
  const MatterPairingCodeFormatException(super.message);
}

/// 解析出来的配对信息。
class MatterPairingCode {
  const MatterPairingCode({
    required this.passcode,
    required this.shortDiscriminator,
    this.longDiscriminator,
    this.vendorId,
    this.productId,
    this.discoveryCapabilities,
    this.commissioningFlow = 0,
  });

  /// 解析用户输入：`MT:` 开头的是二维码内容，否则按数字配对码（可以带空格和短横线）。
  factory MatterPairingCode.parse(String input) {
    final text = input.trim();
    if (text.isEmpty) {
      throw const MatterPairingCodeFormatException('empty pairing code');
    }
    if (text.toUpperCase().startsWith('MT:')) return _parseQr(text.substring(3));
    return _parseManual(text.replaceAll(RegExp(r'[\s\-]'), ''));
  }

  /// 同 [MatterPairingCode.parse]，不合法时返回 null。
  static MatterPairingCode? tryParse(String input) {
    try {
      return MatterPairingCode.parse(input);
    } on FormatException {
      return null;
    }
  }

  /// 配对口令（27 位）。
  final int passcode;

  /// 判别码的高 4 位：数字配对码里只有它。
  final int shortDiscriminator;

  /// 完整的 12 位判别码：只有二维码里有。
  final int? longDiscriminator;

  final int? vendorId;
  final int? productId;

  /// 设备支持的发现方式（位：0 SoftAP、1 蓝牙、2 局域网）；只有二维码里有。
  final int? discoveryCapabilities;

  /// 配网流程：0 标准、1 用户先操作设备、2 厂商自定义。
  final int commissioningFlow;

  /// 设备广播的判别码 [discriminator]（12 位）是否和这个配对码对得上。
  bool matchesDiscriminator(int discriminator) {
    final long = longDiscriminator;
    return long != null
        ? discriminator == long
        : (discriminator >> 8) == shortDiscriminator;
  }

  /// 11 位数字配对码（不带厂商与产品 id）。
  String get manualCode {
    final first = shortDiscriminator >> 2;
    final second = ((shortDiscriminator & 0x3) << 14) | (passcode & 0x3fff);
    final third = passcode >> 14;
    final digits =
        '$first${second.toString().padLeft(5, '0')}'
        '${third.toString().padLeft(4, '0')}';
    return '$digits${_verhoeffCheckDigit(digits)}';
  }

  @override
  String toString() =>
      'MatterPairingCode(discriminator=${longDiscriminator ?? '$shortDiscriminator (short)'}'
      '${vendorId == null ? '' : ' vid=$vendorId pid=$productId'})';
}

/// 规范明令禁止的口令：太容易猜。
const Set<int> _invalidPasscodes = <int>{
  0,
  11111111,
  22222222,
  33333333,
  44444444,
  55555555,
  66666666,
  77777777,
  88888888,
  99999999,
  12345678,
  87654321,
};

void _checkPasscode(int passcode) {
  if (passcode <= 0 ||
      passcode > 99999998 ||
      _invalidPasscodes.contains(passcode)) {
    throw const MatterPairingCodeFormatException(
      'the pairing code contains an invalid passcode',
    );
  }
}

MatterPairingCode _parseManual(String digits) {
  if (!RegExp(r'^\d+$').hasMatch(digits)) {
    throw const MatterPairingCodeFormatException(
      'a pairing code consists of digits only',
    );
  }
  if (digits.length != 11 && digits.length != 21) {
    throw const MatterPairingCodeFormatException(
      'a pairing code has 11 or 21 digits',
    );
  }
  final body = digits.substring(0, digits.length - 1);
  if (_verhoeffCheckDigit(body) != int.parse(digits[digits.length - 1])) {
    throw const MatterPairingCodeFormatException(
      'the pairing code has a wrong check digit',
    );
  }
  final first = int.parse(digits[0]);
  if (first > 7) {
    throw const MatterPairingCodeFormatException('unsupported pairing code');
  }
  final hasVendor = first & 0x4 != 0;
  if (hasVendor != (digits.length == 21)) {
    throw const MatterPairingCodeFormatException(
      'the pairing code has the wrong length',
    );
  }
  final second = int.parse(digits.substring(1, 6));
  final third = int.parse(digits.substring(6, 10));
  if (second > 0xffff || third > 0x1fff) {
    throw const MatterPairingCodeFormatException('malformed pairing code');
  }
  final passcode = (second & 0x3fff) | (third << 14);
  _checkPasscode(passcode);
  int? vendorId;
  int? productId;
  if (hasVendor) {
    vendorId = int.parse(digits.substring(10, 15));
    productId = int.parse(digits.substring(15, 20));
    if (vendorId > 0xffff || productId > 0xffff) {
      throw const MatterPairingCodeFormatException('malformed pairing code');
    }
  }
  return MatterPairingCode(
    passcode: passcode,
    shortDiscriminator: ((first & 0x3) << 2) | (second >> 14),
    vendorId: vendorId,
    productId: productId,
    commissioningFlow: hasVendor ? 1 : 0,
  );
}

const String _base38 = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-.';

Uint8List _decodeBase38(String text) {
  final out = BytesBuilder();
  var offset = 0;
  while (offset < text.length) {
    final remaining = text.length - offset;
    final chars = remaining >= 5 ? 5 : remaining;
    final bytes = switch (chars) {
      5 => 3,
      4 => 2,
      2 => 1,
      _ =>
        throw const MatterPairingCodeFormatException('malformed QR code payload'),
    };
    var value = 0;
    for (var i = chars - 1; i >= 0; i--) {
      final digit = _base38.indexOf(text[offset + i].toUpperCase());
      if (digit < 0) {
        throw const MatterPairingCodeFormatException(
          'malformed QR code payload',
        );
      }
      value = value * 38 + digit;
    }
    if (value >= 1 << (8 * bytes)) {
      throw const MatterPairingCodeFormatException('malformed QR code payload');
    }
    for (var i = 0; i < bytes; i++) {
      out.addByte((value >> (8 * i)) & 0xff);
    }
    offset += chars;
  }
  return out.takeBytes();
}

MatterPairingCode _parseQr(String payload) {
  // 多个设备的二维码可以用 * 连接；这里只取第一个
  final first = payload.split('*').first;
  final bytes = _decodeBase38(first);
  if (bytes.length < 11) {
    throw const MatterPairingCodeFormatException('QR code payload is too short');
  }
  var position = 0;
  int bits(int count) {
    var value = 0;
    for (var i = 0; i < count; i++) {
      final bit = (bytes[position >> 3] >> (position & 7)) & 1;
      value |= bit << i;
      position++;
    }
    return value;
  }

  final version = bits(3);
  if (version != 0) {
    throw const MatterPairingCodeFormatException('unsupported QR code version');
  }
  final vendorId = bits(16);
  final productId = bits(16);
  final flow = bits(2);
  final capabilities = bits(8);
  final discriminator = bits(12);
  final passcode = bits(27);
  _checkPasscode(passcode);
  return MatterPairingCode(
    passcode: passcode,
    shortDiscriminator: discriminator >> 8,
    longDiscriminator: discriminator,
    vendorId: vendorId,
    productId: productId,
    discoveryCapabilities: capabilities,
    commissioningFlow: flow,
  );
}

const List<List<int>> _verhoeffD = <List<int>>[
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
  [1, 2, 3, 4, 0, 6, 7, 8, 9, 5],
  [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
  [3, 4, 0, 1, 2, 8, 9, 5, 6, 7],
  [4, 0, 1, 2, 3, 9, 5, 6, 7, 8],
  [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
  [6, 5, 9, 8, 7, 1, 0, 4, 3, 2],
  [7, 6, 5, 9, 8, 2, 1, 0, 4, 3],
  [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
  [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
];

const List<List<int>> _verhoeffP = <List<int>>[
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
  [1, 5, 7, 6, 2, 8, 3, 0, 9, 4],
  [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
  [8, 9, 1, 6, 0, 4, 3, 5, 2, 7],
  [9, 4, 5, 3, 1, 2, 6, 8, 7, 0],
  [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
  [2, 7, 9, 3, 8, 0, 6, 4, 1, 5],
  [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
];

const List<int> _verhoeffInverse = <int>[0, 4, 3, 2, 1, 5, 6, 7, 8, 9];

/// [digits]（不含校验位）的 Verhoeff 校验位。
int _verhoeffCheckDigit(String digits) {
  var c = 0;
  for (var i = 0; i < digits.length; i++) {
    final digit = digits.codeUnitAt(digits.length - 1 - i) - 0x30;
    c = _verhoeffD[c][_verhoeffP[(i + 1) % 8][digit]];
  }
  return _verhoeffInverse[c];
}
