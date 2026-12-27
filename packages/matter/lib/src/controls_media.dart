import 'package:matter/matter.dart';

Future<void> _readQuiet(
  MatterEndpointApi endpoint,
  int cluster,
  int attribute,
) async {
  if (!endpoint.hasCluster(cluster)) return;
  try {
    await endpoint.read(cluster, attribute);
  } catch (_) {}
}

/// Media Playback 簇（0x0506）：视频播放器与媒体应用播放控制。
abstract final class MediaPlaybackControl {
  static const int attributeCurrentState = 0x0000;
  static const int attributeDuration = 0x0002;
  static const int attributePlaybackSpeed = 0x0004;

  static const int commandPlay = 0x00;
  static const int commandPause = 0x01;
  static const int commandStop = 0x02;
  static const int commandStartOver = 0x03;
  static const int commandPrevious = 0x04;
  static const int commandNext = 0x05;
  static const int commandRewind = 0x06;
  static const int commandFastForward = 0x07;
  static const int commandSkipForward = 0x08;
  static const int commandSkipBackward = 0x09;

  static const int statePlaying = 0;
  static const int statePaused = 1;
  static const int stateNotPlaying = 2;
  static const int stateBuffering = 3;

  static int? state(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.mediaPlayback, attributeCurrentState);

  static Future<void> invoke(
    MatterEndpointApi endpoint,
    int command, {
    TlvElement? fields,
  }) async {
    await endpoint.invoke(ClusterId.mediaPlayback, command, fields: fields);
    await _readQuiet(endpoint, ClusterId.mediaPlayback, attributeCurrentState);
  }

  static Future<void> play(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandPlay);

  static Future<void> pause(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandPause);

  static Future<void> stop(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandStop);

  static Future<void> previous(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandPrevious);

  static Future<void> next(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandNext);

  static Future<void> startOver(MatterEndpointApi endpoint) =>
      invoke(endpoint, commandStartOver);

  static TlvElement skipFields(int milliseconds) => TlvElement.struct([
    TlvElement.uint(milliseconds.clamp(0, 0x7fffffff), tag: 0),
  ]);

  static Future<void> skipForward(
    MatterEndpointApi endpoint, {
    int milliseconds = 10000,
  }) => invoke(endpoint, commandSkipForward, fields: skipFields(milliseconds));

  static Future<void> skipBackward(
    MatterEndpointApi endpoint, {
    int milliseconds = 10000,
  }) => invoke(endpoint, commandSkipBackward, fields: skipFields(milliseconds));
}

/// Keypad Input 簇（0x0509）：遥控器按键（HDMI-CEC 键码）。
abstract final class KeypadInputControl {
  static const int commandSendKey = 0x00;

  static const int keySelect = 0x00;
  static const int keyUp = 0x01;
  static const int keyDown = 0x02;
  static const int keyLeft = 0x03;
  static const int keyRight = 0x04;
  static const int keyRootMenu = 0x09;
  static const int keyExit = 0x0d;
  static const int keyChannelUp = 0x30;
  static const int keyChannelDown = 0x31;
  static const int keyVolumeUp = 0x41;
  static const int keyVolumeDown = 0x42;
  static const int keyMute = 0x43;

  static TlvElement sendKeyFields(int keyCode) =>
      TlvElement.struct([TlvElement.uint(keyCode, tag: 0)]);

  static Future<void> sendKey(MatterEndpointApi endpoint, int keyCode) =>
      endpoint.invoke(
        ClusterId.keypadInput,
        commandSendKey,
        fields: sendKeyFields(keyCode),
      );
}

/// Media Input 簇（0x0507）：信号源切换（HDMI 等）。
abstract final class MediaInputControl {
  static const int attributeInputList = 0x0000;
  static const int attributeCurrentInput = 0x0001;

  static const int commandSelectInput = 0x00;

  static int? currentInput(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.mediaInput, attributeCurrentInput);

  static List<(int, String)> inputs(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.mediaInput,
      attributeInputList,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    final result = <(int, String)>[];
    for (final item in element.children) {
      if (item.type != TlvType.struct) continue;
      final index = item[0]?.asIntOrNull;
      if (index == null) continue;
      final rawName = item[2]?.value;
      final name = rawName is String && rawName.isNotEmpty
          ? rawName
          : '#$index';
      result.add((index, name));
    }
    return result;
  }

  static TlvElement selectInputFields(int index) =>
      TlvElement.struct([TlvElement.uint(index, tag: 0)]);

  static Future<void> selectInput(MatterEndpointApi endpoint, int index) async {
    await endpoint.invoke(
      ClusterId.mediaInput,
      commandSelectInput,
      fields: selectInputFields(index),
    );
    await _readQuiet(endpoint, ClusterId.mediaInput, attributeCurrentInput);
  }
}

/// Audio Output 簇（0x050B）：音频输出切换。
abstract final class AudioOutputControl {
  static const int attributeOutputList = 0x0000;
  static const int attributeCurrentOutput = 0x0001;

  static const int commandSelectOutput = 0x00;

  static int? currentOutput(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.audioOutput, attributeCurrentOutput);

  static List<(int, String)> outputs(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.audioOutput,
      attributeOutputList,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    final result = <(int, String)>[];
    for (final item in element.children) {
      if (item.type != TlvType.struct) continue;
      final index = item[0]?.asIntOrNull;
      if (index == null) continue;
      final rawName = item[2]?.value;
      final name = rawName is String && rawName.isNotEmpty
          ? rawName
          : '#$index';
      result.add((index, name));
    }
    return result;
  }

  static TlvElement selectOutputFields(int index) =>
      TlvElement.struct([TlvElement.uint(index, tag: 0)]);

  static Future<void> selectOutput(
    MatterEndpointApi endpoint,
    int index,
  ) async {
    await endpoint.invoke(
      ClusterId.audioOutput,
      commandSelectOutput,
      fields: selectOutputFields(index),
    );
    await _readQuiet(endpoint, ClusterId.audioOutput, attributeCurrentOutput);
  }
}

/// Channel 簇（0x0504）：电视频道切换。
abstract final class ChannelControl {
  static const int attributeChannelList = 0x0000;
  static const int attributeCurrentChannel = 0x0002;

  static const int commandChangeChannel = 0x00;
  static const int commandChangeChannelByNumber = 0x02;
  static const int commandSkipChannel = 0x03;

  static String? currentChannelName(MatterEndpointApi endpoint) {
    final struct = endpoint.attribute(
      ClusterId.channel,
      attributeCurrentChannel,
    );
    if (struct == null || struct.type != TlvType.struct) return null;
    final name = struct[2]?.value;
    if (name is String && name.isNotEmpty) return name;
    final callSign = struct[3]?.value;
    if (callSign is String && callSign.isNotEmpty) return callSign;
    final major = struct[0]?.asIntOrNull;
    final minor = struct[1]?.asIntOrNull;
    if (major != null) {
      return minor == null || minor == 0 ? '$major' : '$major.$minor';
    }
    return null;
  }

  static TlvElement changeChannelFields(String match) =>
      TlvElement.struct([TlvElement.string(match, tag: 0)]);

  static Future<void> changeChannel(
    MatterEndpointApi endpoint,
    String match,
  ) async {
    await endpoint.invoke(
      ClusterId.channel,
      commandChangeChannel,
      fields: changeChannelFields(match),
    );
    await _readQuiet(endpoint, ClusterId.channel, attributeCurrentChannel);
  }

  static TlvElement skipChannelFields(int count) =>
      TlvElement.struct([TlvElement.sint(count, tag: 0)]);

  static Future<void> skipChannel(MatterEndpointApi endpoint, int count) async {
    await endpoint.invoke(
      ClusterId.channel,
      commandSkipChannel,
      fields: skipChannelFields(count),
    );
    await _readQuiet(endpoint, ClusterId.channel, attributeCurrentChannel);
  }
}

/// Target Navigator 簇（0x0505）：应用或页面导航目标。
abstract final class TargetNavigatorControl {
  static const int attributeTargetList = 0x0000;
  static const int attributeCurrentTarget = 0x0001;

  static const int commandNavigateTarget = 0x00;

  static int? currentTarget(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.targetNavigator, attributeCurrentTarget);

  static List<(int, String)> targets(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.targetNavigator,
      attributeTargetList,
    );
    if (element == null ||
        (element.type != TlvType.array && element.type != TlvType.list)) {
      return const [];
    }
    final result = <(int, String)>[];
    for (final item in element.children) {
      if (item.type != TlvType.struct) continue;
      final id = item[0]?.asIntOrNull;
      if (id == null) continue;
      final rawName = item[1]?.value;
      final name = rawName is String && rawName.isNotEmpty ? rawName : '#$id';
      result.add((id, name));
    }
    return result;
  }

  static TlvElement navigateFields(int target) =>
      TlvElement.struct([TlvElement.uint(target, tag: 0)]);

  static Future<void> navigateTarget(
    MatterEndpointApi endpoint,
    int target,
  ) async {
    await endpoint.invoke(
      ClusterId.targetNavigator,
      commandNavigateTarget,
      fields: navigateFields(target),
    );
    await _readQuiet(
      endpoint,
      ClusterId.targetNavigator,
      attributeCurrentTarget,
    );
  }
}

/// Application Basic 簇（0x050D）：内容应用基本信息与状态。
abstract final class ApplicationBasicReadings {
  static const int attributeVendorName = 0x0000;
  static const int attributeApplicationName = 0x0002;
  static const int attributeStatus = 0x0005;
  static const int attributeApplicationVersion = 0x0006;

  static const int statusStopped = 0;
  static const int statusActiveVisibleFocus = 1;
  static const int statusActiveHidden = 2;
  static const int statusActiveVisibleNotFocus = 3;

  static String? applicationName(MatterEndpointApi endpoint) => endpoint
      .stringAttribute(ClusterId.applicationBasic, attributeApplicationName);

  static String? version(MatterEndpointApi endpoint) => endpoint
      .stringAttribute(ClusterId.applicationBasic, attributeApplicationVersion);

  static int? status(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.applicationBasic, attributeStatus);
}

/// Content Launcher 簇（0x050A）：投屏链接播放。
abstract final class ContentLauncherControl {
  static const int commandLaunchUrl = 0x01;

  static TlvElement launchUrlFields(String url, {String? displayString}) =>
      TlvElement.struct([
        TlvElement.string(url, tag: 0),
        if (displayString != null && displayString.isNotEmpty)
          TlvElement.string(displayString, tag: 1),
      ]);

  static Future<void> launchUrl(
    MatterEndpointApi endpoint,
    String url, {
    String? displayString,
  }) => endpoint.invoke(
    ClusterId.contentLauncher,
    commandLaunchUrl,
    fields: launchUrlFields(url, displayString: displayString),
  );
}

/// Low Power 簇（0x0508）：休眠。
abstract final class LowPowerControl {
  static const int commandSleep = 0x00;

  static Future<void> sleep(MatterEndpointApi endpoint) =>
      endpoint.invoke(ClusterId.lowPower, commandSleep);
}

/// Wake on LAN 簇（0x0503）：网络唤醒 MAC 地址。
abstract final class WakeOnLanReadings {
  static const int attributeMacAddress = 0x0000;

  static String? macAddress(MatterEndpointApi endpoint) =>
      endpoint.stringAttribute(ClusterId.wakeOnLan, attributeMacAddress);
}
