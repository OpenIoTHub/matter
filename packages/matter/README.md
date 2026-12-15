# matter

Pure Dart [Matter](https://csa-iot.org/all-solutions/matter/) controller. It commissions devices, keeps CASE sessions, and reads, writes, and invokes clusters. It does not depend on Flutter, so the same library runs in a command-line program.

```dart
import 'package:matter/matter.dart';

final fabric = MatterFabric.create();
final controller = MatterController(
  fabric: fabric,
  link: await LocalMatterLink.open(),
);
final added = await controller.commission(
  MatterPairingCode.parse('3497-011-2332'),
);
await added.node.invoke(2, ClusterId.onOff, 0x02); // Toggle
```

`MatterLink` is the seam for discovery and datagrams. `LocalMatterLink` uses this machine's mDNS browser and UDP sockets. A remote gateway implements the same interface.

```sh
dart run matter:matter discover
dart run matter:matter commission 3497-011-2332
dart run matter:matter on <node> <endpoint>
dart run matter:matter off <node> <endpoint>
dart run matter:matter read <node> <endpoint> <cluster> <attribute>
```

Credentials, including the fabric root key, are stored in `~/.config/matter/matter.json` unless you pass `--store`.

Flutter screens live in [`matter_ui`](https://pub.dev/packages/matter_ui).
