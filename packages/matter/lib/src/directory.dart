/// 本机保存的 Fabric 与已添加的节点。不含网关或云同步。
library;

import 'dart:convert';
import 'dart:io';

import 'certificates.dart' show hex64;
import 'fabric.dart';
import 'transport/datagram.dart';

/// 一台已经加入 Fabric 的节点。
class MatterNodeRecord {
  const MatterNodeRecord({
    required this.nodeId,
    required this.name,
    this.addresses = const <String>[],
    this.vendorName = '',
    this.productName = '',
    this.vendorId,
    this.productId,
    this.serialNumber = '',
  });

  static MatterNodeRecord? fromJson(Object? json) {
    if (json is! Map) return null;
    final nodeId = json['nodeId'];
    if (nodeId is! String) return null;
    final int id;
    try {
      id = parseHex64(nodeId);
    } on FormatException {
      return null;
    }
    String text(String key) {
      final value = json[key];
      return value is String ? value : '';
    }

    int? number(String key) {
      final value = json[key];
      return value is int ? value : null;
    }

    final addresses = json['addresses'];
    return MatterNodeRecord(
      nodeId: id,
      name: text('name'),
      addresses: [
        if (addresses is List)
          for (final item in addresses)
            if (item is String) item,
      ],
      vendorName: text('vendorName'),
      productName: text('productName'),
      vendorId: number('vendorId'),
      productId: number('productId'),
      serialNumber: text('serialNumber'),
    );
  }

  final int nodeId;
  final String name;
  final List<String> addresses;
  final String vendorName;
  final String productName;
  final int? vendorId;
  final int? productId;
  final String serialNumber;

  String get key => hex64(nodeId);

  MatterNodeRecord copyWith({String? name}) => MatterNodeRecord(
    nodeId: nodeId,
    name: name ?? this.name,
    addresses: addresses,
    vendorName: vendorName,
    productName: productName,
    vendorId: vendorId,
    productId: productId,
    serialNumber: serialNumber,
  );

  List<DatagramAddress> get datagramAddresses => [
    for (final text in addresses) ?_parseAddress(text),
  ];

  Map<String, dynamic> toJson() => {
    'nodeId': key,
    'name': name,
    if (addresses.isNotEmpty) 'addresses': addresses,
    if (vendorName.isNotEmpty) 'vendorName': vendorName,
    if (productName.isNotEmpty) 'productName': productName,
    if (vendorId != null) 'vendorId': vendorId,
    if (productId != null) 'productId': productId,
    if (serialNumber.isNotEmpty) 'serialNumber': serialNumber,
  };
}

/// 把 [DatagramAddress.toString] 的结果还原成地址。
DatagramAddress? _parseAddress(String text) {
  if (text.startsWith('[')) {
    final end = text.indexOf(']');
    if (end < 0 || end + 2 > text.length) return null;
    final port = int.tryParse(text.substring(end + 2));
    if (port == null) return null;
    return DatagramAddress.tryParse(text.substring(1, end), port);
  }
  final colon = text.lastIndexOf(':');
  if (colon <= 0) return null;
  final port = int.tryParse(text.substring(colon + 1));
  if (port == null) return null;
  return DatagramAddress.tryParse(text.substring(0, colon), port);
}

/// Fabric 凭据和设备列表的一份 JSON。
///
/// **里面有 Fabric 的根私钥**。拿到它就能控制全部已添加的设备。
class MatterDirectory {
  MatterDirectory({required this.fabric, List<MatterNodeRecord>? devices})
    : devices = devices ?? <MatterNodeRecord>[];

  factory MatterDirectory.create({
    int vendorId = 0xfff1,
    String label = 'matter',
  }) => MatterDirectory(
    fabric: MatterFabric.create(vendorId: vendorId, label: label),
  );

  /// 内容损坏时抛 [FormatException]。不能悄悄换一个新的 Fabric。
  factory MatterDirectory.decode(String content) {
    final Object? json;
    try {
      json = jsonDecode(content);
    } on FormatException catch (e) {
      throw FormatException('Matter data is not valid JSON: ${e.message}');
    }
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Matter data is not a JSON object');
    }
    final fabric = json['fabric'];
    if (fabric is! Map<String, dynamic>) {
      throw const FormatException('Matter data has no fabric');
    }
    final devices = json['devices'];
    return MatterDirectory(
      fabric: MatterFabric.fromJson(fabric),
      devices: [
        if (devices is List)
          for (final item in devices) ?MatterNodeRecord.fromJson(item),
      ],
    );
  }

  final MatterFabric fabric;
  final List<MatterNodeRecord> devices;

  MatterNodeRecord? find(int nodeId) {
    for (final device in devices) {
      if (device.nodeId == nodeId) return device;
    }
    return null;
  }

  String encode() => jsonEncode({
    'version': 1,
    'fabric': fabric.toJson(),
    'devices': [for (final device in devices) device.toJson()],
  });
}

/// Matter 数据的存放处：一份 JSON 文本。
abstract interface class MatterStorage {
  Future<String?> read();

  Future<void> write(String content);

  Future<void> delete();
}

/// 放在一个文件里。写的时候先写临时文件再改名。
class FileMatterStorage implements MatterStorage {
  FileMatterStorage(this.path);

  final String path;

  @override
  Future<String?> read() async {
    final file = File(path);
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> write(String content) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final temporary = File('$path.tmp');
    await temporary.writeAsString(content, flush: true);
    await temporary.rename(path);
  }

  @override
  Future<void> delete() async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}

/// 只在内存里（测试用）。
class MemoryMatterStorage implements MatterStorage {
  MemoryMatterStorage([this.content]);

  String? content;

  @override
  Future<String?> read() async => content;

  @override
  Future<void> write(String content) async => this.content = content;

  @override
  Future<void> delete() async => content = null;
}
