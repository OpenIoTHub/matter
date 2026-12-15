/// Matter 运营证书（RCAC / ICAC / NOC，Matter Core Specification §6.5）。
///
/// 证书在线上是 TLV 编码的，但签名是对**等价的 X.509 待签名部分（DER）**做的，
/// 所以签发和校验都要把 TLV 里的字段还原成 X.509。这里还包括设备 CSR（PKCS#10）
/// 与设备证明证书（DAC / PAI，普通的 X.509）里用得到的那一点解析。
library;

import 'dart:typed_data';

import 'crypto.dart';
import 'der.dart';
import 'tlv.dart';

/// 证书不合法或校验不通过。
class MatterCertificateException implements Exception {
  const MatterCertificateException(this.message);

  final String message;

  @override
  String toString() => 'MatterCertificateException: $message';
}

/// Matter 纪元（2000-01-01T00:00:00Z）相对 Unix 纪元的秒数。
const int matterEpochOffsetSeconds = 946684800;

/// 证书时间：Matter 纪元秒 ↔ [DateTime]。0 表示"没有明确的到期时间"。
int matterTimeFromDate(DateTime time) =>
    time.toUtc().millisecondsSinceEpoch ~/ 1000 - matterEpochOffsetSeconds;

/// 64 位 id 的 16 位大写十六进制（超过 2^63 的值在 Dart 里是负数，按无符号数输出）。
String hex64(int value) => BigInt.from(
  value,
).toUnsigned(64).toRadixString(16).toUpperCase().padLeft(16, '0');

/// 可分辨名里各属性的 TLV 标签。
abstract final class DnTag {
  static const int commonName = 1;
  static const int nodeId = 17;
  static const int firmwareSigningId = 18;
  static const int icacId = 19;
  static const int rcacId = 20;
  static const int fabricId = 21;
  static const int nocCat = 22;
}

/// 标准属性：TLV 标签 → OID。标签加 0x80 表示值是 PrintableString。
const Map<int, String> _standardDnOids = <int, String>{
  1: '2.5.4.3',
  2: '2.5.4.4',
  3: '2.5.4.5',
  4: '2.5.4.6',
  5: '2.5.4.7',
  6: '2.5.4.8',
  7: '2.5.4.10',
  8: '2.5.4.11',
  9: '2.5.4.12',
  10: '2.5.4.41',
  11: '2.5.4.42',
  12: '2.5.4.43',
  13: '2.5.4.44',
  14: '2.5.4.46',
  15: '2.5.4.65',
  16: '0.9.2342.19200300.100.1.25',
};

/// Matter 专有属性的 OID 前缀：`1.3.6.1.4.1.37244.1.<n>`，标签 17 对应 n = 1。
const String _matterDnOidPrefix = '1.3.6.1.4.1.37244.1.';

/// 可分辨名里的一个属性。
class DnAttribute {
  const DnAttribute(this.tag, this.value);

  /// TLV 标签。
  final int tag;

  /// Matter 专有属性是 `int`，标准属性是 `String`。
  final Object value;

  Uint8List _toDer() {
    final Uint8List oid;
    final Uint8List encoded;
    if (tag >= DnTag.nodeId && tag <= 23) {
      final v = value as int;
      oid = derOid('$_matterDnOidPrefix${tag - 16}');
      encoded = derUtf8String(
        tag == DnTag.nocCat
            ? v.toRadixString(16).toUpperCase().padLeft(8, '0')
            : hex64(v),
      );
    } else {
      final base = tag & 0x7f;
      final name = _standardDnOids[base];
      if (name == null) {
        throw MatterCertificateException('unsupported DN attribute $tag');
      }
      oid = derOid(name);
      final text = value as String;
      encoded = base == 16
          ? derIa5String(text)
          : (tag & 0x80 != 0 ? derPrintableString(text) : derUtf8String(text));
    }
    return derConstructed(DerTag.set, [
      derSequence([oid, encoded]),
    ]);
  }
}

/// 证书扩展的 TLV 标签。
abstract final class _Ext {
  static const int basicConstraints = 1;
  static const int keyUsage = 2;
  static const int extendedKeyUsage = 3;
  static const int subjectKeyId = 4;
  static const int authorityKeyId = 5;
}

/// 密钥用途位（TLV 里的位与 X.509 的位号相同）。
abstract final class KeyUsage {
  static const int digitalSignature = 0x0001;
  static const int keyCertSign = 0x0020;
  static const int crlSign = 0x0040;
}

/// 一张 Matter 证书。
class MatterCertificate {
  MatterCertificate({
    required this.serialNumber,
    required this.issuer,
    required this.notBefore,
    required this.notAfter,
    required this.subject,
    required this.publicKey,
    required this.extensions,
    Uint8List? signature,
  }) : signature = signature ?? Uint8List(0);

  /// 序列号：X.509 INTEGER 的内容字节。
  final Uint8List serialNumber;
  final List<DnAttribute> issuer;

  /// 生效与到期时间（Matter 纪元秒；到期为 0 表示没有明确的到期时间）。
  final int notBefore;
  final int notAfter;
  final List<DnAttribute> subject;

  /// 65 字节的未压缩公钥。
  final Uint8List publicKey;

  /// 扩展，保持证书里的顺序（顺序参与签名）。
  final List<TlvElement> extensions;

  /// 64 字节的 `r || s`。
  Uint8List signature;

  int? _dnInt(List<DnAttribute> dn, int tag) {
    for (final attribute in dn) {
      if (attribute.tag == tag && attribute.value is int) {
        return attribute.value as int;
      }
    }
    return null;
  }

  int? get subjectNodeId => _dnInt(subject, DnTag.nodeId);
  int? get subjectFabricId => _dnInt(subject, DnTag.fabricId);
  int? get subjectRcacId => _dnInt(subject, DnTag.rcacId);
  int? get subjectIcacId => _dnInt(subject, DnTag.icacId);

  /// 主题里的 CASE 认证标签（CAT，§6.6）。
  List<int> get subjectCats => [
    for (final attribute in subject)
      if (attribute.tag == DnTag.nocCat && attribute.value is int)
        attribute.value as int,
  ];

  TlvElement? _extension(int tag) {
    for (final e in extensions) {
      if (e.tag == tag) return e;
    }
    return null;
  }

  bool get isCa => _extension(_Ext.basicConstraints)?[1]?.asBool ?? false;

  int get keyUsage => _extension(_Ext.keyUsage)?.asIntOrNull ?? 0;

  Uint8List? get subjectKeyId => _extension(_Ext.subjectKeyId)?.asBytes;

  Uint8List? get authorityKeyId => _extension(_Ext.authorityKeyId)?.asBytes;

  static TlvElement _dnToTlv(List<DnAttribute> dn, int tag) => TlvElement.list([
    for (final a in dn)
      a.value is int
          ? TlvElement.uint(a.value as int, tag: a.tag)
          : TlvElement.string(a.value as String, tag: a.tag),
  ], tag: tag);

  static List<DnAttribute> _dnFromTlv(TlvElement list) => [
    for (final child in list.children)
      if (child.tag != null)
        DnAttribute(
          child.tag!,
          child.type == TlvType.string ? child.asString : child.asInt,
        ),
  ];

  /// TLV 编码（带签名）。
  Uint8List encodeTlv() => TlvElement.struct([
    TlvElement.bytes(serialNumber, tag: 1),
    const TlvElement.uint(1, tag: 2), // ecdsa-with-sha256
    _dnToTlv(issuer, 3),
    TlvElement.uint(notBefore, tag: 4),
    TlvElement.uint(notAfter, tag: 5),
    _dnToTlv(subject, 6),
    const TlvElement.uint(1, tag: 7), // ec-pub-key
    const TlvElement.uint(1, tag: 8), // prime256v1
    TlvElement.bytes(publicKey, tag: 9),
    TlvElement.list(extensions, tag: 10),
    TlvElement.bytes(signature, tag: 11),
  ]).encode();

  /// 解析 TLV 编码的证书。
  static MatterCertificate decodeTlv(Uint8List bytes) {
    try {
      final root = TlvElement.decode(bytes);
      if (root.type != TlvType.struct) {
        throw const MatterCertificateException('certificate is not a structure');
      }
      if (root.field(2).asInt != 1 ||
          root.field(7).asInt != 1 ||
          root.field(8).asInt != 1) {
        throw const MatterCertificateException(
          'unsupported certificate algorithms',
        );
      }
      final publicKey = root.field(9).asBytes;
      if (publicKey.length != 65) {
        throw const MatterCertificateException('bad public key length');
      }
      return MatterCertificate(
        serialNumber: root.field(1).asBytes,
        issuer: _dnFromTlv(root.field(3)),
        notBefore: root.field(4).asInt,
        notAfter: root.field(5).asInt,
        subject: _dnFromTlv(root.field(6)),
        publicKey: publicKey,
        extensions: root.field(10).children,
        signature: root.field(11).asBytes,
      );
    } on TlvException catch (e) {
      throw MatterCertificateException('malformed certificate: ${e.message}');
    }
  }

  static Uint8List _timeToDer(int matterSeconds) {
    if (matterSeconds == 0) {
      // 没有明确的到期时间：X.509 里写 99991231235959Z
      return derTime(DateTime.utc(9999, 12, 31, 23, 59, 59));
    }
    return derTime(
      DateTime.fromMillisecondsSinceEpoch(
        (matterSeconds + matterEpochOffsetSeconds) * 1000,
        isUtc: true,
      ),
    );
  }

  static Uint8List _extensionDer(
    String oid,
    Uint8List value, {
    bool critical = false,
  }) => derSequence([
    derOid(oid),
    if (critical) derBoolean(true),
    derOctetString(value),
  ]);

  Uint8List _extensionToDer(TlvElement e) {
    switch (e.tag) {
      case _Ext.basicConstraints:
        final isCa = e[1]?.asBool ?? false;
        final pathLength = e[2]?.asIntOrNull;
        return _extensionDer(
          '2.5.29.19',
          derSequence([
            if (isCa) derBoolean(true),
            if (pathLength != null) derSmallInteger(pathLength),
          ]),
          critical: true,
        );
      case _Ext.keyUsage:
        final usage = e.asInt;
        final bits = Uint8List(2);
        var highest = -1;
        for (var i = 0; i < 9; i++) {
          if (usage & (1 << i) != 0) {
            bits[i ~/ 8] |= 0x80 >> (i % 8);
            highest = i;
          }
        }
        final byteCount = highest < 0 ? 0 : highest ~/ 8 + 1;
        final unused = highest < 0 ? 0 : 7 - (highest % 8);
        return _extensionDer(
          '2.5.29.15',
          derBitString(bits.sublist(0, byteCount), unusedBits: unused),
          critical: true,
        );
      case _Ext.extendedKeyUsage:
        return _extensionDer(
          '2.5.29.37',
          derSequence([
            for (final purpose in e.children)
              derOid('1.3.6.1.5.5.7.3.${purpose.asInt}'),
          ]),
          critical: true,
        );
      case _Ext.subjectKeyId:
        return _extensionDer('2.5.29.14', derOctetString(e.asBytes));
      case _Ext.authorityKeyId:
        return _extensionDer(
          '2.5.29.35',
          derSequence([der(0x80, e.asBytes)]),
        );
      default:
        throw MatterCertificateException(
          'unsupported certificate extension ${e.tag}',
        );
    }
  }

  /// 等价的 X.509 待签名部分（TBSCertificate）的 DER：签名就是对它做的。
  Uint8List tbsDer() => derSequence([
    derConstructed(DerTag.context(0), [derSmallInteger(2)]),
    der(DerTag.integer, serialNumber),
    derSequence([derOid('1.2.840.10045.4.3.2')]),
    derSequence([for (final a in issuer) a._toDer()]),
    derSequence([_timeToDer(notBefore), _timeToDer(notAfter)]),
    derSequence([for (final a in subject) a._toDer()]),
    derSequence([
      derSequence([derOid('1.2.840.10045.2.1'), derOid('1.2.840.10045.3.1.7')]),
      derBitString(publicKey),
    ]),
    derConstructed(DerTag.context(3), [
      derSequence([for (final e in extensions) _extensionToDer(e)]),
    ]),
  ]);

  /// 用签发者的私钥签名。
  void sign(BigInt issuerPrivateKey) {
    signature = P256.sign(issuerPrivateKey, tbsDer());
  }

  /// 用签发者的公钥校验签名。
  bool verifySignature(List<int> issuerPublicKey) {
    try {
      return P256.verify(issuerPublicKey, tbsDer(), signature);
    } on MatterCertificateException {
      return false;
    }
  }

  /// 在 [at] 这个时刻是否在有效期内。
  bool isValidAt(DateTime at) {
    final now = matterTimeFromDate(at);
    if (now < notBefore) return false;
    return notAfter == 0 || now <= notAfter;
  }
}

/// 公钥的密钥标识：SHA-1（RFC 5280 §4.2.1.2 的方法一）。
Uint8List keyIdentifier(Uint8List publicKey) => sha1(publicKey);

Uint8List _randomSerial() {
  final serial = randomBytes(8);
  // 保持为正数、非零的 INTEGER
  serial[0] = (serial[0] & 0x7f) | 0x01;
  return serial;
}

/// 新证书的有效期：从一年前（设备的时钟可能慢）到 [years] 年后。
(int, int) _validity(DateTime now, int years) => (
  matterTimeFromDate(now.subtract(const Duration(days: 365))),
  matterTimeFromDate(now.add(Duration(days: 365 * years))),
);

/// 自签名的根证书（RCAC）。
MatterCertificate issueRootCertificate({
  required P256KeyPair rootKey,
  required int rcacId,
  DateTime? now,
  int validYears = 20,
}) {
  final (notBefore, notAfter) = _validity(now ?? DateTime.now(), validYears);
  final keyId = keyIdentifier(rootKey.publicKey);
  final dn = [DnAttribute(DnTag.rcacId, rcacId)];
  return MatterCertificate(
    serialNumber: _randomSerial(),
    issuer: dn,
    notBefore: notBefore,
    notAfter: notAfter,
    subject: dn,
    publicKey: rootKey.publicKey,
    extensions: [
      TlvElement.struct(const [
        TlvElement.boolean(true, tag: 1),
      ], tag: _Ext.basicConstraints),
      const TlvElement.uint(
        KeyUsage.keyCertSign | KeyUsage.crlSign,
        tag: _Ext.keyUsage,
      ),
      TlvElement.bytes(keyId, tag: _Ext.subjectKeyId),
      TlvElement.bytes(keyId, tag: _Ext.authorityKeyId),
    ],
  )..sign(rootKey.privateKey);
}

/// 由根证书直接签发的节点运营证书（NOC）。[cats] 是写进主题的 CASE 认证标签（至多 3 个）。
MatterCertificate issueNodeCertificate({
  required P256KeyPair rootKey,
  required MatterCertificate root,
  required Uint8List publicKey,
  required int fabricId,
  required int nodeId,
  List<int> cats = const <int>[],
  DateTime? now,
  int validYears = 20,
}) {
  if (cats.length > 3) {
    throw const MatterCertificateException('a NOC carries at most 3 CATs');
  }
  final (notBefore, notAfter) = _validity(now ?? DateTime.now(), validYears);
  return MatterCertificate(
    serialNumber: _randomSerial(),
    issuer: root.subject,
    notBefore: notBefore,
    notAfter: notAfter,
    subject: [
      DnAttribute(DnTag.nodeId, nodeId),
      DnAttribute(DnTag.fabricId, fabricId),
      for (final cat in cats) DnAttribute(DnTag.nocCat, cat),
    ],
    publicKey: publicKey,
    extensions: [
      TlvElement.struct(const [
        TlvElement.boolean(false, tag: 1),
      ], tag: _Ext.basicConstraints),
      const TlvElement.uint(KeyUsage.digitalSignature, tag: _Ext.keyUsage),
      TlvElement.array(const [
        TlvElement.uint(2), // clientAuth
        TlvElement.uint(1), // serverAuth
      ], tag: _Ext.extendedKeyUsage),
      TlvElement.bytes(keyIdentifier(publicKey), tag: _Ext.subjectKeyId),
      TlvElement.bytes(
        root.subjectKeyId ?? keyIdentifier(root.publicKey),
        tag: _Ext.authorityKeyId,
      ),
    ],
  )..sign(rootKey.privateKey);
}

/// 校验对端的 NOC 链：`NOC ← [ICAC ←] 根`，并确认它就是我们要找的节点。
///
/// 返回 NOC（调用方随后用它的公钥校验握手签名）。
MatterCertificate verifyNodeCertificateChain({
  required Uint8List noc,
  Uint8List? icac,
  required Uint8List rootPublicKey,
  required int fabricId,
  required int nodeId,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final certificate = MatterCertificate.decodeTlv(noc);
  var issuerKey = rootPublicKey;
  if (icac != null) {
    final intermediate = MatterCertificate.decodeTlv(icac);
    if (!intermediate.isCa) {
      throw const MatterCertificateException('ICAC is not a CA certificate');
    }
    if (!intermediate.verifySignature(rootPublicKey)) {
      throw const MatterCertificateException(
        'ICAC is not signed by our root certificate',
      );
    }
    final icacFabric = intermediate.subjectFabricId;
    if (icacFabric != null && icacFabric != fabricId) {
      throw const MatterCertificateException('ICAC belongs to another fabric');
    }
    issuerKey = intermediate.publicKey;
  }
  if (!certificate.verifySignature(issuerKey)) {
    throw const MatterCertificateException(
      'NOC is not signed by our fabric\'s certificate authority',
    );
  }
  if (certificate.isCa) {
    throw const MatterCertificateException('NOC must not be a CA certificate');
  }
  if (certificate.subjectFabricId != fabricId) {
    throw const MatterCertificateException('NOC belongs to another fabric');
  }
  if (certificate.subjectNodeId != nodeId) {
    throw MatterCertificateException(
      'NOC is for node ${hex64(certificate.subjectNodeId ?? 0)}, '
      'expected ${hex64(nodeId)}',
    );
  }
  // 设备没有可靠的时钟时证书的生效时间可能在"未来"，这里只拒绝已经过期的
  if (certificate.notAfter != 0 &&
      matterTimeFromDate(at) > certificate.notAfter) {
    throw const MatterCertificateException('NOC has expired');
  }
  return certificate;
}

/// 设备的证书签名请求（PKCS#10）里我们关心的部分。
class CertificateSigningRequest {
  const CertificateSigningRequest(this.publicKey);

  /// 设备新生成的运营公钥（65 字节）。
  final Uint8List publicKey;

  /// 解析并校验自签名（证明设备持有对应的私钥）。
  static CertificateSigningRequest parse(Uint8List csr) {
    try {
      final root = DerNode.parse(csr);
      final parts = root.children;
      if (root.tag != DerTag.sequence || parts.length != 3) {
        throw const MatterCertificateException('malformed CSR');
      }
      final info = parts[0];
      final infoParts = info.children;
      if (infoParts.length < 3) {
        throw const MatterCertificateException('malformed CSR');
      }
      final spki = infoParts[2].children;
      if (spki.length != 2) {
        throw const MatterCertificateException('malformed CSR public key');
      }
      final algorithm = spki[0].children;
      if (algorithm.length != 2 ||
          algorithm[0].oid != '1.2.840.10045.2.1' ||
          algorithm[1].oid != '1.2.840.10045.3.1.7') {
        throw const MatterCertificateException(
          'CSR public key is not a P-256 key',
        );
      }
      final publicKey = Uint8List.fromList(spki[1].bitStringBytes);
      if (publicKey.length != 65) {
        throw const MatterCertificateException('bad CSR public key length');
      }
      final signature = ecdsaSignatureFromDer(parts[2].bitStringBytes);
      if (!P256.verify(publicKey, info.bytes, signature)) {
        throw const MatterCertificateException('CSR signature does not verify');
      }
      return CertificateSigningRequest(publicKey);
    } on DerException catch (e) {
      throw MatterCertificateException('malformed CSR: ${e.message}');
    }
  }
}

/// 一张普通的 X.509 证书（设备证明用的 DAC / PAI）里我们用到的部分。
class X509Certificate {
  X509Certificate._(
    this.tbs,
    this.signature,
    this.publicKey,
    this.subject,
    this.issuer,
  );

  /// 待签名部分的原始字节。
  final Uint8List tbs;

  /// 64 字节的 `r || s`。
  final Uint8List signature;
  final Uint8List publicKey;

  /// 主体与签发者的属性：OID → 文本。
  final Map<String, String> subject;
  final Map<String, String> issuer;

  /// 设备证明证书里的厂商 id / 产品 id 属性。
  static const String vendorIdOid = '1.3.6.1.4.1.37244.2.1';
  static const String productIdOid = '1.3.6.1.4.1.37244.2.2';

  int? get vendorId => int.tryParse(subject[vendorIdOid] ?? '', radix: 16);
  int? get productId => int.tryParse(subject[productIdOid] ?? '', radix: 16);

  /// 主体的通用名（CN）。
  String get commonName => subject['2.5.4.3'] ?? '';

  static Map<String, String> _name(DerNode name) {
    final out = <String, String>{};
    for (final rdn in name.children) {
      for (final attribute in rdn.children) {
        final pair = attribute.children;
        if (pair.length == 2 && pair[0].tag == DerTag.oid) {
          out.putIfAbsent(pair[0].oid, () => pair[1].text);
        }
      }
    }
    return out;
  }

  static X509Certificate parse(Uint8List der) {
    try {
      final root = DerNode.parse(der);
      final parts = root.children;
      if (root.tag != DerTag.sequence || parts.length != 3) {
        throw const MatterCertificateException('malformed X.509 certificate');
      }
      final tbs = parts[0];
      var fields = tbs.children;
      // 版本号 [0] 是可选的
      if (fields.isNotEmpty && fields[0].tag == DerTag.context(0)) {
        fields = fields.sublist(1);
      }
      if (fields.length < 6) {
        throw const MatterCertificateException('malformed X.509 certificate');
      }
      final spki = fields[5].children;
      if (spki.length != 2) {
        throw const MatterCertificateException('malformed X.509 public key');
      }
      return X509Certificate._(
        tbs.bytes,
        ecdsaSignatureFromDer(parts[2].bitStringBytes),
        Uint8List.fromList(spki[1].bitStringBytes),
        _name(fields[4]),
        _name(fields[2]),
      );
    } on DerException catch (e) {
      throw MatterCertificateException(
        'malformed X.509 certificate: ${e.message}',
      );
    }
  }

  /// 这张证书是否由 [issuer] 签发（只校验签名）。
  bool isSignedBy(X509Certificate issuer) =>
      P256.verify(issuer.publicKey, tbs, signature);
}
