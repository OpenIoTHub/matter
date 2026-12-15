/// PASE：用配对码建立安全会话（Matter Core Specification §3.10 SPAKE2+、§4.14.1）。
///
/// 只在配网时用一次：控制器（发起方）与设备各自从配对码推出同一个秘密，
/// 之后在这个会话里完成配网的各个步骤。
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'transport/datagram.dart';
import 'crypto.dart';
import 'exchange.dart';
import 'message.dart';
import 'session.dart';
import 'tlv.dart';

/// 配对码不对（设备算出的确认值和我们的不一致）。
class MatterPairingCodeException implements Exception {
  const MatterPairingCodeException();

  @override
  String toString() =>
      'MatterPairingCodeException: the pairing code was not accepted';
}

/// SPAKE2+ 在 P-256 上的两个固定点（RFC 9383）。
final ECPoint _pointM = P256.decodePoint(
  hexDecode(
    '02886e2f97ace46e55ba9dd7242579f2993b64e16ef3dcab95afd497333d8fa12f',
  ),
);
final ECPoint _pointN = P256.decodePoint(
  hexDecode(
    '03d8bbd6c639c62937b04d997f38c3770719c629d7014d49a24b4f98baa1292b49',
  ),
);

/// 迭代次数达到这个数时把 PBKDF2 放到别的 isolate 里算，不卡住界面。
const int _pbkdfIsolateThreshold = 4000;

/// 由配对码推出 `w0`、`w1`（§3.10.1）。
Future<(BigInt, BigInt)> computeSpakeSecrets(
  int passcode,
  Uint8List salt,
  int iterations,
) async {
  final pin = ByteData(4)..setUint32(0, passcode, Endian.little);
  final pinBytes = pin.buffer.asUint8List();
  final Uint8List ws = iterations >= _pbkdfIsolateThreshold
      ? await Isolate.run(() => pbkdf2Sha256(pinBytes, salt, iterations, 80))
      : pbkdf2Sha256(pinBytes, salt, iterations, 80);
  final w0 = bytesToBigInt(Uint8List.sublistView(ws, 0, 40)) % P256.n;
  final w1 = bytesToBigInt(Uint8List.sublistView(ws, 40, 80)) % P256.n;
  return (w0, w1);
}

void _appendTranscript(BytesBuilder out, List<int> element) {
  final length = ByteData(8)..setUint64(0, element.length, Endian.little);
  out
    ..add(length.buffer.asUint8List())
    ..add(element);
}

/// SPAKE2+ 发起方一侧的计算结果。
class SpakeProverResult {
  SpakeProverResult(this.confirmation, this.expectedPeerConfirmation, this.ke);

  /// 发给设备的确认值 cA。
  final Uint8List confirmation;

  /// 设备应当发来的确认值 cB。
  final Uint8List expectedPeerConfirmation;

  /// 用来派生会话密钥的 Ke。
  final Uint8List ke;
}

/// 发起方：已知 `w0`、`w1`、自己的随机数 [x]（对应的 X 已经发给设备）和设备发来的 Y。
SpakeProverResult spakeProverFinish({
  required Uint8List context,
  required BigInt w0,
  required BigInt w1,
  required BigInt x,
  required Uint8List shareX,
  required Uint8List shareY,
}) {
  final pointY = P256.decodePoint(shareY);
  final ECPoint? base = pointY + (-(_pointN * w0)!);
  if (base == null || base.isInfinity) {
    throw const MatterCryptoException('invalid SPAKE2+ share');
  }
  final z = base * x;
  final v = base * w1;
  if (z == null || v == null || z.isInfinity || v.isInfinity) {
    throw const MatterCryptoException('invalid SPAKE2+ share');
  }
  final transcript = BytesBuilder(copy: false);
  _appendTranscript(transcript, context);
  _appendTranscript(transcript, const <int>[]);
  _appendTranscript(transcript, const <int>[]);
  _appendTranscript(transcript, P256.encodePoint(_pointM));
  _appendTranscript(transcript, P256.encodePoint(_pointN));
  _appendTranscript(transcript, shareX);
  _appendTranscript(transcript, shareY);
  _appendTranscript(transcript, P256.encodePoint(z));
  _appendTranscript(transcript, P256.encodePoint(v));
  _appendTranscript(transcript, bigIntToBytes(w0, 32));
  final digest = sha256(transcript.takeBytes());
  final ka = Uint8List.sublistView(digest, 0, 16);
  final ke = Uint8List.sublistView(digest, 16, 32);
  final kc = hkdfSha256(
    ikm: ka,
    info: utf8.encode('ConfirmationKeys'),
    length: 32,
  );
  return SpakeProverResult(
    hmacSha256(Uint8List.sublistView(kc, 0, 16), shareY),
    hmacSha256(Uint8List.sublistView(kc, 16, 32), shareX),
    Uint8List.fromList(ke),
  );
}

/// 发起方的公开值 `X = x·G + w0·M`。
Uint8List spakeProverShare(BigInt w0, BigInt x) =>
    P256.encodePoint(((P256.g * x)! + (_pointM * w0))!);

/// 会话密钥：`I2R || R2I || AttestationChallenge`（各 16 字节）。
Uint8List deriveSessionKeys(Uint8List secret, {List<int> salt = const []}) =>
    hkdfSha256(
      ikm: secret,
      salt: salt,
      info: utf8.encode('SessionKeys'),
      length: 48,
    );

/// 用配对码 [passcode] 与 [addresses] 上的设备建立 PASE 会话。
///
/// 配对码不对时抛 [MatterPairingCodeException]；设备没有应答抛 [MatterTimeoutException]；
/// 设备拒绝（例如配网窗口已关闭、正忙）抛 [MatterStatusException]。
Future<SecureSession> establishPase(
  MatterExchangeManager manager,
  List<DatagramAddress> addresses,
  int passcode, {
  SessionParameters peerParameters = const SessionParameters(),
}) async {
  final unsecured = manager.newUnsecuredSession(
    addresses,
    peerParameters: peerParameters,
  );
  final exchange = manager.newExchange(unsecured, MatterProtocol.secureChannel);
  try {
    final localSessionId = manager.allocateSessionId();
    final request = TlvElement.struct([
      TlvElement.bytes(randomBytes(32), tag: 1),
      TlvElement.uint(localSessionId, tag: 2),
      const TlvElement.uint(0, tag: 3), // passcode id
      const TlvElement.boolean(false, tag: 4), // 我们没有 PBKDF 参数
      manager.profile.localParameters.toTlv(tag: 5),
    ]).encode();
    await exchange.send(SecureChannelOpcode.pbkdfParamRequest, request);
    final responseMessage = await exchange.expect(
      SecureChannelOpcode.pbkdfParamResponse,
    );
    final response = TlvElement.decode(responseMessage.payload);
    final peerSessionId = response.field(3).asInt;
    final pbkdf = response.field(4);
    final iterations = pbkdf.field(1).asInt;
    final salt = pbkdf.field(2).asBytes;
    if (iterations < 1000 ||
        iterations > 100000 ||
        salt.length < 16 ||
        salt.length > 32) {
      throw const MatterMessageException('PBKDF parameters out of range');
    }
    final parameters = SessionParameters.fromTlv(
      response[5],
      fallback: peerParameters,
    );
    unsecured.peerParameters = parameters;

    final (w0, w1) = await computeSpakeSecrets(passcode, salt, iterations);
    final context = sha256([
      ...utf8.encode('CHIP PAKE V1 Commissioning'),
      ...request,
      ...responseMessage.payload,
    ]);
    final x = P256.randomScalar();
    final shareX = spakeProverShare(w0, x);
    await exchange.send(
      SecureChannelOpcode.pake1,
      TlvElement.struct([TlvElement.bytes(shareX, tag: 1)]).encode(),
    );
    final pake2 = TlvElement.decode(
      (await exchange.expect(SecureChannelOpcode.pake2)).payload,
    );
    final result = spakeProverFinish(
      context: context,
      w0: w0,
      w1: w1,
      x: x,
      shareX: shareX,
      shareY: pake2.field(1).asBytes,
    );
    if (!constantTimeEquals(
      pake2.field(2).asBytes,
      result.expectedPeerConfirmation,
    )) {
      // 规范要求告诉设备这次配对作废（Core §4.14.1.2）：否则它会一直等 Pake3，
      // 在它自己的时限到之前不接受新的配对
      await exchange.send(
        SecureChannelOpcode.statusReport,
        const StatusReport(
          StatusReport.generalFailure,
          MatterProtocol.secureChannel,
          StatusReport.invalidParameter,
        ).encode(),
      );
      throw const MatterPairingCodeException();
    }
    await exchange.send(
      SecureChannelOpcode.pake3,
      TlvElement.struct([
        TlvElement.bytes(result.confirmation, tag: 1),
      ]).encode(),
    );
    final statusMessage = await exchange.receive();
    if (statusMessage.opcode != SecureChannelOpcode.statusReport) {
      throw MatterMessageException('expected a status report: $statusMessage');
    }
    final status = StatusReport.decode(statusMessage.payload);
    if (!status.isSuccess) {
      // 设备算出的确认值不一致时回的是 INVALID_PARAMETER
      if (status.protocolCode == StatusReport.invalidParameter) {
        throw const MatterPairingCodeException();
      }
      throw MatterStatusException(status);
    }

    final keys = deriveSessionKeys(result.ke);
    final session = SecureSession(
      addresses: unsecured.destinations,
      localSessionId: localSessionId,
      peerSessionId: peerSessionId,
      encryptKey: Uint8List.sublistView(keys, 0, 16),
      decryptKey: Uint8List.sublistView(keys, 16, 32),
      attestationChallenge: Uint8List.sublistView(keys, 32, 48),
      isPase: true,
      peerParameters: parameters,
    )..lastReceived = unsecured.lastReceived;
    manager.addSession(session);
    return session;
  } on TlvException catch (e) {
    throw MatterMessageException('malformed PASE message: ${e.message}');
  } finally {
    await exchange.close();
    manager.removeSession(unsecured);
  }
}
