import 'dart:convert';
import 'dart:typed_data';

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

/// Camera AV Stream Management 簇（0x0551）：摄像头隐私模式、夜视、HDR、音频和画面翻转。
abstract final class CameraStreamControl {
  static const int attributeHdrModeEnabled = 0x000d;
  static const int attributeSoftRecordingPrivacy = 0x0013;
  static const int attributeSoftLivestreamPrivacy = 0x0014;
  static const int attributeHardPrivacyModeOn = 0x0015;
  static const int attributeNightVision = 0x0016;
  static const int attributeSpeakerMuted = 0x0019;
  static const int attributeSpeakerVolumeLevel = 0x001a;
  static const int attributeSpeakerMaxLevel = 0x001b;
  static const int attributeSpeakerMinLevel = 0x001c;
  static const int attributeMicrophoneMuted = 0x001d;
  static const int attributeMicrophoneVolumeLevel = 0x001e;
  static const int attributeMicrophoneMaxLevel = 0x001f;
  static const int attributeMicrophoneMinLevel = 0x0020;
  static const int attributeImageFlipHorizontal = 0x0023;
  static const int attributeImageFlipVertical = 0x0024;
  static const int attributeStatusLightEnabled = 0x0027;

  static const int featureAudio = 0x0001;
  static const int featureVideo = 0x0002;
  static const int featureSnapshot = 0x0004;
  static const int featurePrivacy = 0x0008;
  static const int featureSpeaker = 0x0010;
  static const int featureImageControl = 0x0020;
  static const int featureHdr = 0x0200;
  static const int featureNightVision = 0x0400;

  static const int triStateOff = 0;
  static const int triStateOn = 1;
  static const int triStateAuto = 2;

  static bool supports(MatterEndpointApi endpoint, int feature) {
    final features = endpoint.intAttribute(
      ClusterId.cameraAvStreamManagement,
      GlobalAttribute.featureMap,
    );
    return features != null && features & feature != 0;
  }

  static bool? hdrModeEnabled(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeHdrModeEnabled,
      );

  static bool? softRecordingPrivacy(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeSoftRecordingPrivacy,
      );

  static bool? softLivestreamPrivacy(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeSoftLivestreamPrivacy,
      );

  static bool? hardPrivacyOn(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeHardPrivacyModeOn,
      );

  static int? nightVision(MatterEndpointApi endpoint) => endpoint.intAttribute(
    ClusterId.cameraAvStreamManagement,
    attributeNightVision,
  );

  static bool? speakerMuted(MatterEndpointApi endpoint) => endpoint
      .boolAttribute(ClusterId.cameraAvStreamManagement, attributeSpeakerMuted);

  static int? speakerVolume(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeSpeakerVolumeLevel,
      );

  static (int, int) speakerVolumeRange(MatterEndpointApi endpoint) {
    final min =
        endpoint.intAttribute(
          ClusterId.cameraAvStreamManagement,
          attributeSpeakerMinLevel,
        ) ??
        1;
    final max =
        endpoint.intAttribute(
          ClusterId.cameraAvStreamManagement,
          attributeSpeakerMaxLevel,
        ) ??
        254;
    return max > min ? (min, max) : (1, 254);
  }

  static bool? microphoneMuted(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeMicrophoneMuted,
      );

  static int? microphoneVolume(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeMicrophoneVolumeLevel,
      );

  static (int, int) microphoneVolumeRange(MatterEndpointApi endpoint) {
    final min =
        endpoint.intAttribute(
          ClusterId.cameraAvStreamManagement,
          attributeMicrophoneMinLevel,
        ) ??
        1;
    final max =
        endpoint.intAttribute(
          ClusterId.cameraAvStreamManagement,
          attributeMicrophoneMaxLevel,
        ) ??
        254;
    return max > min ? (min, max) : (1, 254);
  }

  static bool? imageFlipHorizontal(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeImageFlipHorizontal,
      );

  static bool? imageFlipVertical(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeImageFlipVertical,
      );

  static bool? statusLightEnabled(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.cameraAvStreamManagement,
        attributeStatusLightEnabled,
      );

  static Future<void> _write(
    MatterEndpointApi endpoint,
    int attribute,
    TlvElement value,
  ) async {
    await endpoint.write(ClusterId.cameraAvStreamManagement, attribute, value);
    await endpoint.read(ClusterId.cameraAvStreamManagement, attribute);
  }

  static Future<void> setHdrMode(MatterEndpointApi endpoint, bool enabled) =>
      _write(endpoint, attributeHdrModeEnabled, TlvElement.boolean(enabled));

  static Future<void> setSoftRecordingPrivacy(
    MatterEndpointApi endpoint,
    bool enabled,
  ) => _write(
    endpoint,
    attributeSoftRecordingPrivacy,
    TlvElement.boolean(enabled),
  );

  static Future<void> setSoftLivestreamPrivacy(
    MatterEndpointApi endpoint,
    bool enabled,
  ) => _write(
    endpoint,
    attributeSoftLivestreamPrivacy,
    TlvElement.boolean(enabled),
  );

  static Future<void> setNightVision(MatterEndpointApi endpoint, int mode) =>
      _write(endpoint, attributeNightVision, TlvElement.uint(mode));

  static Future<void> setSpeakerMuted(MatterEndpointApi endpoint, bool muted) =>
      _write(endpoint, attributeSpeakerMuted, TlvElement.boolean(muted));

  static Future<void> setSpeakerVolume(MatterEndpointApi endpoint, int level) {
    final (min, max) = speakerVolumeRange(endpoint);
    return _write(
      endpoint,
      attributeSpeakerVolumeLevel,
      TlvElement.uint(level.clamp(min, max)),
    );
  }

  static Future<void> setMicrophoneMuted(
    MatterEndpointApi endpoint,
    bool muted,
  ) => _write(endpoint, attributeMicrophoneMuted, TlvElement.boolean(muted));

  static Future<void> setMicrophoneVolume(
    MatterEndpointApi endpoint,
    int level,
  ) {
    final (min, max) = microphoneVolumeRange(endpoint);
    return _write(
      endpoint,
      attributeMicrophoneVolumeLevel,
      TlvElement.uint(level.clamp(min, max)),
    );
  }

  static Future<void> setImageFlipHorizontal(
    MatterEndpointApi endpoint,
    bool flipped,
  ) => _write(
    endpoint,
    attributeImageFlipHorizontal,
    TlvElement.boolean(flipped),
  );

  static Future<void> setImageFlipVertical(
    MatterEndpointApi endpoint,
    bool flipped,
  ) =>
      _write(endpoint, attributeImageFlipVertical, TlvElement.boolean(flipped));

  static Future<void> setStatusLightEnabled(
    MatterEndpointApi endpoint,
    bool enabled,
  ) => _write(
    endpoint,
    attributeStatusLightEnabled,
    TlvElement.boolean(enabled),
  );
}

/// Camera AV Settings User Level Management 簇（0x0552）：云台（Pan / Tilt / Zoom）与预置位。
abstract final class CameraPtzControl {
  static const int attributeMptzPosition = 0x0000;
  static const int attributeMptzPresets = 0x0002;
  static const int attributeZoomMax = 0x0004;
  static const int attributeTiltMin = 0x0005;
  static const int attributeTiltMax = 0x0006;
  static const int attributePanMin = 0x0007;
  static const int attributePanMax = 0x0008;

  static const int commandMptzSetPosition = 0x00;
  static const int commandMptzRelativeMove = 0x01;
  static const int commandMptzMoveToPreset = 0x02;

  static const int featureMechanicalPan = 0x02;
  static const int featureMechanicalTilt = 0x04;
  static const int featureMechanicalZoom = 0x08;
  static const int featureMechanicalPresets = 0x10;

  static bool supports(MatterEndpointApi endpoint, int feature) {
    final features = endpoint.intAttribute(
      ClusterId.cameraAvSettingsUserLevelManagement,
      GlobalAttribute.featureMap,
    );
    return features != null && features & feature != 0;
  }

  static ({int? pan, int? tilt, int? zoom}) position(
    MatterEndpointApi endpoint,
  ) {
    final struct = endpoint.attribute(
      ClusterId.cameraAvSettingsUserLevelManagement,
      attributeMptzPosition,
    );
    if (struct == null || struct.type != TlvType.struct) {
      return (pan: null, tilt: null, zoom: null);
    }
    return (
      pan: struct[0]?.asIntOrNull,
      tilt: struct[1]?.asIntOrNull,
      zoom: struct[2]?.asIntOrNull,
    );
  }

  static (int, int) panRange(MatterEndpointApi endpoint) {
    final min =
        endpoint.intAttribute(
          ClusterId.cameraAvSettingsUserLevelManagement,
          attributePanMin,
        ) ??
        -180;
    final max =
        endpoint.intAttribute(
          ClusterId.cameraAvSettingsUserLevelManagement,
          attributePanMax,
        ) ??
        180;
    return max > min ? (min, max) : (-180, 180);
  }

  static (int, int) tiltRange(MatterEndpointApi endpoint) {
    final min =
        endpoint.intAttribute(
          ClusterId.cameraAvSettingsUserLevelManagement,
          attributeTiltMin,
        ) ??
        -90;
    final max =
        endpoint.intAttribute(
          ClusterId.cameraAvSettingsUserLevelManagement,
          attributeTiltMax,
        ) ??
        90;
    return max > min ? (min, max) : (-90, 90);
  }

  static int zoomMax(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.cameraAvSettingsUserLevelManagement,
        attributeZoomMax,
      ) ??
      100;

  static List<(int, String)> presets(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.cameraAvSettingsUserLevelManagement,
      attributeMptzPresets,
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

  static TlvElement setPositionFields({int? pan, int? tilt, int? zoom}) =>
      TlvElement.struct([
        if (pan != null) TlvElement.sint(pan, tag: 0),
        if (tilt != null) TlvElement.sint(tilt, tag: 1),
        if (zoom != null) TlvElement.uint(zoom.clamp(1, 100), tag: 2),
      ]);

  static Future<void> setPosition(
    MatterEndpointApi endpoint, {
    int? pan,
    int? tilt,
    int? zoom,
  }) async {
    await endpoint.invoke(
      ClusterId.cameraAvSettingsUserLevelManagement,
      commandMptzSetPosition,
      fields: setPositionFields(pan: pan, tilt: tilt, zoom: zoom),
    );
    await _readQuiet(
      endpoint,
      ClusterId.cameraAvSettingsUserLevelManagement,
      attributeMptzPosition,
    );
  }

  static TlvElement moveToPresetFields(int presetId) =>
      TlvElement.struct([TlvElement.uint(presetId, tag: 0)]);

  static Future<void> moveToPreset(
    MatterEndpointApi endpoint,
    int presetId,
  ) async {
    await endpoint.invoke(
      ClusterId.cameraAvSettingsUserLevelManagement,
      commandMptzMoveToPreset,
      fields: moveToPresetFields(presetId),
    );
    await _readQuiet(
      endpoint,
      ClusterId.cameraAvSettingsUserLevelManagement,
      attributeMptzPosition,
    );
  }
}

/// Wi-Fi Network Management（0x0451）与 Thread Border Router Management（0x0452）只读状态。
abstract final class NetworkManagementReadings {
  static const int attributeWifiSsid = 0x0000;
  static const int attributeBorderRouterName = 0x0000;
  static const int attributeThreadVersion = 0x0002;
  static const int attributeInterfaceEnabled = 0x0003;

  static String? wifiSsid(MatterEndpointApi endpoint) {
    final element = endpoint.attribute(
      ClusterId.wifiNetworkManagement,
      attributeWifiSsid,
    );
    if (element == null || element.isNull) return null;
    if (element.value is String) return element.value as String;
    if (element.value is Uint8List) {
      return utf8.decode(element.value as Uint8List, allowMalformed: true);
    }
    return null;
  }

  static String? borderRouterName(MatterEndpointApi endpoint) =>
      endpoint.stringAttribute(
        ClusterId.threadBorderRouterManagement,
        attributeBorderRouterName,
      );

  static int? threadVersion(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.threadBorderRouterManagement,
        attributeThreadVersion,
      );

  static bool? threadInterfaceEnabled(MatterEndpointApi endpoint) =>
      endpoint.boolAttribute(
        ClusterId.threadBorderRouterManagement,
        attributeInterfaceEnabled,
      );
}

/// Zone Management 簇（0x0550）：摄像头侦测灵敏度。
abstract final class ZoneManagementControl {
  static const int attributeSensitivityMax = 0x0004;
  static const int attributeSensitivity = 0x0005;

  static int? sensitivity(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(ClusterId.zoneManagement, attributeSensitivity);

  static int sensitivityMax(MatterEndpointApi endpoint) =>
      endpoint.intAttribute(
        ClusterId.zoneManagement,
        attributeSensitivityMax,
      ) ??
      10;

  static Future<void> setSensitivity(
    MatterEndpointApi endpoint,
    int level,
  ) async {
    final max = sensitivityMax(endpoint);
    await endpoint.write(
      ClusterId.zoneManagement,
      attributeSensitivity,
      TlvElement.uint(level.clamp(1, max)),
    );
    await endpoint.read(ClusterId.zoneManagement, attributeSensitivity);
  }
}
