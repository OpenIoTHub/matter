// Matter 协议栈里不依赖设备就能验证的部分：TLV、配对码、密码学原语、证书、会话计数器。
// 向量取自 Matter Core Specification（附录 A 的 TLV 例子、§5.1 的配对码例子）与对应的 RFC。
import 'dart:convert';
import 'dart:typed_data';

import 'package:matter/matter.dart';
import 'package:matter/src/certificates.dart' show issueNodeCertificate;
import 'package:matter/src/crypto.dart';
import 'package:matter/src/message.dart';
import 'package:matter/src/session.dart';
import 'package:test/test.dart';

import 'test_util.dart';

Uint8List hex(String s) => unhex(s.replaceAll(' ', ''));

bool _containsSequence(List<int> haystack, List<int> needle) {
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    var match = true;
    for (var j = 0; j < needle.length && match; j++) {
      match = haystack[i + j] == needle[j];
    }
    if (match) return true;
  }
  return false;
}

void main() {
  group('TLV', () {
    // (描述, 编码, 元素)：规范附录 A.12 的例子。编码器总是选最短的整数宽度，
    // 所以"故意用了更宽的整数"的那些例子只验证解码（见下一个测试）
    final vectors = <(String, String, TlvElement)>[
      ('false', '08', const TlvElement.boolean(false)),
      ('true', '09', const TlvElement.boolean(true)),
      ('42', '00 2a', const TlvElement.sint(42)),
      ('-17', '00 ef', const TlvElement.sint(-17)),
      ('42U', '04 2a', const TlvElement.uint(42)),
      ('-170000', '02 f0 67 fd ff', const TlvElement.sint(-170000)),
      (
        '40000000000',
        '03 00 90 2f 50 09 00 00 00',
        const TlvElement.sint(40000000000),
      ),
      ('"Hello!"', '0c 06 48 65 6c 6c 6f 21', const TlvElement.string('Hello!')),
      (
        '"Tschüs"',
        '0c 07 54 73 63 68 c3 bc 73',
        const TlvElement.string('Tschüs'),
      ),
      (
        'octets',
        '10 05 00 01 02 03 04',
        TlvElement.bytes(Uint8List.fromList([0, 1, 2, 3, 4])),
      ),
      ('null', '14', const TlvElement.nil()),
      ('0.0f', '0a 00 00 00 00', const TlvElement.float32(0)),
      ('+inf f', '0a 00 00 80 7f', const TlvElement.float32(double.infinity)),
      (
        '-inf f',
        '0a 00 00 80 ff',
        const TlvElement.float32(double.negativeInfinity),
      ),
      ('0.0', '0b 00 00 00 00 00 00 00 00', const TlvElement.float64(0)),
      (
        '1/3',
        '0b 55 55 55 55 55 55 d5 3f',
        const TlvElement.float64(1.0 / 3.0),
      ),
      ('17.9', '0b 66 66 66 66 66 e6 31 40', const TlvElement.float64(17.9)),
      (
        '+inf',
        '0b 00 00 00 00 00 00 f0 7f',
        const TlvElement.float64(double.infinity),
      ),
      ('{}', '15 18', const TlvElement.struct([])),
      ('[]', '16 18', const TlvElement.array([])),
      ('[[]]', '17 18', const TlvElement.list([])),
      (
        '{0 = 42, 1 = -17}',
        '15 20 00 2a 20 01 ef 18',
        const TlvElement.struct([
          TlvElement.sint(42, tag: 0),
          TlvElement.sint(-17, tag: 1),
        ]),
      ),
      (
        '[0, 1, 2, 3, 4]',
        '16 00 00 00 01 00 02 00 03 00 04 18',
        const TlvElement.array([
          TlvElement.sint(0),
          TlvElement.sint(1),
          TlvElement.sint(2),
          TlvElement.sint(3),
          TlvElement.sint(4),
        ]),
      ),
      (
        '[[1, 0 = 42, 2, 3, 0 = -17]]',
        '17 00 01 20 00 2a 00 02 00 03 20 00 ef 18',
        const TlvElement.list([
          TlvElement.sint(1),
          TlvElement.sint(42, tag: 0),
          TlvElement.sint(2),
          TlvElement.sint(3),
          TlvElement.sint(-17, tag: 0),
        ]),
      ),
      ('1 = 42U', '24 01 2a', const TlvElement.uint(42, tag: 1)),
    ];

    test('规范里的例子：编码与解码', () {
      for (final (name, encoded, element) in vectors) {
        expect(element.encode(), hex(encoded), reason: 'encode $name');
        final decoded = TlvElement.decode(hex(encoded));
        expect(decoded.type, element.type, reason: 'decode $name');
        expect(decoded.tag, element.tag, reason: 'decode $name');
        expect(decoded.toString(), element.toString(), reason: 'decode $name');
      }
      // 单精度浮点数按值比较（17.9 在单精度里不是 17.9）
      expect(
        TlvElement.decode(hex('0a 33 33 8f 41')).asDouble,
        closeTo(17.9, 1e-6),
      );
      expect(
        TlvElement.decode(hex('0a ab aa aa 3e')).asDouble,
        closeTo(1 / 3, 1e-7),
      );
      // 混合类型的数组
      final mixed = TlvElement.decode(
        hex(
          '16 00 2a 02 f0 67 fd ff 15 18 0a 33 33 8f 41 '
          '0c 06 48 65 6c 6c 6f 21 18',
        ),
      );
      expect(mixed.children.length, 5);
      expect(mixed.children[0].asInt, 42);
      expect(mixed.children[1].asInt, -170000);
      expect(mixed.children[2].type, TlvType.struct);
      expect(mixed.children[4].asString, 'Hello!');
    });

    test('更宽的整数、带 profile 的标签只读不写', () {
      expect(TlvElement.decode(hex('01 2a 00')).asInt, 42);
      expect(TlvElement.decode(hex('05 2a 00')).asInt, 42);
      expect(TlvElement.decode(hex('06 2a 00 00 00')).asInt, 42);
      expect(TlvElement.decode(hex('07 2a 00 00 00 00 00 00 00')).asInt, 42);
      for (final encoded in [
        '44 01 00 2a', // 公共 profile，2 字节标签
        '64 a0 86 01 00 2a', // 公共 profile，4 字节标签
        'c4 f1 ff ed de 01 00 2a', // 完整限定，2 字节标签
        'e4 f1 ff ed de ed fe 55 aa 2a', // 完整限定，4 字节标签
      ]) {
        final element = TlvElement.decode(hex(encoded));
        expect(element.asInt, 42, reason: encoded);
        expect(element.tag! & tlvProfileTagFlag, isNot(0), reason: encoded);
        expect(element.encode, throwsA(isA<TlvException>()), reason: encoded);
      }
    });

    test('无符号 64 位整数、长度前缀的宽度、嵌套', () {
      // 超过 2^63 的无符号数在 Dart 里是负数，编码回去仍是原来的 8 个字节
      final big = TlvElement.decode(hex('07 ff ff ff ff ff ff ff ff'));
      expect(big.type, TlvType.unsigned);
      expect(big.asInt, -1);
      expect(big.encode(), hex('07 ff ff ff ff ff ff ff ff'));
      expect(const TlvElement.uint(0x100).encode(), hex('05 00 01'));
      expect(const TlvElement.uint(0x10000).encode(), hex('06 00 00 01 00'));
      expect(
        const TlvElement.uint(0x100000000).encode(),
        hex('07 00 00 00 00 01 00 00 00'),
      );
      final long = 'x' * 300;
      final text = TlvElement.string(long).encode();
      expect(text.sublist(0, 3), [0x0d, 0x2c, 0x01]);
      expect(TlvElement.decode(text).asString, long);

      final nested = TlvElement.fields({
        0: const TlvElement.uint(1),
        1: null,
        2: TlvElement.array([
          TlvElement.struct([TlvElement.bytes(Uint8List(2), tag: 7)]),
        ]),
      });
      final decoded = TlvElement.decode(nested.encode());
      expect(decoded[0]!.asInt, 1);
      expect(decoded[1], isNull);
      expect(decoded[2]!.children.single[7]!.asBytes, [0, 0]);
      expect(decoded.toDart(), {
        0: 1,
        2: [
          {7: Uint8List(2)},
        ],
      });
      expect(() => decoded.field(9), throwsA(isA<TlvException>()));
    });

    test('不合法的数据', () {
      for (final encoded in [
        '', // 空
        '15', // 没有结束标记
        '0c 06 48 65', // 字符串被截断
        '04', // 整数被截断
        '04 2a 00', // 多余的字节
        '0c 02 c3 28', // 不是合法的 UTF-8
        '1f', // 不认识的类型
        '38', // 带标签的结束标记
        '18', // 顶层的结束标记
      ]) {
        expect(
          () => TlvElement.decode(hex(encoded)),
          throwsA(isA<TlvException>()),
          reason: encoded,
        );
      }
      // 嵌套过深
      final deep = Uint8List.fromList([
        ...List.filled(40, 0x15),
        ...List.filled(40, 0x18),
      ]);
      expect(() => TlvElement.decode(deep), throwsA(isA<TlvException>()));
    });
  });

  group('配对码', () {
    test('11 位数字配对码', () {
      final code = MatterPairingCode.parse('3497-011-2332');
      expect(code.passcode, 20202021);
      expect(code.shortDiscriminator, 15);
      expect(code.longDiscriminator, isNull);
      expect(code.vendorId, isNull);
      expect(code.matchesDiscriminator(3840), isTrue);
      expect(code.matchesDiscriminator(0xf00 | 0x7f), isTrue);
      expect(code.matchesDiscriminator(0xe00), isFalse);
      expect(MatterPairingCode.parse(' 34970112332 ').passcode, 20202021);
    });

    test('21 位数字配对码带厂商与产品 id', () {
      final code = MatterPairingCode.parse('749701123365521327694');
      expect(code.passcode, 20202021);
      expect(code.shortDiscriminator, 15);
      expect(code.vendorId, 65521);
      expect(code.productId, 32769);
      expect(code.commissioningFlow, 1);
    });

    test('二维码', () {
      final code = MatterPairingCode.parse('MT:Y.K9042C00KA0648G00');
      expect(code.passcode, 20202021);
      expect(code.longDiscriminator, 3840);
      expect(code.shortDiscriminator, 15);
      expect(code.vendorId, 0xfff1);
      expect(code.productId, 0x8000);
      expect(code.commissioningFlow, 0);
      expect(code.discoveryCapabilities, 2);
      expect(code.matchesDiscriminator(3840), isTrue);
      expect(code.matchesDiscriminator(3841), isFalse);
      // 二维码内容后面可以带厂商自定义的 TLV 数据
      expect(
        MatterPairingCode.parse('mt:Y.K9042C00KA0648G00').passcode,
        20202021,
      );
    });

    test('不合法的配对码', () {
      for (final input in [
        '',
        '34970112333', // 校验位不对
        '3497011233', // 少一位
        '349701123321', // 多一位
        '3497011233a',
        '00000000000', // 口令为 0
        'MT:',
        'MT:Y.K9042C00KA0648G0', // 被截断
        'MT:Y.K9042C00KA0648G0!', // 不是 Base38 字符
      ]) {
        expect(MatterPairingCode.tryParse(input), isNull, reason: input);
        expect(
          () => MatterPairingCode.parse(input),
          throwsA(isA<FormatException>()),
          reason: input,
        );
      }
    });
  });

  group('密码学原语', () {
    test('HMAC / HKDF / PBKDF2 的 RFC 向量', () {
      // RFC 4231 用例 2
      expect(
        hexEncode(
          hmacSha256(
            utf8.encode('Jefe'),
            utf8.encode('what do ya want for nothing?'),
          ),
        ),
        '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843',
      );
      // RFC 5869 用例 1
      expect(
        hexEncode(
          hkdfSha256(
            ikm: hex('0b' * 22),
            salt: hex('000102030405060708090a0b0c'),
            info: hex('f0f1f2f3f4f5f6f7f8f9'),
            length: 42,
          ),
        ),
        '3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf'
        '34007208d5b887185865',
      );
      // RFC 7914 §11
      expect(
        hexEncode(
          pbkdf2Sha256(utf8.encode('passwd'), utf8.encode('salt'), 1, 64),
        ),
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
        '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
      );
    });

    test('AES-CCM：RFC 3610 之外的 16 字节标签、13 字节随机数；篡改被发现', () {
      final key = hex('c0c1c2c3c4c5c6c7c8c9cacbcccdcecf');
      final nonce = hex('00000003020100a0a1a2a3a4a5');
      final aad = hex('0001020304050607');
      final plain = hex('08090a0b0c0d0e0f101112131415161718191a1b1c1d1e');
      final sealed = aesCcmEncrypt(key, nonce, plain, aad: aad);
      expect(sealed.length, plain.length + aesCcmTagLength);
      // 密文部分与 RFC 3610 向量 1 相同（标签长度不同，标签不同）
      expect(
        hexEncode(sealed.sublist(0, plain.length)),
        '588c979a61c663d2f066d0c2c0f989806d5f6b61dac384',
      );
      expect(aesCcmDecrypt(key, nonce, sealed, aad: aad), plain);
      final tampered = Uint8List.fromList(sealed)..[3] ^= 1;
      expect(
        () => aesCcmDecrypt(key, nonce, tampered, aad: aad),
        throwsA(isA<MatterCryptoException>()),
      );
      expect(
        () => aesCcmDecrypt(key, nonce, sealed, aad: hex('00')),
        throwsA(isA<MatterCryptoException>()),
      );
    });

    test('P-256：签名与验证、ECDH、不在曲线上的点', () {
      final alice = P256.generateKeyPair();
      final bob = P256.generateKeyPair();
      expect(alice.publicKey.length, 65);
      expect(alice.publicKey[0], 4);
      expect(
        P256.ecdh(alice.privateKey, bob.publicKey),
        P256.ecdh(bob.privateKey, alice.publicKey),
      );
      final message = utf8.encode('matter');
      final signature = P256.sign(alice.privateKey, message);
      expect(signature.length, 64);
      expect(P256.verify(alice.publicKey, message, signature), isTrue);
      expect(P256.verify(bob.publicKey, message, signature), isFalse);
      expect(
        P256.verify(alice.publicKey, utf8.encode('Matter'), signature),
        isFalse,
      );
      final restored = P256KeyPair.fromPrivateKeyBytes(
        bigIntToBytes(alice.privateKey, 32),
      );
      expect(restored.publicKey, alice.publicKey);
      final offCurve = Uint8List.fromList(alice.publicKey)..[40] ^= 1;
      expect(
        () => P256.decodePoint(offCurve),
        throwsA(isA<MatterCryptoException>()),
      );
    });
  });

  group('证书与 Fabric', () {
    test('根证书自签、节点证书由根签发；TLV 往返后仍然验得过', () {
      final fabric = MatterFabric.create();
      final rootKey = fabric.rootKey.publicKey;
      final root = MatterCertificate.decodeTlv(fabric.rootCertificateBytes);
      expect(root.verifySignature(rootKey), isTrue);
      expect(root.publicKey, rootKey);
      expect(root.isCa, isTrue);
      expect(root.subjectKeyId, root.authorityKeyId);
      expect(root.isValidAt(DateTime.now()), isTrue);

      final controller = MatterCertificate.decodeTlv(
        fabric.controllerCertificateBytes,
      );
      expect(controller.verifySignature(rootKey), isTrue);
      expect(controller.subjectNodeId, fabric.controllerNodeId);
      expect(controller.subjectFabricId, fabric.fabricId);
      expect(controller.isCa, isFalse);
      expect(controller.authorityKeyId, root.subjectKeyId);

      final deviceKey = P256.generateKeyPair();
      final nodeId = fabric.allocateNodeId();
      final nocBytes = fabric.issueDeviceCertificate(deviceKey.publicKey, nodeId);
      final noc = MatterCertificate.decodeTlv(nocBytes);
      expect(noc.verifySignature(rootKey), isTrue);
      expect(noc.subjectNodeId, nodeId);
      expect(noc.publicKey, deviceKey.publicKey);
      expect(noc.encodeTlv(), nocBytes);

      // 别的根的公钥验不过
      expect(
        noc.verifySignature(MatterFabric.create().rootKey.publicKey),
        isFalse,
      );
      // 证书里的节点 id 被改掉之后，签名对不上
      final forged = MatterCertificate.decodeTlv(
        fabric.issueDeviceCertificate(deviceKey.publicKey, nodeId + 1),
      )..signature = noc.signature;
      expect(forged.verifySignature(rootKey), isFalse);
    });

    test('Fabric 的 JSON 往返；运营实例名', () {
      final fabric = MatterFabric.create(label: '家');
      final json = jsonDecode(jsonEncode(fabric.toJson())) as Map<String, dynamic>;
      final restored = MatterFabric.fromJson(json);
      expect(restored.fabricId, fabric.fabricId);
      expect(restored.controllerNodeId, fabric.controllerNodeId);
      expect(restored.rootKey.publicKey, fabric.rootKey.publicKey);
      expect(restored.rootCertificateBytes, fabric.rootCertificateBytes);
      expect(restored.controllerCertificateBytes, fabric.controllerCertificateBytes);
      expect(restored.ipkEpochKey, fabric.ipkEpochKey);
      expect(restored.operationalIpk, fabric.operationalIpk);
      expect(restored.label, '家');
      expect(
        fabric.operationalInstanceName(0x2a),
        '${hexEncode(fabric.compressedFabricId).toUpperCase()}-000000000000002A',
      );
      expect(hex64(0x2a), '000000000000002A');
      expect(parseHex64('FFFFFFFFFFFFFFFF').toUnsigned(64), (-1).toUnsigned(64));
      final ids = {for (var i = 0; i < 64; i++) fabric.allocateNodeId()};
      expect(ids.length, 64);
      expect(ids.every((id) => id > 0), isTrue);
    });

    test('控制器的 NOC 带管理员 CAT；CAT 主题按无符号 64 位编码', () {
      final fabric = MatterFabric.create();
      expect(fabric.adminCat, defaultAdminCat);
      final controller = MatterCertificate.decodeTlv(
        fabric.controllerCertificateBytes,
      );
      expect(controller.subjectCats, [defaultAdminCat]);
      expect(controller.verifySignature(fabric.rootPublicKey), isTrue);
      // X.509 里 CAT 是 8 位大写十六进制的 UTF8String（OID 1.3.6.1.4.1.37244.1.6）
      final tbs = controller.tbsDer();
      final oidAndValue = [
        ...hex('06 0a 2b 06 01 04 01 82 a2 7c 01 06'),
        ...hex('0c 08'),
        ...ascii.encode('00010001'),
      ];
      expect(_containsSequence(tbs, oidAndValue), isTrue);

      expect(hex64(catSubject(0x00010001)), 'FFFFFFFD00010001');
      expect(fabric.adminSubject, catSubject(defaultAdminCat));
      final encoded = TlvElement.uint(fabric.adminSubject, tag: 3).encode();
      expect(encoded, hex('27 03 01 00 01 00 fd ff ff ff'));
      expect(TlvElement.decode(encoded).asInt, fabric.adminSubject);
    });

    test('共享部分不含控制器身份；另一台手机加入后是同一个根、不同的节点', () {
      final first = MatterFabric.create(label: '家');
      final shared =
          jsonDecode(jsonEncode(first.toSharedJson())) as Map<String, dynamic>;
      expect(shared.keys, isNot(contains('controllerNodeId')));
      expect(shared.keys, isNot(contains('controllerKey')));
      expect(shared.keys, isNot(contains('controllerCertificate')));

      final second = MatterFabric.joinShared(shared);
      expect(second.sharesRootWith(first), isTrue);
      expect(first.sharesRootWith(second), isTrue);
      expect(second.fabricId, first.fabricId);
      expect(second.rootCertificateBytes, first.rootCertificateBytes);
      expect(second.operationalIpk, first.operationalIpk);
      expect(second.compressedFabricId, first.compressedFabricId);
      expect(second.adminSubject, first.adminSubject);
      expect(second.label, '家');
      expect(second.controllerNodeId, isNot(first.controllerNodeId));
      expect(second.controllerKey.publicKey, isNot(first.controllerKey.publicKey));
      final noc = MatterCertificate.decodeTlv(second.controllerCertificateBytes);
      expect(noc.verifySignature(first.rootPublicKey), isTrue);
      expect(noc.subjectNodeId, second.controllerNodeId);
      expect(noc.subjectCats, [first.adminCat]);

      expect(second.sharesRootWith(MatterFabric.create()), isFalse);
      // 根私钥和根证书对不上：拒绝
      final tampered = Map<String, dynamic>.of(shared)
        ..['rootKey'] = MatterFabric.create().toSharedJson()['rootKey'];
      expect(() => MatterFabric.joinShared(tampered), throwsFormatException);
    });

    test('早期版本的数据没有 CAT：补上默认 CAT，节点 id 与密钥不变', () {
      final current = MatterFabric.create();
      final legacy = Map<String, dynamic>.of(current.toJson())
        ..remove('adminCat');
      final rootKey = current.rootKey;
      final oldKey = P256.generateKeyPair();
      legacy['controllerKey'] = base64Encode(oldKey.privateKeyBytes);
      legacy['controllerCertificate'] = base64Encode(
        issueNodeCertificate(
          rootKey: rootKey,
          root: current.rootCertificate,
          publicKey: oldKey.publicKey,
          fabricId: current.fabricId,
          nodeId: current.controllerNodeId,
        ).encodeTlv(),
      );
      final migrated = MatterFabric.fromJson(legacy);
      expect(migrated.adminCat, defaultAdminCat);
      expect(migrated.controllerNodeId, current.controllerNodeId);
      expect(migrated.controllerKey.publicKey, oldKey.publicKey);
      final noc = MatterCertificate.decodeTlv(migrated.controllerCertificateBytes);
      expect(noc.subjectCats, [defaultAdminCat]);
      expect(noc.subjectNodeId, current.controllerNodeId);
      expect(noc.publicKey, oldKey.publicKey);
      expect(noc.verifySignature(rootKey.publicKey), isTrue);
      // 已经带 CAT 的证书原样保留
      expect(
        MatterFabric.fromJson(migrated.toJson()).controllerCertificateBytes,
        migrated.controllerCertificateBytes,
      );
    });

    test('ACL：给 CAT 补一条管理员条目；已经有了就不动', () {
      const nodeSubject = 0x1234;
      final cat = catSubject(defaultAdminCat);
      // 设备按 Fabric 过滤读出来的 ACL：配网时登记的节点 id，带只读的 FabricIndex
      final read = TlvElement.decode(
        TlvElement.array([
          TlvElement.struct([
            const TlvElement.uint(AccessPrivilege.administer, tag: 1),
            const TlvElement.uint(AccessAuthMode.caseSession, tag: 2),
            TlvElement.array([const TlvElement.uint(nodeSubject)], tag: 3),
            const TlvElement.nil(tag: 4),
            const TlvElement.uint(1, tag: 0xfe),
          ]),
        ]).encode(),
      );
      final updated = aclWithAdministrator(read, cat)!;
      expect(updated.children, hasLength(2));
      expect(updated.children.first[0xfe], isNull);
      expect(updated.children.first[3]!.children.single.asInt, nodeSubject);
      final added = updated.children.last;
      expect(added[1]!.asInt, AccessPrivilege.administer);
      expect(added[2]!.asInt, AccessAuthMode.caseSession);
      expect(added[3]!.children.single.asInt, cat);
      expect(added[4]!.type, TlvType.nil);

      final reread = TlvElement.decode(updated.encode());
      expect(aclWithAdministrator(reread, cat), isNull);
      expect(aclWithAdministrator(reread, nodeSubject), isNull);
      // 只管某些目标的管理员条目不算
      final scoped = TlvElement.array([
        TlvElement.struct([
          const TlvElement.uint(AccessPrivilege.administer, tag: 1),
          const TlvElement.uint(AccessAuthMode.caseSession, tag: 2),
          TlvElement.array([TlvElement.uint(cat)], tag: 3),
          TlvElement.array([
            TlvElement.struct([const TlvElement.uint(1, tag: 1)]),
          ], tag: 4),
        ]),
      ]);
      expect(aclWithAdministrator(scoped, cat)!.children, hasLength(2));
    });

    test('压缩 Fabric ID：规范 §4.3.2.2 的例子', () {
      // 根公钥（去掉 0x04 前缀）与 Fabric ID 0x2906C908D115D362 → 87E1B004E235A130
      final rootPublicKey = hex(
        '04 4a 9f 42 b1 ca 48 40 d3 72 92 bb c7 f6 a7 e1 1e 22 20 0c 97 6f c9 00 '
        'db c9 8a 7a 38 3a 64 1c b8 25 4a 2e 56 d4 e2 95 a8 47 94 3b 4e 38 97 c4 '
        'a7 73 e9 30 27 7b 4d 9f be de 8a 05 26 86 bf ac fa',
      );
      final fabricId = ByteData(8)..setUint64(0, 0x2906C908D115D362);
      expect(
        hexEncode(
          hkdfSha256(
            ikm: Uint8List.sublistView(rootPublicKey, 1),
            salt: fabricId.buffer.asUint8List(),
            info: utf8.encode('CompressedFabric'),
            length: 8,
          ),
        ).toUpperCase(),
        '87E1B004E235A130',
      );
    });
  });

  group('会话', () {
    test('报文计数器窗口：重复的、太旧的被拒绝，窗口内乱序的接受一次', () {
      final window = MessageCounterWindow();
      expect(window.accept(100), isTrue);
      expect(window.accept(100), isFalse);
      expect(window.accept(101), isTrue);
      expect(window.accept(99), isTrue);
      expect(window.accept(99), isFalse);
      expect(window.accept(140), isTrue);
      expect(window.accept(139), isTrue);
      expect(window.accept(108), isTrue); // 距离 32：窗口最远的一格
      expect(window.accept(108), isFalse);
      expect(window.accept(107), isFalse); // 落在窗口外面
      expect(window.accept(100), isFalse);
      expect(window.accept(140), isFalse);
    });

    test('报文头的编解码', () {
      final header = MessageHeader(
        sessionId: 0x1234,
        securityFlags: 0,
        messageCounter: 0xdeadbeef,
        sourceNodeId: 0x0102030405060708,
      );
      final encoded = header.encode();
      final (decoded, length) = MessageHeader.decode(encoded);
      expect(length, encoded.length);
      expect(decoded.sessionId, 0x1234);
      expect(decoded.messageCounter, 0xdeadbeef);
      expect(decoded.sourceNodeId, 0x0102030405060708);
      expect(decoded.destinationNodeId, isNull);
      expect(
        () => MessageHeader.decode(Uint8List.sublistView(encoded, 0, 5)),
        throwsA(isA<MatterMessageException>()),
      );
    });

    test('SessionParameters：TLV 往返与缺省值', () {
      const parameters = SessionParameters(
        idleInterval: Duration(milliseconds: 800),
        activeInterval: Duration(milliseconds: 250),
        activeThreshold: Duration(milliseconds: 5000),
      );
      final decoded = SessionParameters.fromTlv(
        TlvElement.decode(parameters.toTlv().encode()),
      );
      expect(decoded.idleInterval, parameters.idleInterval);
      expect(decoded.activeInterval, parameters.activeInterval);
      expect(decoded.activeThreshold, parameters.activeThreshold);
      final defaults = SessionParameters.fromTlv(const TlvElement.struct([]));
      expect(defaults.idleInterval, const Duration(milliseconds: 500));
      expect(defaults.activeInterval, const Duration(milliseconds: 300));
    });
  });

  group('发现结果', () {
    MatterDiscoveredDevice entry(String kind, String instance, String host,
            {int port = 5540}) =>
        MatterDiscoveredDevice(
          kind: kind,
          instance: instance,
          host: host,
          port: port,
          addresses: const ['192.168.1.20', 'fe80::1c2', 'fd00::1c2'],
          txt: const {'D': '3840', 'VP': '65521+32768', 'CM': '2', 'SII': '800'},
        );

    test('TXT 的含义：判别码、厂商与产品、配网模式、MRP 参数；地址的先后', () {
      final device = entry(MatterDeviceKinds.commissionable, 'A', 'h.local');
      expect(device.discriminator, 3840);
      expect(device.vendorId, 65521);
      expect(device.productId, 32768);
      expect(device.commissioningMode, 2);
      expect(device.deviceName, '');
      expect(device.sessionParameters.idleInterval,
          const Duration(milliseconds: 800));
      expect(device.sessionParameters.activeInterval,
          const Duration(milliseconds: 300));
      // 全局 / ULA 的 IPv6 在前，其次 IPv4，链路本地最后
      expect(device.datagramAddresses().map((a) => a.host),
          ['fd00::1c2', '192.168.1.20', 'fe80::1c2']);
      expect(device.datagramAddresses(limit: 1).single.host, 'fd00::1c2');
      // 一长串临时 IPv6 把名额占满时，IPv4 仍然留在里面
      final crowded = MatterDiscoveredDevice(
        kind: MatterDeviceKinds.commissionable,
        instance: 'A',
        host: 'h.local',
        port: 5540,
        addresses: [
          for (var i = 0; i < 9; i++) '2409:8a30:31:9ec0::$i',
          '192.168.1.16',
          'fe80::1',
        ],
        txt: const {},
      );
      final hosts = crowded.datagramAddresses().map((a) => a.host).toList();
      expect(hosts, contains('192.168.1.16'));
      expect(hosts.length, lessThanOrEqualTo(8));
    });

    test('同一台设备的旧配网记录只算一次；运营条目不合并', () {
      const c = MatterDeviceKinds.commissionable;
      const o = MatterDeviceKinds.operational;
      final unique = uniqueMatterEndpoints([
        entry(c, 'NEW', 'Host.local'),
        entry(c, 'OLD', 'host.local'),
        // 同一台主机上的另一台设备（端口不同）
        entry(c, 'OTHER', 'host.local', port: 5541),
        // 没有主机名的条目原样保留
        entry(c, 'X', ''),
        entry(c, 'Y', ''),
        // 一台设备加入了两个 Fabric：两条运营记录的主机名与端口相同
        entry(o, 'F1-01', 'host.local'),
        entry(o, 'F2-01', 'host.local'),
      ]);
      expect(unique.map((d) => d.instance),
          ['NEW', 'OTHER', 'X', 'Y', 'F1-01', 'F2-01']);
    });
  });
}
