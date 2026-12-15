# matter_ui

Flutter screens for the [`matter`](https://pub.dev/packages/matter) controller.

```dart
MatterHomePage(
  controller: controller,
  directory: directory,
  onDirectoryChanged: (directory) => storage.write(directory.encode()),
  text: MatterUiText.zh,
)
```

`matterEndpointPanel` picks a control panel from the endpoint's device type: lights, sensors, locks, coverings, thermostats, and the other types shipped with the virtual device. Unknown types fall back to a switch (when the On/Off cluster is present) and the raw attributes.

See `example/` for an app that uses `LocalMatterLink`.
