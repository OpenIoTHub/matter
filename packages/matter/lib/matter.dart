/// Matter 控制器（纯 Dart）。
///
/// 配网、安全会话（PASE / CASE）与交互模型都在这里完成。设备所在的局域网经
/// [MatterLink] 到达：本机局域网用 [LocalMatterLink]；经网关远程访问时由调用方
/// 实现同一个接口。
///
/// ```dart
/// final fabric = MatterFabric.create();
/// final controller = MatterController(
///   fabric: fabric,
///   link: await LocalMatterLink.open(),
/// );
/// final added = await controller.commission(MatterPairingCode.parse('3497-011-2332'));
/// final node = added.node..startMonitoring();
/// await node.invoke(2, ClusterId.onOff, 0x02); // Toggle
/// ```
///
/// 这个库只管协议：路径是数字、值是 TLV。界面在 `matter_ui`。
library;

export 'src/access_control.dart';
export 'src/certificates.dart'
    show
        CertificateSigningRequest,
        MatterCertificate,
        MatterCertificateException,
        X509Certificate,
        hex64;
export 'src/clusters.dart';
export 'src/commissioning.dart';
export 'src/controller.dart';
export 'src/crypto.dart' show MatterCryptoException, hexDecode, hexEncode;
export 'src/directory.dart';
export 'src/endpoint.dart';
export 'src/exchange.dart'
    show MatterLogger, MatterStatusException, MatterTimeoutException, MatterTransportProfile;
export 'src/fabric.dart';
export 'src/interaction.dart';
export 'src/link.dart';
export 'src/message.dart' show MatterMessageException, StatusReport;
export 'src/pairing_code.dart';
export 'src/pase.dart' show MatterPairingCodeException;
export 'src/session.dart' show MatterSessionClosedException, SessionParameters;
export 'src/share.dart';
export 'src/tlv.dart';
