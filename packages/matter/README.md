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

## Install

Activate the command once. Dart prints a hint if `~/.pub-cache/bin` is not on your `PATH`.

```sh
dart pub global activate matter
```

Inside a project that depends on this package, `dart run matter:matter` runs the same program without a global install.

```sh
matter discover
matter commission 3497-011-2332
matter on <node> <endpoint>
matter off <node> <endpoint>
matter read <node> <endpoint> <cluster> <attribute>
```

Credentials, including the fabric root key, are stored in `~/.config/matter/matter.json` unless you pass `--store`.

A short program that discovers devices and commissions one is in [`example/main.dart`](example/main.dart).

Flutter screens live in [`matter_ui`](https://pub.dev/packages/matter_ui).
