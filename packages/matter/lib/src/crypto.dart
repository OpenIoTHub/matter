/// Matter 用到的密码学原语（Matter Core Specification 第 3 章）：
/// SHA-256、HMAC、HKDF、PBKDF2、AES-128-CCM、P-256（ECDH / ECDSA / 点运算）。
///
/// 散列用 `package:crypto`，椭圆曲线与 AES-CCM 用纯 Dart 的 pointycastle——没有 FFI，
/// 应用的所有平台都能用。
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:pointycastle/api.dart'
    show
        AEADParameters,
        InvalidCipherTextException,
        KeyParameter,
        PrivateKeyParameter,
        PublicKeyParameter;
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/block/modes/ccm.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/ecc/api.dart';
import 'package:pointycastle/ecc/curves/prime256v1.dart';
import 'package:pointycastle/key_derivators/api.dart' show Pbkdf2Parameters;
import 'package:pointycastle/key_derivators/pbkdf2.dart';
import 'package:pointycastle/macs/hmac.dart';
import 'package:pointycastle/signers/ecdsa_signer.dart';

export 'package:pointycastle/ecc/api.dart' show ECPoint;

/// 密码学校验失败（MAC 不对、点不在曲线上、签名格式不对……）。
class MatterCryptoException implements Exception {
  const MatterCryptoException(this.message);

  final String message;

  @override
  String toString() => 'MatterCryptoException: $message';
}

final Random _secure = Random.secure();

/// [length] 个密码学安全的随机字节。
Uint8List randomBytes(int length) {
  final out = Uint8List(length);
  for (var i = 0; i < length; i++) {
    out[i] = _secure.nextInt(256);
  }
  return out;
}

/// 一个密码学安全的随机 32 位无符号数。
int randomUint32() => _secure.nextInt(0x100000000);

Uint8List sha256(List<int> data) =>
    Uint8List.fromList(hash.sha256.convert(data).bytes);

Uint8List sha1(List<int> data) =>
    Uint8List.fromList(hash.sha1.convert(data).bytes);

Uint8List hmacSha256(List<int> key, List<int> data) =>
    Uint8List.fromList(hash.Hmac(hash.sha256, key).convert(data).bytes);

/// HKDF-SHA256（RFC 5869）。
Uint8List hkdfSha256({
  required List<int> ikm,
  List<int> salt = const <int>[],
  List<int> info = const <int>[],
  required int length,
}) {
  final prk = hmacSha256(salt.isEmpty ? Uint8List(32) : salt, ikm);
  final out = BytesBuilder(copy: false);
  var block = Uint8List(0);
  for (var i = 1; out.length < length; i++) {
    block = hmacSha256(prk, [...block, ...info, i]);
    out.add(block);
  }
  return Uint8List.sublistView(out.takeBytes(), 0, length);
}

/// PBKDF2-HMAC-SHA256。迭代次数由设备决定（1000–100000），大的时候要算上百毫秒，
/// 调用方应放到别的 isolate 里。
Uint8List pbkdf2Sha256(
  Uint8List password,
  Uint8List salt,
  int iterations,
  int length,
) {
  final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(salt, iterations, length));
  return derivator.process(password);
}

/// AES-128-CCM 的 MAC 长度（字节）。
const int aesCcmTagLength = 16;

/// AES-128-CCM 加密：返回 `密文 || 16 字节 MAC`。[nonce] 为 13 字节。
Uint8List aesCcmEncrypt(
  Uint8List key,
  Uint8List nonce,
  Uint8List plaintext, {
  Uint8List? aad,
}) {
  final cipher = CCMBlockCipher(AESEngine())
    ..init(
      true,
      AEADParameters(
        KeyParameter(key),
        aesCcmTagLength * 8,
        nonce,
        aad ?? Uint8List(0),
      ),
    );
  return cipher.process(plaintext);
}

/// AES-128-CCM 解密并校验 MAC；[ciphertext] 是 `密文 || 16 字节 MAC`。
Uint8List aesCcmDecrypt(
  Uint8List key,
  Uint8List nonce,
  Uint8List ciphertext, {
  Uint8List? aad,
}) {
  if (ciphertext.length < aesCcmTagLength) {
    throw const MatterCryptoException('ciphertext shorter than the MAC');
  }
  final cipher = CCMBlockCipher(AESEngine())
    ..init(
      false,
      AEADParameters(
        KeyParameter(key),
        aesCcmTagLength * 8,
        nonce,
        aad ?? Uint8List(0),
      ),
    );
  try {
    return cipher.process(ciphertext);
  } on InvalidCipherTextException {
    throw const MatterCryptoException('message authentication failed');
  } on StateError {
    // pointycastle 的 CCM 在 MAC 对不上时抛的是 StateError
    throw const MatterCryptoException('message authentication failed');
  } on ArgumentError {
    throw const MatterCryptoException('message authentication failed');
  }
}

/// 大端字节 → 非负大整数。
BigInt bytesToBigInt(List<int> bytes) {
  var v = BigInt.zero;
  for (final b in bytes) {
    v = (v << 8) | BigInt.from(b);
  }
  return v;
}

/// 非负大整数 → 定长大端字节。
Uint8List bigIntToBytes(BigInt value, int length) {
  final out = Uint8List(length);
  var v = value;
  final mask = BigInt.from(0xff);
  for (var i = length - 1; i >= 0; i--) {
    out[i] = (v & mask).toInt();
    v >>= 8;
  }
  if (v != BigInt.zero) {
    throw const MatterCryptoException('integer does not fit');
  }
  return out;
}

/// P-256 密钥对。公钥是 65 字节的未压缩点（`04 || X || Y`）。
class P256KeyPair {
  P256KeyPair(this.privateKey, this.publicKey);

  /// 由 32 字节私钥恢复。
  factory P256KeyPair.fromPrivateKeyBytes(Uint8List bytes) {
    final d = bytesToBigInt(bytes);
    if (d <= BigInt.zero || d >= P256.n) {
      throw const MatterCryptoException('private key out of range');
    }
    return P256KeyPair(d, P256.encodePoint((P256.g * d)!));
  }

  final BigInt privateKey;
  final Uint8List publicKey;

  Uint8List get privateKeyBytes => bigIntToBytes(privateKey, 32);
}

/// P-256（secp256r1 / prime256v1）上的运算。
abstract final class P256 {
  static final ECDomainParameters domain = ECCurve_prime256v1();

  /// 群的阶。
  static BigInt get n => domain.n;

  /// 基点。
  static ECPoint get g => domain.G;

  /// 解码一个点（压缩或未压缩）并确认它在曲线上、不是无穷远点。
  static ECPoint decodePoint(List<int> encoded) {
    final ECPoint? point;
    try {
      point = domain.curve.decodePoint(encoded);
    } catch (_) {
      throw const MatterCryptoException('malformed curve point');
    }
    if (point == null || point.isInfinity || !_onCurve(point)) {
      throw const MatterCryptoException('point is not on the curve');
    }
    return point;
  }

  static bool _onCurve(ECPoint point) {
    final x = point.x?.toBigInteger();
    final y = point.y?.toBigInteger();
    final a = domain.curve.a?.toBigInteger();
    final b = domain.curve.b?.toBigInteger();
    if (x == null || y == null || a == null || b == null) return false;
    final p = _fieldPrime;
    final lhs = (y * y) % p;
    final rhs = (((x * x + a) % p) * x + b) % p;
    return lhs == rhs;
  }

  static final BigInt _fieldPrime = BigInt.parse(
    'ffffffff00000001000000000000000000000000ffffffffffffffffffffffff',
    radix: 16,
  );

  /// 65 字节的未压缩编码。
  static Uint8List encodePoint(ECPoint point) => point.getEncoded(false);

  /// `[1, n-1]` 里的随机标量。
  static BigInt randomScalar() {
    while (true) {
      final k = bytesToBigInt(randomBytes(32));
      if (k > BigInt.zero && k < n) return k;
    }
  }

  static P256KeyPair generateKeyPair() {
    final d = randomScalar();
    return P256KeyPair(d, encodePoint((g * d)!));
  }

  /// ECDH：返回共享点的 X 坐标（32 字节）。
  static Uint8List ecdh(BigInt privateKey, List<int> peerPublicKey) {
    final shared = decodePoint(peerPublicKey) * privateKey;
    if (shared == null || shared.isInfinity) {
      throw const MatterCryptoException('ECDH produced the point at infinity');
    }
    return bigIntToBytes(shared.x!.toBigInteger()!, 32);
  }

  /// ECDSA-SHA256 签名（RFC 6979 确定性 k），返回 64 字节的 `r || s`。
  static Uint8List sign(BigInt privateKey, Uint8List message) {
    final signer = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))
      ..init(true, PrivateKeyParameter<ECPrivateKey>(ECPrivateKey(privateKey, domain)));
    final signature = signer.generateSignature(message) as ECSignature;
    return Uint8List.fromList([
      ...bigIntToBytes(signature.r, 32),
      ...bigIntToBytes(signature.s, 32),
    ]);
  }

  /// 校验 ECDSA-SHA256 签名（64 字节的 `r || s`）。
  static bool verify(
    List<int> publicKey,
    Uint8List message,
    List<int> signature,
  ) {
    if (signature.length != 64) return false;
    final ECPoint point;
    try {
      point = decodePoint(publicKey);
    } on MatterCryptoException {
      return false;
    }
    final verifier = ECDSASigner(SHA256Digest())
      ..init(false, PublicKeyParameter<ECPublicKey>(ECPublicKey(point, domain)));
    try {
      return verifier.verifySignature(
        message,
        ECSignature(
          bytesToBigInt(signature.sublist(0, 32)),
          bytesToBigInt(signature.sublist(32)),
        ),
      );
    } catch (_) {
      return false;
    }
  }
}

/// 常数时间比较。
bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

/// 字节 → 小写十六进制。
String hexEncode(List<int> bytes) {
  final sb = StringBuffer();
  for (final b in bytes) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

/// 十六进制 → 字节。
Uint8List hexDecode(String text) {
  if (text.length.isOdd) throw const FormatException('odd-length hex string');
  final out = Uint8List(text.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(text.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}
