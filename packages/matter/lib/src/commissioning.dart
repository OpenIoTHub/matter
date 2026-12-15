/// 配网（Matter Core Specification §5.5）：把一台处于配网模式的设备加入我们的 Fabric。
///
/// 只做经 IP 网络的配网（设备已经在局域网里：有线设备、已经被别的生态配好网后
/// "共享"出来的设备、带 SoftAP / 已联网的设备）。流程：
/// PASE → 读设备信息 → 上锁（ArmFailSafe）→ 设备证明 → CSR → 装根证书与节点证书 →
/// 运营发现 → CASE → CommissioningComplete。
library;

import 'dart:typed_data';

import 'case.dart';
import 'certificates.dart';
import 'clusters.dart';
import 'crypto.dart';
import 'exchange.dart';
import 'fabric.dart';
import 'interaction.dart';
import 'link.dart';
import 'pase.dart';
import 'session.dart';
import 'tlv.dart';

/// 配网进行到哪一步（给界面显示进度）。
enum CommissioningStage {
  /// 用配对码建立安全通道。
  pairing,

  /// 读设备的基本信息。
  readingInfo,

  /// 核对设备证明。
  attestation,

  /// 签发并安装凭据。
  credentials,

  /// 在局域网里找刚加入的设备。
  locating,

  /// 用新凭据连接并确认。
  finishing,
}

/// 配网在某一步失败。
class MatterCommissioningException implements Exception {
  const MatterCommissioningException(this.stage, this.message, {this.cause});

  final CommissioningStage stage;
  final String message;
  final Object? cause;

  @override
  String toString() =>
      'MatterCommissioningException(${stage.name}): $message'
      '${cause == null ? '' : ' ($cause)'}';
}

/// 设备证明（attestation）核对的结果。
class AttestationInfo {
  const AttestationInfo({
    this.vendorId,
    this.productId,
    this.deviceCertificateSubject = '',
    this.intermediateSubject = '',
  });

  /// 设备证明证书（DAC）里写的厂商 id 与产品 id。
  final int? vendorId;
  final int? productId;
  final String deviceCertificateSubject;
  final String intermediateSubject;

  /// 证书链的根（PAA）是否对照可信根库核对过。本实现没有内置 CSA 的根库，
  /// 所以只确认"设备持有它出示的证书的私钥、证书由它出示的中间证书签发"，恒为 false。
  bool get trustAnchorVerified => false;
}

/// 配好网的设备。
class CommissionedDevice {
  const CommissionedDevice({
    required this.nodeId,
    required this.addresses,
    required this.session,
    required this.attestation,
    this.vendorId,
    this.productId,
    this.vendorName = '',
    this.productName = '',
    this.nodeLabel = '',
    this.serialNumber = '',
  });

  /// 我们给它分配的节点 id。
  final int nodeId;

  /// 它的运营地址。
  final List<DatagramAddress> addresses;

  /// 已经建立好的 CASE 会话。
  final SecureSession session;

  final AttestationInfo attestation;
  final int? vendorId;
  final int? productId;
  final String vendorName;
  final String productName;
  final String nodeLabel;
  final String serialNumber;
}

const int _endpointRoot = 0;

/// General Commissioning 的命令。
const int _cmdArmFailSafe = 0x00;
const int _cmdSetRegulatoryConfig = 0x02;
const int _cmdCommissioningComplete = 0x04;

/// Operational Credentials 的命令。
const int _cmdAttestationRequest = 0x00;
const int _cmdCertificateChainRequest = 0x02;
const int _cmdCsrRequest = 0x04;
const int _cmdAddNoc = 0x06;
const int _cmdAddTrustedRootCertificate = 0x0b;

String _commissioningError(int code) => switch (code) {
  1 => 'value outside range',
  2 => 'invalid authentication',
  3 => 'the fail-safe is not armed',
  4 => 'the device is being set up by another controller',
  5 => 'terms and conditions have not been accepted',
  6 => 'terms and conditions are not acknowledged',
  7 => 'the terms and conditions version is not accepted',
  _ => 'error $code',
};

String _nocError(int code) => switch (code) {
  1 => 'invalid public key',
  2 => 'invalid node id',
  3 => 'invalid operational certificate',
  4 => 'missing CSR',
  5 => 'the device cannot join any more fabrics',
  6 => 'invalid administrator subject',
  9 => 'the device is already in this fabric',
  10 => 'fabric label conflict',
  11 => 'invalid fabric index',
  _ => 'error $code',
};

/// 执行一次配网。
class MatterCommissioner {
  MatterCommissioner({
    required this.manager,
    required this.fabric,
    required this.link,
    this.onProgress,
    MatterLogger? log,
  }) : _log = log ?? ((_) {});

  final MatterExchangeManager manager;
  final MatterFabric fabric;
  final MatterLink link;

  /// 每进入一步调用一次。
  final void Function(CommissioningStage stage)? onProgress;
  final MatterLogger _log;

  CommissioningStage _stage = CommissioningStage.pairing;

  void _enter(CommissioningStage stage) {
    _stage = stage;
    _log('matter: commissioning: ${stage.name}');
    onProgress?.call(stage);
  }

  Never _fail(String message, [Object? cause]) =>
      throw MatterCommissioningException(_stage, message, cause: cause);

  /// 把 [addresses] 上、配对口令为 [passcode] 的设备加入 Fabric。
  ///
  /// [nodeId] 不给时自动分配。[adminSubject] 是登记为设备管理员的主题，默认是 Fabric 的
  /// 管理员 CAT（[MatterFabric.adminSubject]），同一个 Fabric 的每个控制器都有管理权限。
  /// 失败时抛 [MatterCommissioningException]（配对码不对是 [MatterPairingCodeException]），
  /// 设备会在它的保护期到了之后自行回到配网之前的状态。
  Future<CommissionedDevice> commission({
    required List<DatagramAddress> addresses,
    required int passcode,
    SessionParameters peerParameters = const SessionParameters(),
    int? nodeId,
    int? adminSubject,
  }) async {
    final id = nodeId ?? fabric.allocateNodeId();
    _enter(CommissioningStage.pairing);
    final SecureSession pase;
    try {
      pase = await establishPase(
        manager,
        addresses,
        passcode,
        peerParameters: peerParameters,
      );
    } on MatterPairingCodeException {
      rethrow;
    } catch (e) {
      _fail('could not open a secure channel with the pairing code', e);
    }
    final client = InteractionClient(manager, pase);
    var armed = false;
    try {
      // ---------------------------------------------------------------- 信息
      _enter(CommissioningStage.readingInfo);
      final info = await client.read([
        const AttributePath(
          endpoint: _endpointRoot,
          cluster: ClusterId.basicInformation,
        ),
        const AttributePath(
          endpoint: _endpointRoot,
          cluster: ClusterId.generalCommissioning,
        ),
      ]);
      TlvElement? attribute(int cluster, int attribute) {
        for (final report in info.attributes) {
          if (report.cluster == cluster &&
              report.attribute == attribute &&
              report.isSuccess) {
            return report.value;
          }
        }
        return null;
      }

      String text(int id) {
        final v = attribute(ClusterId.basicInformation, id);
        return v != null && v.type == TlvType.string ? v.asString : '';
      }

      final commissioningInfo = attribute(ClusterId.generalCommissioning, 1);
      final failSafeSeconds = _failSafeSeconds(commissioningInfo);

      await _generalCommissioning(
        client,
        _cmdArmFailSafe,
        TlvElement.struct([
          TlvElement.uint(failSafeSeconds, tag: 0),
          const TlvElement.uint(1, tag: 1),
        ]),
        'arm the fail-safe',
      );
      armed = true;

      // 设备支持室内外都可以时告诉它"室内"；只支持一种时保持它自己的设置
      final capability =
          attribute(ClusterId.generalCommissioning, 3)?.asIntOrNull ?? 2;
      try {
        await _generalCommissioning(
          client,
          _cmdSetRegulatoryConfig,
          TlvElement.struct([
            TlvElement.uint(capability == 2 ? 0 : capability, tag: 0),
            const TlvElement.string('XX', tag: 1),
            const TlvElement.uint(2, tag: 2),
          ]),
          'set the regulatory configuration',
        );
      } on MatterCommissioningException catch (e) {
        // 已经在别的 Fabric 里的设备可能不让改，这不妨碍加入我们的 Fabric
        _log('matter: commissioning: regulatory config not applied: $e');
      }

      // ---------------------------------------------------------------- 证明
      _enter(CommissioningStage.attestation);
      final dac = await _certificate(client, 1);
      final pai = await _certificate(client, 2);
      final attestation = await _attest(client, pase, dac, pai);

      // ---------------------------------------------------------------- 凭据
      _enter(CommissioningStage.credentials);
      final csrNonce = randomBytes(32);
      final csrResponse = await _operationalCredentials(
        client,
        _cmdCsrRequest,
        TlvElement.struct([TlvElement.bytes(csrNonce, tag: 0)]),
        'request a certificate signing request',
      );
      final csrElements = csrResponse.field(0).asBytes;
      if (!P256.verify(dac.publicKey, Uint8List.fromList([
        ...csrElements,
        ...pase.attestationChallenge,
      ]), csrResponse.field(1).asBytes)) {
        _fail('the certificate signing request is not signed by the device');
      }
      final csrFields = TlvElement.decode(csrElements);
      if (!constantTimeEquals(csrFields.field(2).asBytes, csrNonce)) {
        _fail('the certificate signing request does not match our request');
      }
      final CertificateSigningRequest csr;
      try {
        csr = CertificateSigningRequest.parse(csrFields.field(1).asBytes);
      } on MatterCertificateException catch (e) {
        _fail('the device sent an invalid certificate signing request', e);
      }

      await _invokeStatusOnly(
        client,
        ClusterId.operationalCredentials,
        _cmdAddTrustedRootCertificate,
        TlvElement.struct([
          TlvElement.bytes(fabric.rootCertificateBytes, tag: 0),
        ]),
        'install the root certificate',
      );
      final nocResponse = await _operationalCredentials(
        client,
        _cmdAddNoc,
        TlvElement.struct([
          TlvElement.bytes(
            fabric.issueDeviceCertificate(csr.publicKey, id),
            tag: 0,
          ),
          TlvElement.bytes(fabric.ipkEpochKey, tag: 2),
          TlvElement.uint(adminSubject ?? fabric.adminSubject, tag: 3),
          TlvElement.uint(fabric.vendorId, tag: 4),
        ]),
        'install the operational certificate',
      );
      final nocStatus = nocResponse[0]?.asIntOrNull ?? 1;
      if (nocStatus != 0) {
        _fail(
          'the device refused the operational certificate: '
          '${_nocError(nocStatus)}',
        );
      }

      // ---------------------------------------------------------------- 定位
      _enter(CommissioningStage.locating);
      final paseAddress = pase.peerAddress;
      final operational = await _locate(id, [?paseAddress]);

      // ---------------------------------------------------------------- 完成
      _enter(CommissioningStage.finishing);
      final SecureSession session;
      try {
        session = await _connect(operational.addresses, id, operational.parameters);
      } catch (e) {
        _fail('could not connect to the device with its new credentials', e);
      }
      final operationalClient = InteractionClient(manager, session);
      try {
        await _generalCommissioning(
          operationalClient,
          _cmdCommissioningComplete,
          null,
          'complete commissioning',
        );
      } catch (_) {
        operationalClient.close();
        manager.removeSession(session);
        rethrow;
      }
      operationalClient.close();
      armed = false;
      return CommissionedDevice(
        nodeId: id,
        addresses: {?session.peerAddress, ...operational.addresses}.toList(),
        session: session,
        attestation: attestation,
        vendorId: attribute(
          ClusterId.basicInformation,
          BasicInformationAttribute.vendorId,
        )?.asIntOrNull,
        productId: attribute(
          ClusterId.basicInformation,
          BasicInformationAttribute.productId,
        )?.asIntOrNull,
        vendorName: text(BasicInformationAttribute.vendorName),
        productName: text(BasicInformationAttribute.productName),
        nodeLabel: text(BasicInformationAttribute.nodeLabel),
        serialNumber: text(BasicInformationAttribute.serialNumber),
      );
    } on MatterCommissioningException {
      rethrow;
    } on MatterPairingCodeException {
      rethrow;
    } on TlvException catch (e) {
      _fail('the device sent a malformed response', e);
    } catch (e) {
      _fail('the device stopped responding or refused the request', e);
    } finally {
      if (armed && !pase.isClosed) {
        // 失败了：让设备立刻回到配网之前的状态，而不是等保护期自己到期
        try {
          await client.invoke(
            _endpointRoot,
            ClusterId.generalCommissioning,
            _cmdArmFailSafe,
            fields: TlvElement.struct(const [
              TlvElement.uint(0, tag: 0),
              TlvElement.uint(0, tag: 1),
            ]),
            timeout: const Duration(seconds: 5),
          );
        } catch (_) {
          // 设备已经不理我们了
        }
      }
      client.close();
      manager.removeSession(pase);
    }
  }

  /// 保护期（秒）：设备建议的值，经隧道时步骤慢一些，至少 120 秒。
  int _failSafeSeconds(TlvElement? commissioningInfo) {
    final suggested = commissioningInfo?[0]?.asIntOrNull ?? 60;
    final max = commissioningInfo?[1]?.asIntOrNull ?? 900;
    final wanted = suggested < 120 ? 120 : suggested;
    return wanted > max ? max : wanted;
  }

  Future<TlvElement> _invoke(
    InteractionClient client,
    int cluster,
    int command,
    TlvElement? fields,
    String what,
  ) async {
    final InvokeResult result;
    try {
      result = await client.invoke(
        _endpointRoot,
        cluster,
        command,
        fields: fields,
      );
    } on MatterInteractionException catch (e) {
      _fail('could not $what', e);
    }
    return result.fields ?? const TlvElement.struct(<TlvElement>[]);
  }

  Future<void> _invokeStatusOnly(
    InteractionClient client,
    int cluster,
    int command,
    TlvElement? fields,
    String what,
  ) => _invoke(client, cluster, command, fields, what);

  /// General Commissioning 的命令：应答里的 errorCode 不为 0 就是失败。
  Future<void> _generalCommissioning(
    InteractionClient client,
    int command,
    TlvElement? fields,
    String what,
  ) async {
    final response = await _invoke(
      client,
      ClusterId.generalCommissioning,
      command,
      fields,
      what,
    );
    final code = response[0]?.asIntOrNull ?? 0;
    if (code != 0) {
      final debug = response[1];
      final detail = debug != null && debug.type == TlvType.string
          ? debug.asString
          : '';
      _fail(
        'could not $what: ${_commissioningError(code)}'
        '${detail.isEmpty ? '' : ' ($detail)'}',
      );
    }
  }

  Future<TlvElement> _operationalCredentials(
    InteractionClient client,
    int command,
    TlvElement fields,
    String what,
  ) => _invoke(client, ClusterId.operationalCredentials, command, fields, what);

  Future<X509Certificate> _certificate(
    InteractionClient client,
    int type,
  ) async {
    final response = await _operationalCredentials(
      client,
      _cmdCertificateChainRequest,
      TlvElement.struct([TlvElement.uint(type, tag: 0)]),
      'read the device attestation certificates',
    );
    try {
      return X509Certificate.parse(response.field(0).asBytes);
    } on MatterCertificateException catch (e) {
      _fail('the device sent an invalid attestation certificate', e);
    }
  }

  /// 设备证明：设备用 DAC 的私钥对"证明内容 + 本会话的挑战值"签名。
  Future<AttestationInfo> _attest(
    InteractionClient client,
    SecureSession pase,
    X509Certificate dac,
    X509Certificate pai,
  ) async {
    if (!dac.isSignedBy(pai)) {
      _fail(
        'the device attestation certificate is not signed by its '
        'intermediate certificate',
      );
    }
    final nonce = randomBytes(32);
    final response = await _operationalCredentials(
      client,
      _cmdAttestationRequest,
      TlvElement.struct([TlvElement.bytes(nonce, tag: 0)]),
      'request device attestation',
    );
    final elements = response.field(0).asBytes;
    if (!P256.verify(dac.publicKey, Uint8List.fromList([
      ...elements,
      ...pase.attestationChallenge,
    ]), response.field(1).asBytes)) {
      _fail('the device could not prove it owns its attestation certificate');
    }
    final fields = TlvElement.decode(elements);
    if (!constantTimeEquals(fields.field(2).asBytes, nonce)) {
      _fail('the device attestation does not match our request');
    }
    return AttestationInfo(
      vendorId: dac.vendorId ?? pai.vendorId,
      productId: dac.productId,
      deviceCertificateSubject: dac.commonName,
      intermediateSubject: pai.commonName,
    );
  }

  /// 在局域网里找到节点 [nodeId] 的运营地址。设备装好凭据后要过一会儿才开始广播，
  /// 所以多找几轮；始终找不到时退回到配网时用的地址（绝大多数设备两者相同）。
  Future<({List<DatagramAddress> addresses, SessionParameters parameters})>
  _locate(int nodeId, List<DatagramAddress> fallback) async {
    final instance = fabric.operationalInstanceName(nodeId).toUpperCase();
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        final found = await link.discover(
          kinds: const [MatterDeviceKinds.operational],
          timeout: Duration(milliseconds: 1500 + attempt * 1000),
        );
        for (final device in found) {
          if (device.instance.toUpperCase() != instance) continue;
          final addresses = device.datagramAddresses();
          if (addresses.isNotEmpty) {
            return (
              addresses: {...addresses, ...fallback}.toList(),
              parameters: device.sessionParameters,
            );
          }
        }
      } catch (e) {
        _log('matter: commissioning: operational discovery failed: $e');
      }
    }
    if (fallback.isEmpty) {
      _fail('the device did not show up on the network with its new identity');
    }
    _log(
      'matter: commissioning: device not found by operational discovery, '
      'using its commissioning address',
    );
    return (addresses: fallback, parameters: const SessionParameters());
  }

  Future<SecureSession> _connect(
    List<DatagramAddress> addresses,
    int nodeId,
    SessionParameters parameters,
  ) async {
    Object? last;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await establishCase(
          manager,
          addresses,
          fabric,
          nodeId,
          peerParameters: parameters,
        );
      } on MatterTimeoutException catch (e) {
        last = e;
      }
    }
    throw last!;
  }
}
