# Matter Devices Controller

Discovers Matter devices on the local network, commissions them, and controls each endpoint.

Web is not a target: discovery and control need UDP and mDNS. Android, iOS, macOS, Linux, and Windows are included.

```sh
cd apps/matter_devices_controller
flutter run
```

Settings, from the app bar, choose the language, light or dark mode, and a theme color. The choice is stored on the device.

Pushing a tag `controller-v1.1.0` builds Android, iOS, macOS, Linux, and Windows archives and attaches them to a GitHub release. The Android package is signed with the debug key. The iOS archive is not signed.
