# matter_ui example

Commissions and controls Matter devices on the local network.

```sh
npm ci --prefix tool/virtual_device
node tool/virtual_device/device.mjs
cd packages/matter_ui/example && flutter run
```

The pairing code is printed by the virtual device. The QR button uses the camera; the add button takes a manual code.
