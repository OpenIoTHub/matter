/// Flutter screens for a Matter controller.
///
/// The protocol stays in `package:matter`. These widgets commission a device,
/// list the ones already saved, and draw a panel for each endpoint.
library;

export 'src/commissioning.dart';
export 'src/device_actions.dart';
export 'src/discover.dart';
export 'src/pages.dart';
export 'src/panels.dart' show matterEndpointPanel;
export 'src/text.dart';
export 'src/widgets.dart' show MatterOnOffPanel;
