/// CASE：用节点证书建立安全会话（Matter Core Specification §4.14.2，Sigma 握手）。
///
/// 设备配好网之后每次连接都走这里：双方出示由同一个 Fabric 根证书签发的节点证书，
/// 并用临时密钥协商会话密钥。本实现只做发起方，不做会话恢复。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'transport/datagram.dart';
import 'certificates.dart';
import 'crypto.dart';
import 'exchange.dart';
import 'fabric.dart';
import 'message.dart';
import 'pase.dart' show deriveSessionKeys;
import 'session.dart';
import 'tlv.dart';

final Uint8List _sigma2Nonce = Uint8List.fromList(ascii.encode('NCASE_Sigma2N'));
final Uint8List _sigma3Nonce = Uint8List.fromList(ascii.encode('NCASE_Sigma3N'));

/// CASE 握手里的"目的地标识"：让设备知道我们要找的是它在哪个 Fabric 里的身份（§4.14.2.4.1）。
Uint8List caseDestinationId(
  MatterFabric fabric,
  Uint8List initiatorRandom,
  int nodeId,
) {
  final ids = ByteData(16)
    ..setUint64(0, fabric.fabricId, Endian.little)
    ..setUint64(8, nodeId, Endian.little);
  return hmacSha256(fabric.operationalIpk, [
    ...initiatorRandom,
    ...fabric.rootPublicKey,
    ...ids.buffer.asUint8List(),
  ]);
}

/// 与 [fabric] 里节点 id 为 [nodeId] 的设备建立 CASE 会话。
///
/// 设备不认识这个 Fabric（被移除、恢复出厂）时抛 [MatterStatusException]
/// （`no shared trust roots`）；设备出示的证书不对抛 [MatterCertificateException]。
Future<SecureSession> establishCase(
  MatterExchangeManager manager,
  List<DatagramAddress> addresses,
  MatterFabric fabric,
  int nodeId, {
  SessionParameters peerParameters = const SessionParameters(),
}) async {
  final unsecured = manager.newUnsecuredSession(
    addresses,
    peerParameters: peerParameters,
  );
  final exchange = manager.newExchange(unsecured, MatterProtocol.secureChannel);
  try {
    final localSessionId = manager.allocateSessionId();
    final ephemeral = P256.generateKeyPair();
    final initiatorRandom = randomBytes(32);
    final sigma1 = TlvElement.struct([
      TlvElement.bytes(initiatorRandom, tag: 1),
      TlvElement.uint(localSessionId, tag: 2),
      TlvElement.bytes(
        caseDestinationId(fabric, initiatorRandom, nodeId),
        tag: 3,
      ),
      TlvElement.bytes(ephemeral.publicKey, tag: 4),
      manager.profile.localParameters.toTlv(tag: 5),
    ]).encode();
    await exchange.send(SecureChannelOpcode.sigma1, sigma1);

    final sigma2Message = await exchange.expect(SecureChannelOpcode.sigma2);
    final sigma2 = TlvElement.decode(sigma2Message.payload);
    final responderRandom = sigma2.field(1).asBytes;
    final peerSessionId = sigma2.field(2).asInt;
    final responderPublicKey = sigma2.field(3).asBytes;
    final parameters = SessionParameters.fromTlv(
      sigma2[5],
      fallback: peerParameters,
    );
    unsecured.peerParameters = parameters;

    final shared = P256.ecdh(ephemeral.privateKey, responderPublicKey);
    final ipk = fabric.operationalIpk;
    final s2k = hkdfSha256(
      ikm: shared,
      salt: [
        ...ipk,
        ...responderRandom,
        ...responderPublicKey,
        ...sha256(sigma1),
      ],
      info: ascii.encode('Sigma2'),
      length: 16,
    );
    final tbe2 = TlvElement.decode(
      aesCcmDecrypt(s2k, _sigma2Nonce, sigma2.field(4).asBytes),
    );
    final responderNoc = tbe2.field(1).asBytes;
    final responderIcac = tbe2[2]?.asBytes;
    final certificate = verifyNodeCertificateChain(
      noc: responderNoc,
      icac: responderIcac,
      rootPublicKey: fabric.rootPublicKey,
      fabricId: fabric.fabricId,
      nodeId: nodeId,
    );
    final tbs2 = TlvElement.struct([
      TlvElement.bytes(responderNoc, tag: 1),
      if (responderIcac != null) TlvElement.bytes(responderIcac, tag: 2),
      TlvElement.bytes(responderPublicKey, tag: 3),
      TlvElement.bytes(ephemeral.publicKey, tag: 4),
    ]).encode();
    if (!P256.verify(certificate.publicKey, tbs2, tbe2.field(3).asBytes)) {
      throw const MatterCertificateException(
        'the device could not prove it owns its operational certificate',
      );
    }

    final tbs3 = TlvElement.struct([
      TlvElement.bytes(fabric.controllerCertificateBytes, tag: 1),
      TlvElement.bytes(ephemeral.publicKey, tag: 3),
      TlvElement.bytes(responderPublicKey, tag: 4),
    ]).encode();
    final tbe3 = TlvElement.struct([
      TlvElement.bytes(fabric.controllerCertificateBytes, tag: 1),
      TlvElement.bytes(
        P256.sign(fabric.controllerKey.privateKey, tbs3),
        tag: 3,
      ),
    ]).encode();
    final s3k = hkdfSha256(
      ikm: shared,
      salt: [
        ...ipk,
        ...sha256([...sigma1, ...sigma2Message.payload]),
      ],
      info: ascii.encode('Sigma3'),
      length: 16,
    );
    final sigma3 = TlvElement.struct([
      TlvElement.bytes(aesCcmEncrypt(s3k, _sigma3Nonce, tbe3), tag: 1),
    ]).encode();
    await exchange.send(SecureChannelOpcode.sigma3, sigma3);

    final statusMessage = await exchange.receive();
    if (statusMessage.opcode != SecureChannelOpcode.statusReport) {
      throw MatterMessageException('expected a status report: $statusMessage');
    }
    final status = StatusReport.decode(statusMessage.payload);
    if (!status.isSuccess) throw MatterStatusException(status);

    final keys = deriveSessionKeys(
      shared,
      salt: [
        ...ipk,
        ...sha256([...sigma1, ...sigma2Message.payload, ...sigma3]),
      ],
    );
    final session = SecureSession(
      addresses: unsecured.destinations,
      localSessionId: localSessionId,
      peerSessionId: peerSessionId,
      encryptKey: Uint8List.sublistView(keys, 0, 16),
      decryptKey: Uint8List.sublistView(keys, 16, 32),
      attestationChallenge: Uint8List.sublistView(keys, 32, 48),
      localNodeId: fabric.controllerNodeId,
      peerNodeId: nodeId,
      peerParameters: parameters,
    )..lastReceived = unsecured.lastReceived;
    manager.addSession(session);
    return session;
  } on TlvException catch (e) {
    throw MatterMessageException('malformed CASE message: ${e.message}');
  } on MatterCryptoException catch (e) {
    throw MatterCertificateException(
      'CASE handshake failed: ${e.message} (wrong fabric credentials?)',
    );
  } finally {
    await exchange.close();
    manager.removeSession(unsecured);
  }
}
