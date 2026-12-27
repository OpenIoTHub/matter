## 2.1.0

- Complete Matter 1.0–1.5 `ClusterId` (141 clusters) and `DeviceTypeId` (89 device types) coverage.
- Add full device protocol controls: `IdentifyControl`, `ScenesControl`, `PowerSourceReadings`, `BooleanStateConfigurationControl`, `ColorHueSaturationControl`, `ThermostatUiControl`, `AmbientContextReadings`, `ModeBaseControl`, `ResourceMonitoringControl`, `AlarmControl`, `LaundryWasherControlsControl`, `LaundryDryerControlsControl`, `OvenCavityControl`, `ServiceAreaControl`, `ActionsControl`, `WaterHeaterControl`, `DeviceEnergyManagementControl`, `ElectricalGridControl`, `CommodityMeteringReadings`, `EnergyPreferenceControl`, `CommodityTariffReadings`, `MediaPlaybackControl`, `KeypadInputControl`, `MediaInputControl`, `AudioOutputControl`, `ChannelControl`, `TargetNavigatorControl`, `ApplicationBasicReadings`, `ContentLauncherControl`, `LowPowerControl`, `WakeOnLanReadings`, `CameraStreamControl`, `CameraPtzControl`, `ZoneManagementControl`, and `NetworkManagementReadings`.
- Extend existing controls with all 10 concentration sensors, DoorLock unbolt & door state, WindowCovering tilt, Fan airflow/rocking, Cabinet temperature levels, Microwave watts & add-more-time, Chime sounds, Meter amps/frequency/exported energy, and EVSE user max current.
- Add `list`, `inspect`, `invoke`, and `remove` commands to the `matter` CLI.

## 2.0.4

- Share a fabric and its devices with another controller. The file carries the shared root key, and the importer joins as its own controller.
- Add `example/main.dart`, so pub.dev can show the Example tab.

## 2.0.3

- Publish the `matter` command. Install it with `dart pub global activate matter`.

## 2.0.2

- Keep a renamed device name on the saved node record.

## 2.0.1

- Keep a renamed device name on the saved node record.

## 2.0.0

- Pure Dart Matter controller: commissioning, CASE sessions, cluster interaction, and local mDNS/UDP.
- Command-line client for discover, commission, on, off, and read.

## 1.0.3

- repository.

## 1.0.2

- Home page.

## 1.0.1

- Home page.

## 1.0.0

- Initial version.
