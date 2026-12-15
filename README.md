# Matter

Pure Dart controller for the [Matter](https://csa-iot.org/all-solutions/matter/) protocol, plus Flutter screens for commissioning and device control.

| Package | Role |
| --- | --- |
| [`packages/matter`](packages/matter) | Protocol only. No Flutter. The `matter` command installs with `dart pub global activate matter`. |
| [`packages/matter_ui`](packages/matter_ui) | Flutter screens and device panels. Includes an example app. |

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

The controller speaks Matter itself. `MatterLink` is the only seam for discovery and datagrams. `LocalMatterLink` uses the machine's own mDNS and UDP sockets. A remote gateway implements the same interface and is not part of this package.

## Layout

```
packages/matter/          pub package `matter`
packages/matter_ui/       pub package `matter_ui`
packages/matter_ui/example/
apps/matter_devices_controller/   local discovery and control app
tool/virtual_device/      matter.js device used by the end-to-end tests
```

## Develop

```sh
dart pub get
cd packages/matter && dart test
cd packages/matter_ui && flutter test
cd packages/matter_ui/example && flutter run
cd apps/matter_devices_controller && flutter run
```

End-to-end tests start the virtual device under `tool/virtual_device` (`npm ci` there first).

## Publish

GitHub Actions publishes to pub.dev with a tag:

- `v2.0.0` publishes `matter`
- `matter_ui-v0.1.0` publishes `matter_ui`
