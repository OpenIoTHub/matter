/// Fabric：访问端作为 Matter 控制器的身份（Matter Core Specification §2.5、§4.14.2、§6.5）。
///
/// 一个 Fabric = 一个根证书（和它的私钥）+ Fabric ID + 身份保护密钥（IPK）。控制器自己和它
/// 添加的每台设备都持有由这个根证书签发的节点证书（NOC），CASE 握手时互相出示。
/// **根私钥就是对这些设备的全部控制权**，[MatterFabric.toJson] 的结果必须妥善保存。
///
/// 同一个 Fabric 可以有多个控制器（同一个账号的几台手机）：根证书、根私钥与 IPK 是共享的
/// （[MatterFabric.toSharedJson]），每个控制器各有自己的节点 id 与运营密钥
/// （[MatterFabric.joinShared]），它们的 NOC 都带同一个管理员 CAT（[MatterFabric.adminCat]），
/// 设备的 ACL 把管理员权限授给这个 CAT，所以任何一台手机添加的设备，别的手机都能控制。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'certificates.dart';
import 'crypto.dart';

/// 默认的管理员 CAT：标识 0x0001、版本 1（CAT 的版本从 1 开始，§6.6.2.1.2）。
const int defaultAdminCat = 0x00010001;

/// CAT 在 ACL 与 AddNOC 的 CaseAdminSubject 里的写法：`0xFFFFFFFD_IIIIVVVV`。
/// 结果大于 2^63，在 Dart 里是负数（TLV 按无符号 64 位编码）。
int catSubject(int cat) => (0xFFFFFFFD << 32) | (cat & 0xffffffff);

/// 一个 Fabric 的全部凭据：共享的根与本控制器自己的身份。
class MatterFabric {
  MatterFabric._({
    required this.fabricId,
    required this.rootKey,
    required this.rootCertificate,
    required this.ipkEpochKey,
    required this.adminCat,
    required this.controllerNodeId,
    required this.controllerKey,
    required this.controllerCertificate,
    required this.vendorId,
    required this.label,
  }) : rootCertificateBytes = rootCertificate.encodeTlv(),
       controllerCertificateBytes = controllerCertificate.encodeTlv() {
    final fabricIdBytes = ByteData(8)..setUint64(0, fabricId);
    compressedFabricId = hkdfSha256(
      ikm: Uint8List.sublistView(rootKey.publicKey, 1),
      salt: fabricIdBytes.buffer.asUint8List(),
      info: utf8.encode('CompressedFabric'),
      length: 8,
    );
    operationalIpk = hkdfSha256(
      ikm: ipkEpochKey,
      salt: compressedFabricId,
      info: utf8.encode('GroupKey v1.0'),
      length: 16,
    );
  }

  /// 新建一个 Fabric：生成根密钥与根证书、IPK，并给控制器自己签发节点证书。
  factory MatterFabric.create({
    int vendorId = 0xfff1,
    String label = 'OpenIoTHub',
    DateTime? now,
  }) {
    final rootKey = P256.generateKeyPair();
    return _withController(
      _SharedRoot(
        fabricId: _randomId(),
        rootKey: rootKey,
        rootCertificate: issueRootCertificate(
          rootKey: rootKey,
          rcacId: _randomId(),
          now: now,
        ),
        ipkEpochKey: randomBytes(16),
        adminCat: defaultAdminCat,
        vendorId: vendorId,
        label: label,
      ),
      now: now,
    );
  }

  /// 以一个新控制器的身份加入已有的 Fabric（[toSharedJson] 的结果）：
  /// 生成自己的节点 id 与运营密钥，用共享的根私钥给自己签发带管理员 CAT 的 NOC。
  factory MatterFabric.joinShared(Map<String, dynamic> json, {DateTime? now}) =>
      _withController(_SharedRoot.fromJson(json), now: now);

  /// 从 [toJson] 的结果恢复。
  ///
  /// 早期版本写的数据没有管理员 CAT：补上默认的 CAT，并用原来的节点 id 与密钥重新签发
  /// 控制器证书（设备 ACL 里登记的是这个节点 id，所以原来的设备照样认它）。
  factory MatterFabric.fromJson(Map<String, dynamic> json, {DateTime? now}) {
    final shared = _SharedRoot.fromJson(json);
    final nodeId = _id(json, 'controllerNodeId');
    final key = P256KeyPair.fromPrivateKeyBytes(_bytes(json, 'controllerKey'));
    var certificate = MatterCertificate.decodeTlv(
      _bytes(json, 'controllerCertificate'),
    );
    if (!certificate.subjectCats.contains(shared.adminCat)) {
      certificate = _issueController(shared, nodeId, key, now);
    }
    return MatterFabric._(
      fabricId: shared.fabricId,
      rootKey: shared.rootKey,
      rootCertificate: shared.rootCertificate,
      ipkEpochKey: shared.ipkEpochKey,
      adminCat: shared.adminCat,
      controllerNodeId: nodeId,
      controllerKey: key,
      controllerCertificate: certificate,
      vendorId: shared.vendorId,
      label: shared.label,
    );
  }

  static MatterFabric _withController(_SharedRoot shared, {DateTime? now}) {
    final key = P256.generateKeyPair();
    final nodeId = _randomId();
    return MatterFabric._(
      fabricId: shared.fabricId,
      rootKey: shared.rootKey,
      rootCertificate: shared.rootCertificate,
      ipkEpochKey: shared.ipkEpochKey,
      adminCat: shared.adminCat,
      controllerNodeId: nodeId,
      controllerKey: key,
      controllerCertificate: _issueController(shared, nodeId, key, now),
      vendorId: shared.vendorId,
      label: shared.label,
    );
  }

  static MatterCertificate _issueController(
    _SharedRoot shared,
    int nodeId,
    P256KeyPair key,
    DateTime? now,
  ) => issueNodeCertificate(
    rootKey: shared.rootKey,
    root: shared.rootCertificate,
    publicKey: key.publicKey,
    fabricId: shared.fabricId,
    nodeId: nodeId,
    cats: [shared.adminCat],
    now: now,
  );

  final int fabricId;
  final P256KeyPair rootKey;
  final MatterCertificate rootCertificate;
  final Uint8List rootCertificateBytes;

  /// IPK 的纪元密钥：配网时交给设备（AddNOC 的 IPKValue）。
  final Uint8List ipkEpochKey;

  /// 管理员 CAT：本 Fabric 每个控制器的 NOC 都带它，配网时登记为设备的管理员。
  final int adminCat;

  /// 控制器自己的节点 id、运营密钥与节点证书（每个控制器各不相同，不共享）。
  final int controllerNodeId;
  final P256KeyPair controllerKey;
  final MatterCertificate controllerCertificate;
  final Uint8List controllerCertificateBytes;

  /// 配网时登记为管理员的厂商 id。没有 CSA 分配的厂商 id，用测试厂商 0xFFF1。
  final int vendorId;

  /// 设备上显示的 Fabric 名称。
  final String label;

  /// 压缩的 Fabric ID（8 字节）：运营发现的实例名前缀，也是派生 IPK 的盐。
  late final Uint8List compressedFabricId;

  /// 由纪元密钥派生出来的运营 IPK（CASE 握手里用的那个）。
  late final Uint8List operationalIpk;

  Uint8List get rootPublicKey => rootKey.publicKey;

  /// 配网时交给设备的 CaseAdminSubject，也是 ACL 里管理员条目的主题。
  int get adminSubject => catSubject(adminCat);

  /// 和 [other] 是不是同一个 Fabric（同一个根、同一个 Fabric ID）。
  bool sharesRootWith(MatterFabric other) =>
      fabricId == other.fabricId &&
      constantTimeEquals(rootPublicKey, other.rootPublicKey);

  /// 运营发现（`_matter._tcp`）里某个节点的实例名：`<压缩 Fabric ID>-<Node ID>`。
  String operationalInstanceName(int nodeId) =>
      '${hexEncode(compressedFabricId).toUpperCase()}-${hex64(nodeId)}';

  /// 给一台新设备挑一个节点 id。
  int allocateNodeId() {
    while (true) {
      final id = _randomId();
      if (id != controllerNodeId) return id;
    }
  }

  /// 给设备签发节点证书（[publicKey] 来自设备的 CSR）。
  Uint8List issueDeviceCertificate(Uint8List publicKey, int nodeId) =>
      issueNodeCertificate(
        rootKey: rootKey,
        root: rootCertificate,
        publicKey: publicKey,
        fabricId: fabricId,
        nodeId: nodeId,
      ).encodeTlv();

  /// 各控制器共享的部分（含根私钥）：同步给同一个账号的其它手机，它们用 [joinShared] 加入。
  Map<String, dynamic> toSharedJson() => {
    'version': 1,
    'fabricId': hex64(fabricId),
    'label': label,
    'vendorId': vendorId,
    'rootKey': base64Encode(rootKey.privateKeyBytes),
    'rootCertificate': base64Encode(rootCertificateBytes),
    'ipk': base64Encode(ipkEpochKey),
    'adminCat': adminCat,
  };

  /// 全部凭据（共享的根 + 本控制器的身份），用于本机持久化。
  Map<String, dynamic> toJson() => {
    ...toSharedJson(),
    'controllerNodeId': hex64(controllerNodeId),
    'controllerKey': base64Encode(controllerKey.privateKeyBytes),
    'controllerCertificate': base64Encode(controllerCertificateBytes),
  };
}

/// Fabric 里各控制器共享的部分。
class _SharedRoot {
  const _SharedRoot({
    required this.fabricId,
    required this.rootKey,
    required this.rootCertificate,
    required this.ipkEpochKey,
    required this.adminCat,
    required this.vendorId,
    required this.label,
  });

  factory _SharedRoot.fromJson(Map<String, dynamic> json) {
    final rootKey = P256KeyPair.fromPrivateKeyBytes(_bytes(json, 'rootKey'));
    final rootCertificate = MatterCertificate.decodeTlv(
      _bytes(json, 'rootCertificate'),
    );
    if (!constantTimeEquals(rootCertificate.publicKey, rootKey.publicKey)) {
      throw const FormatException('fabric: root key does not match the root certificate');
    }
    final cat = json['adminCat'];
    final vendor = json['vendorId'];
    final label = json['label'];
    final ipk = _bytes(json, 'ipk');
    if (ipk.length != 16) throw const FormatException('fabric: bad ipk');
    return _SharedRoot(
      fabricId: _id(json, 'fabricId'),
      rootKey: rootKey,
      rootCertificate: rootCertificate,
      ipkEpochKey: ipk,
      adminCat: cat is int && cat > 0 && cat & 0xffff != 0 ? cat : defaultAdminCat,
      vendorId: vendor is int ? vendor : 0xfff1,
      label: label is String ? label : '',
    );
  }

  final int fabricId;
  final P256KeyPair rootKey;
  final MatterCertificate rootCertificate;
  final Uint8List ipkEpochKey;
  final int adminCat;
  final int vendorId;
  final String label;
}

Uint8List _bytes(Map<String, dynamic> json, String key) {
  final v = json[key];
  if (v is! String) throw FormatException('fabric: missing $key');
  return base64Decode(v);
}

int _id(Map<String, dynamic> json, String key) {
  final v = json[key];
  if (v is! String) throw FormatException('fabric: missing $key');
  return parseHex64(v);
}

/// 随机的 id：非零，落在运营节点 id 的范围内，并且小于 2^62（十六进制 / JSON 都不出岔子）。
int _randomId() {
  while (true) {
    final bytes = randomBytes(8);
    bytes[0] &= 0x3f;
    final id = ByteData.sublistView(bytes).getUint64(0);
    if (id != 0) return id;
  }
}

/// 16 位十六进制 → 64 位整数（超过 2^63 的值回绕为负数）。
int parseHex64(String text) {
  if (text.isEmpty || text.length > 16) {
    throw FormatException('not a 64-bit hex value: $text');
  }
  return BigInt.parse(text, radix: 16).toSigned(64).toInt();
}
