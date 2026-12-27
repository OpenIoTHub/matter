## 0.1.16

- Complete Matter 1.0–1.5 device UI panel coverage: Speaker, Smoke/CO Alarm, Pump, Switch/Doorbell, Vacuum (modes & service areas), Appliances (Dishwasher, Washer, Dryer, Oven, Cook Surface), Refrigerator/Cabinet, Microwave (cook time, power/watts, +30s), Energy/Solar/Battery/Water Heater, Media Players/Content Apps, Cameras/PTZ/Privacy, and Network Infrastructure/Thread Border Router.
- Add Hue & Saturation color controls to `MatterLightPanel`, Tilt slider to `MatterCoveringPanel`, dynamic `FanModeSequence` & filter monitoring to `MatterFanPanel`, interactive mode chips to `MatterModePanel`, sound picker to `MatterChimePanel`, Identify button on endpoint cards, and Battery display.
- Fix Contact Sensor inverted boolean state, Speaker routing (volume instead of chime), offline action button disabling, formatted Commodity Price display, and Meter Identity labels.
- Export all built-in device panel widgets from `package:matter_ui/matter_ui.dart`.

## 0.1.15

- Run standard Matter onboarding in the UI: parse the manual code or QR payload, match the discriminator, and commission over the local network.

## 0.1.14

- Show devices, discovery results, and controls on cards, with an empty state and a connection chip.
- Follow the device language. Norwegian `no`, Tagalog `tl`, and the legacy `in` and `iw` codes use their existing translations. Any other unmatched language uses English.

## 0.1.13

- Add Odia, Burmese, Amharic, Sinhala, and Khmer.

## 0.1.12

- Add Odia, Burmese, Amharic, Sinhala, and Khmer.

## 0.1.11

- Add Gujarati, Kannada, Malayalam, Punjabi, and Nepali. Punjabi uses Gurmukhi.

## 0.1.10

- Add Tamil, Telugu, Marathi, Filipino, and Swahili. Filipino also covers the `tl` language code.

## 0.1.9

- Add Finnish, Hungarian, Danish, Norwegian, and Hebrew. Hebrew uses right-to-left layout. Norwegian Bokmål also covers the `no` language code.

## 0.1.8

- Add Swedish, Czech, Romanian, Greek, and Malay.

## 0.1.7

- Add Bengali, Urdu, Persian, Thai, and Ukrainian. Urdu and Persian use right-to-left layout.

## 0.1.6

- Add Turkish, Dutch, Polish, Vietnamese, and Indonesian.

## 0.1.5

- Add Portuguese, Italian, Russian, Arabic, and Hindi. Arabic uses right-to-left layout.

## 0.1.4

- Add Spanish, French, German, Japanese, and Korean. They follow `MaterialApp.locale`.

## 0.1.3

- Follow the app locale. Chinese and English strings update when `MaterialApp.locale` changes.

## 0.1.2

- Rename a saved device, and delete it from the list even when it is offline.

## 0.1.1

- Discover Matter devices on the local network and commission a chosen one.

## 0.1.0

- Flutter screens for commissioning, device lists, and per-device-type controls.
- Example app that uses the local network link.
