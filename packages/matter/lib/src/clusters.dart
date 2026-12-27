/// 常用簇、设备类型与全局属性的编号（Matter Application Cluster / Device Library Specification）。
///
/// 协议栈自己只用到配网相关的几个；其余的给应用里的设备插件用，省得各处写魔数。
/// 这里只有编号和名字，不含任何设备的控制逻辑。
library;

/// 簇 id（覆盖 Matter 1.0 – 1.5 规范定义的全部标准簇）。
abstract final class ClusterId {
  static const int identify = 0x0003;
  static const int groups = 0x0004;
  static const int onOff = 0x0006;
  static const int levelControl = 0x0008;
  static const int descriptor = 0x001d;
  static const int binding = 0x001e;
  static const int accessControl = 0x001f;
  static const int actions = 0x0025;
  static const int basicInformation = 0x0028;
  static const int otaSoftwareUpdateProvider = 0x0029;
  static const int otaSoftwareUpdateRequestor = 0x002a;
  static const int localizationConfiguration = 0x002b;
  static const int timeFormatLocalization = 0x002c;
  static const int unitLocalization = 0x002d;
  static const int powerSourceConfiguration = 0x002e;
  static const int powerSource = 0x002f;
  static const int generalCommissioning = 0x0030;
  static const int networkCommissioning = 0x0031;
  static const int diagnosticLogs = 0x0032;
  static const int generalDiagnostics = 0x0033;
  static const int softwareDiagnostics = 0x0034;
  static const int threadNetworkDiagnostics = 0x0035;
  static const int wifiNetworkDiagnostics = 0x0036;
  static const int ethernetNetworkDiagnostics = 0x0037;
  static const int timeSynchronization = 0x0038;
  static const int bridgedDeviceBasicInformation = 0x0039;
  static const int switchCluster = 0x003b;
  static const int administratorCommissioning = 0x003c;
  static const int operationalCredentials = 0x003e;
  static const int groupKeyManagement = 0x003f;
  static const int fixedLabel = 0x0040;
  static const int userLabel = 0x0041;
  static const int booleanState = 0x0045;
  static const int icdManagement = 0x0046;
  static const int ovenCavityOperationalState = 0x0048;
  static const int ovenMode = 0x0049;
  static const int laundryDryerControls = 0x004a;
  static const int modeSelect = 0x0050;
  static const int laundryWasherMode = 0x0051;
  static const int refrigeratorAndTemperatureControlledCabinetMode = 0x0052;
  static const int laundryWasherControls = 0x0053;
  static const int rvcRunMode = 0x0054;
  static const int rvcCleanMode = 0x0055;
  static const int temperatureControl = 0x0056;
  static const int refrigeratorAlarm = 0x0057;
  static const int dishwasherMode = 0x0059;
  static const int airQuality = 0x005b;
  static const int smokeCoAlarm = 0x005c;
  static const int dishwasherAlarm = 0x005d;
  static const int microwaveOvenMode = 0x005e;
  static const int microwaveOvenControl = 0x005f;
  static const int operationalState = 0x0060;
  static const int rvcOperationalState = 0x0061;
  static const int scenesManagement = 0x0062;
  static const int temperatureAlarm = 0x0064;
  static const int groupcast = 0x0065;
  static const int hepaFilterMonitoring = 0x0071;
  static const int activatedCarbonFilterMonitoring = 0x0072;
  static const int waterTankLevelMonitoring = 0x0079;
  static const int booleanStateConfiguration = 0x0080;
  static const int valveConfigurationAndControl = 0x0081;
  static const int electricalPowerMeasurement = 0x0090;
  static const int electricalEnergyMeasurement = 0x0091;
  static const int waterHeaterManagement = 0x0094;
  static const int commodityPrice = 0x0095;
  static const int messages = 0x0097;
  static const int deviceEnergyManagement = 0x0098;
  static const int energyEvse = 0x0099;
  static const int energyPreference = 0x009b;
  static const int powerTopology = 0x009c;
  static const int energyEvseMode = 0x009d;
  static const int waterHeaterMode = 0x009e;
  static const int deviceEnergyManagementMode = 0x009f;
  static const int electricalGridConditions = 0x00a0;
  static const int doorLock = 0x0101;
  static const int windowCovering = 0x0102;
  static const int closureControl = 0x0104;
  static const int closureDimension = 0x0105;
  static const int serviceArea = 0x0150;
  static const int pumpConfigurationAndControl = 0x0200;
  static const int thermostat = 0x0201;
  static const int fanControl = 0x0202;
  static const int thermostatUserInterfaceConfiguration = 0x0204;
  static const int colorControl = 0x0300;
  static const int illuminanceMeasurement = 0x0400;
  static const int temperatureMeasurement = 0x0402;
  static const int pressureMeasurement = 0x0403;
  static const int flowMeasurement = 0x0404;
  static const int relativeHumidityMeasurement = 0x0405;
  static const int occupancySensing = 0x0406;
  static const int carbonMonoxideConcentration = 0x040c;
  static const int carbonDioxideConcentration = 0x040d;
  static const int nitrogenDioxideConcentration = 0x0413;
  static const int ozoneConcentration = 0x0415;
  static const int pm25Concentration = 0x042a;
  static const int formaldehydeConcentration = 0x042b;
  static const int pm1Concentration = 0x042c;
  static const int pm10Concentration = 0x042d;
  static const int totalVolatileOrganicCompoundsConcentration = 0x042e;
  static const int radonConcentration = 0x042f;
  static const int soilMeasurement = 0x0430;
  static const int ambientContextSensing = 0x0431;
  static const int wifiNetworkManagement = 0x0451;
  static const int threadBorderRouterManagement = 0x0452;
  static const int threadNetworkDirectory = 0x0453;
  static const int wakeOnLan = 0x0503;
  static const int channel = 0x0504;
  static const int targetNavigator = 0x0505;
  static const int mediaPlayback = 0x0506;
  static const int mediaInput = 0x0507;
  static const int lowPower = 0x0508;
  static const int keypadInput = 0x0509;
  static const int contentLauncher = 0x050a;
  static const int audioOutput = 0x050b;
  static const int applicationLauncher = 0x050c;
  static const int applicationBasic = 0x050d;
  static const int accountLogin = 0x050e;
  static const int contentControl = 0x050f;
  static const int contentAppObserver = 0x0510;
  static const int zoneManagement = 0x0550;
  static const int cameraAvStreamManagement = 0x0551;
  static const int cameraAvSettingsUserLevelManagement = 0x0552;
  static const int webRtcTransportProvider = 0x0553;
  static const int webRtcTransportRequestor = 0x0554;
  static const int pushAvStreamTransport = 0x0555;
  static const int chime = 0x0556;
  static const int commodityTariff = 0x0700;
  static const int ecosystemInformation = 0x0750;
  static const int commissionerControl = 0x0751;
  static const int jointFabricDatastore = 0x0752;
  static const int jointFabricAdministrator = 0x0753;
  static const int tlsCertificateManagement = 0x0801;
  static const int tlsClientManagement = 0x0802;
  static const int meterIdentification = 0x0b06;
  static const int commodityMetering = 0x0b07;

  /// 簇的英文名；不认识的返回 null。
  static String? name(int id) => _clusterNames[id];
}

const Map<int, String> _clusterNames = <int, String>{
  ClusterId.identify: 'Identify',
  ClusterId.groups: 'Groups',
  ClusterId.onOff: 'On/Off',
  ClusterId.levelControl: 'Level Control',
  ClusterId.descriptor: 'Descriptor',
  ClusterId.binding: 'Binding',
  ClusterId.accessControl: 'Access Control',
  ClusterId.actions: 'Actions',
  ClusterId.basicInformation: 'Basic Information',
  ClusterId.otaSoftwareUpdateProvider: 'OTA Software Update Provider',
  ClusterId.otaSoftwareUpdateRequestor: 'OTA Software Update Requestor',
  ClusterId.localizationConfiguration: 'Localization Configuration',
  ClusterId.timeFormatLocalization: 'Time Format Localization',
  ClusterId.unitLocalization: 'Unit Localization',
  ClusterId.powerSourceConfiguration: 'Power Source Configuration',
  ClusterId.powerSource: 'Power Source',
  ClusterId.generalCommissioning: 'General Commissioning',
  ClusterId.networkCommissioning: 'Network Commissioning',
  ClusterId.diagnosticLogs: 'Diagnostic Logs',
  ClusterId.generalDiagnostics: 'General Diagnostics',
  ClusterId.softwareDiagnostics: 'Software Diagnostics',
  ClusterId.threadNetworkDiagnostics: 'Thread Network Diagnostics',
  ClusterId.wifiNetworkDiagnostics: 'Wi-Fi Network Diagnostics',
  ClusterId.ethernetNetworkDiagnostics: 'Ethernet Network Diagnostics',
  ClusterId.timeSynchronization: 'Time Synchronization',
  ClusterId.bridgedDeviceBasicInformation: 'Bridged Device Basic Information',
  ClusterId.switchCluster: 'Switch',
  ClusterId.administratorCommissioning: 'Administrator Commissioning',
  ClusterId.operationalCredentials: 'Operational Credentials',
  ClusterId.groupKeyManagement: 'Group Key Management',
  ClusterId.fixedLabel: 'Fixed Label',
  ClusterId.userLabel: 'User Label',
  ClusterId.booleanState: 'Boolean State',
  ClusterId.icdManagement: 'ICD Management',
  ClusterId.ovenCavityOperationalState: 'Oven Cavity Operational State',
  ClusterId.ovenMode: 'Oven Mode',
  ClusterId.laundryDryerControls: 'Laundry Dryer Controls',
  ClusterId.modeSelect: 'Mode Select',
  ClusterId.laundryWasherMode: 'Laundry Washer Mode',
  ClusterId.refrigeratorAndTemperatureControlledCabinetMode:
      'Refrigerator & Cabinet Mode',
  ClusterId.laundryWasherControls: 'Laundry Washer Controls',
  ClusterId.rvcRunMode: 'RVC Run Mode',
  ClusterId.rvcCleanMode: 'RVC Clean Mode',
  ClusterId.temperatureControl: 'Temperature Control',
  ClusterId.refrigeratorAlarm: 'Refrigerator Alarm',
  ClusterId.dishwasherMode: 'Dishwasher Mode',
  ClusterId.airQuality: 'Air Quality',
  ClusterId.smokeCoAlarm: 'Smoke CO Alarm',
  ClusterId.dishwasherAlarm: 'Dishwasher Alarm',
  ClusterId.microwaveOvenMode: 'Microwave Oven Mode',
  ClusterId.microwaveOvenControl: 'Microwave Oven Control',
  ClusterId.operationalState: 'Operational State',
  ClusterId.rvcOperationalState: 'RVC Operational State',
  ClusterId.scenesManagement: 'Scenes Management',
  ClusterId.temperatureAlarm: 'Temperature Alarm',
  ClusterId.groupcast: 'Groupcast',
  ClusterId.hepaFilterMonitoring: 'HEPA Filter Monitoring',
  ClusterId.activatedCarbonFilterMonitoring:
      'Activated Carbon Filter Monitoring',
  ClusterId.waterTankLevelMonitoring: 'Water Tank Level Monitoring',
  ClusterId.booleanStateConfiguration: 'Boolean State Configuration',
  ClusterId.valveConfigurationAndControl: 'Valve Configuration and Control',
  ClusterId.electricalPowerMeasurement: 'Electrical Power Measurement',
  ClusterId.electricalEnergyMeasurement: 'Electrical Energy Measurement',
  ClusterId.waterHeaterManagement: 'Water Heater Management',
  ClusterId.commodityPrice: 'Commodity Price',
  ClusterId.messages: 'Messages',
  ClusterId.deviceEnergyManagement: 'Device Energy Management',
  ClusterId.energyEvse: 'Energy EVSE',
  ClusterId.energyPreference: 'Energy Preference',
  ClusterId.powerTopology: 'Power Topology',
  ClusterId.energyEvseMode: 'Energy EVSE Mode',
  ClusterId.waterHeaterMode: 'Water Heater Mode',
  ClusterId.deviceEnergyManagementMode: 'Device Energy Management Mode',
  ClusterId.electricalGridConditions: 'Electrical Grid Conditions',
  ClusterId.doorLock: 'Door Lock',
  ClusterId.windowCovering: 'Window Covering',
  ClusterId.closureControl: 'Closure Control',
  ClusterId.closureDimension: 'Closure Dimension',
  ClusterId.serviceArea: 'Service Area',
  ClusterId.pumpConfigurationAndControl: 'Pump Configuration and Control',
  ClusterId.thermostat: 'Thermostat',
  ClusterId.fanControl: 'Fan Control',
  ClusterId.thermostatUserInterfaceConfiguration:
      'Thermostat User Interface Configuration',
  ClusterId.colorControl: 'Color Control',
  ClusterId.illuminanceMeasurement: 'Illuminance Measurement',
  ClusterId.temperatureMeasurement: 'Temperature Measurement',
  ClusterId.pressureMeasurement: 'Pressure Measurement',
  ClusterId.flowMeasurement: 'Flow Measurement',
  ClusterId.relativeHumidityMeasurement: 'Relative Humidity Measurement',
  ClusterId.occupancySensing: 'Occupancy Sensing',
  ClusterId.carbonMonoxideConcentration: 'Carbon Monoxide Concentration',
  ClusterId.carbonDioxideConcentration: 'Carbon Dioxide Concentration',
  ClusterId.nitrogenDioxideConcentration: 'Nitrogen Dioxide Concentration',
  ClusterId.ozoneConcentration: 'Ozone Concentration',
  ClusterId.pm25Concentration: 'PM2.5 Concentration',
  ClusterId.formaldehydeConcentration: 'Formaldehyde Concentration',
  ClusterId.pm1Concentration: 'PM1 Concentration',
  ClusterId.pm10Concentration: 'PM10 Concentration',
  ClusterId.totalVolatileOrganicCompoundsConcentration: 'TVOC Concentration',
  ClusterId.radonConcentration: 'Radon Concentration',
  ClusterId.soilMeasurement: 'Soil Measurement',
  ClusterId.ambientContextSensing: 'Ambient Context Sensing',
  ClusterId.wifiNetworkManagement: 'Wi-Fi Network Management',
  ClusterId.threadBorderRouterManagement: 'Thread Border Router Management',
  ClusterId.threadNetworkDirectory: 'Thread Network Directory',
  ClusterId.wakeOnLan: 'Wake on LAN',
  ClusterId.channel: 'Channel',
  ClusterId.targetNavigator: 'Target Navigator',
  ClusterId.mediaPlayback: 'Media Playback',
  ClusterId.mediaInput: 'Media Input',
  ClusterId.lowPower: 'Low Power',
  ClusterId.keypadInput: 'Keypad Input',
  ClusterId.contentLauncher: 'Content Launcher',
  ClusterId.audioOutput: 'Audio Output',
  ClusterId.applicationLauncher: 'Application Launcher',
  ClusterId.applicationBasic: 'Application Basic',
  ClusterId.accountLogin: 'Account Login',
  ClusterId.contentControl: 'Content Control',
  ClusterId.contentAppObserver: 'Content App Observer',
  ClusterId.zoneManagement: 'Zone Management',
  ClusterId.cameraAvStreamManagement: 'Camera AV Stream Management',
  ClusterId.cameraAvSettingsUserLevelManagement:
      'Camera AV Settings User Level Management',
  ClusterId.webRtcTransportProvider: 'WebRTC Transport Provider',
  ClusterId.webRtcTransportRequestor: 'WebRTC Transport Requestor',
  ClusterId.pushAvStreamTransport: 'Push AV Stream Transport',
  ClusterId.chime: 'Chime',
  ClusterId.commodityTariff: 'Commodity Tariff',
  ClusterId.ecosystemInformation: 'Ecosystem Information',
  ClusterId.commissionerControl: 'Commissioner Control',
  ClusterId.jointFabricDatastore: 'Joint Fabric Datastore',
  ClusterId.jointFabricAdministrator: 'Joint Fabric Administrator',
  ClusterId.tlsCertificateManagement: 'TLS Certificate Management',
  ClusterId.tlsClientManagement: 'TLS Client Management',
  ClusterId.meterIdentification: 'Meter Identification',
  ClusterId.commodityMetering: 'Commodity Metering',
};

/// 每个簇都有的全局属性。
abstract final class GlobalAttribute {
  static const int generatedCommandList = 0xfff8;
  static const int acceptedCommandList = 0xfff9;
  static const int attributeList = 0xfffb;
  static const int featureMap = 0xfffc;
  static const int clusterRevision = 0xfffd;
}

/// Descriptor 簇的属性。
abstract final class DescriptorAttribute {
  static const int deviceTypeList = 0;
  static const int serverList = 1;
  static const int clientList = 2;
  static const int partsList = 3;
}

/// Basic Information 簇的属性（Bridged Device Basic Information 用同一套编号）。
abstract final class BasicInformationAttribute {
  static const int vendorName = 1;
  static const int vendorId = 2;
  static const int productName = 3;
  static const int productId = 4;
  static const int nodeLabel = 5;
  static const int hardwareVersionString = 8;
  static const int softwareVersionString = 10;
  static const int serialNumber = 15;
  static const int reachable = 17;
  static const int uniqueId = 18;
}

/// 设备类型 id（Device Library Specification，覆盖 Matter 1.0 – 1.5 全部设备类型）。
abstract final class DeviceTypeId {
  static const int doorLock = 0x000a;
  static const int doorLockController = 0x000b;
  static const int aggregator = 0x000e;
  static const int genericSwitch = 0x000f;
  static const int powerSource = 0x0011;
  static const int otaRequestor = 0x0012;
  static const int bridgedNode = 0x0013;
  static const int otaProvider = 0x0014;
  static const int contactSensor = 0x0015;
  static const int rootNode = 0x0016;
  static const int solarPower = 0x0017;
  static const int batteryStorage = 0x0018;
  static const int secondaryNetworkInterface = 0x0019;
  static const int speaker = 0x0022;
  static const int castingVideoPlayer = 0x0023;
  static const int contentApp = 0x0024;
  static const int modeSelect = 0x0027;
  static const int basicVideoPlayer = 0x0028;
  static const int castingVideoClient = 0x0029;
  static const int videoRemoteControl = 0x002a;
  static const int fan = 0x002b;
  static const int airQualitySensor = 0x002c;
  static const int airPurifier = 0x002d;
  static const int irrigationSystem = 0x0040;
  static const int waterFreezeDetector = 0x0041;
  static const int waterValve = 0x0042;
  static const int waterLeakDetector = 0x0043;
  static const int rainSensor = 0x0044;
  static const int soilSensor = 0x0045;
  static const int refrigerator = 0x0070;
  static const int temperatureControlledCabinet = 0x0071;
  static const int roomAirConditioner = 0x0072;
  static const int laundryWasher = 0x0073;
  static const int roboticVacuumCleaner = 0x0074;
  static const int dishwasher = 0x0075;
  static const int smokeCoAlarm = 0x0076;
  static const int cookSurface = 0x0077;
  static const int cooktop = 0x0078;
  static const int microwaveOven = 0x0079;
  static const int extractorHood = 0x007a;
  static const int oven = 0x007b;
  static const int laundryDryer = 0x007c;
  static const int networkInfrastructureManager = 0x0090;
  static const int threadBorderRouter = 0x0091;
  static const int onOffLight = 0x0100;
  static const int dimmableLight = 0x0101;
  static const int onOffLightSwitch = 0x0103;
  static const int dimmerSwitch = 0x0104;
  static const int colorDimmerSwitch = 0x0105;
  static const int lightSensor = 0x0106;
  static const int occupancySensor = 0x0107;
  static const int onOffPlugInUnit = 0x010a;
  static const int dimmablePlugInUnit = 0x010b;
  static const int colorTemperatureLight = 0x010c;
  static const int extendedColorLight = 0x010d;
  static const int mountedOnOffControl = 0x010f;
  static const int mountedDimmableLoadControl = 0x0110;
  static const int jointFabricAdministrator = 0x0130;
  static const int intercom = 0x0140;
  static const int audioDoorbell = 0x0141;
  static const int camera = 0x0142;
  static const int videoDoorbell = 0x0143;
  static const int floodlightCamera = 0x0144;
  static const int snapshotCamera = 0x0145;
  static const int chime = 0x0146;
  static const int cameraController = 0x0147;
  static const int doorbell = 0x0148;
  static const int windowCovering = 0x0202;
  static const int windowCoveringController = 0x0203;
  static const int closure = 0x0230;
  static const int closurePanel = 0x0231;
  static const int closureController = 0x023e;
  static const int thermostat = 0x0301;
  static const int temperatureSensor = 0x0302;
  static const int pump = 0x0303;
  static const int pumpController = 0x0304;
  static const int pressureSensor = 0x0305;
  static const int flowSensor = 0x0306;
  static const int humiditySensor = 0x0307;
  static const int heatPump = 0x0309;
  static const int thermostatController = 0x030a;
  static const int energyEvse = 0x050c;
  static const int deviceEnergyManagement = 0x050d;
  static const int waterHeater = 0x050f;
  static const int electricalSensor = 0x0510;
  static const int electricalUtilityMeter = 0x0511;
  static const int meterReferencePoint = 0x0512;
  static const int electricalEnergyTariff = 0x0513;
  static const int electricalMeter = 0x0514;
  static const int controlBridge = 0x0840;
  static const int onOffSensor = 0x0850;

  /// 只描述节点结构、本身没有可控制内容的设备类型。
  static const Set<int> utility = <int>{
    rootNode,
    powerSource,
    otaRequestor,
    otaProvider,
    bridgedNode,
    aggregator,
    secondaryNetworkInterface,
    jointFabricAdministrator,
  };

  /// 设备类型的英文名；不认识的返回 null。
  static String? name(int id) => _deviceTypeNames[id];
}

const Map<int, String> _deviceTypeNames = <int, String>{
  DeviceTypeId.doorLock: 'Door Lock',
  DeviceTypeId.doorLockController: 'Door Lock Controller',
  DeviceTypeId.aggregator: 'Aggregator',
  DeviceTypeId.genericSwitch: 'Generic Switch',
  DeviceTypeId.powerSource: 'Power Source',
  DeviceTypeId.otaRequestor: 'OTA Requestor',
  DeviceTypeId.bridgedNode: 'Bridged Node',
  DeviceTypeId.otaProvider: 'OTA Provider',
  DeviceTypeId.contactSensor: 'Contact Sensor',
  DeviceTypeId.rootNode: 'Root Node',
  DeviceTypeId.solarPower: 'Solar Power',
  DeviceTypeId.batteryStorage: 'Battery Storage',
  DeviceTypeId.secondaryNetworkInterface: 'Secondary Network Interface',
  DeviceTypeId.speaker: 'Speaker',
  DeviceTypeId.castingVideoPlayer: 'Casting Video Player',
  DeviceTypeId.contentApp: 'Content App',
  DeviceTypeId.modeSelect: 'Mode Select',
  DeviceTypeId.basicVideoPlayer: 'Basic Video Player',
  DeviceTypeId.castingVideoClient: 'Casting Video Client',
  DeviceTypeId.videoRemoteControl: 'Video Remote Control',
  DeviceTypeId.fan: 'Fan',
  DeviceTypeId.airQualitySensor: 'Air Quality Sensor',
  DeviceTypeId.airPurifier: 'Air Purifier',
  DeviceTypeId.irrigationSystem: 'Irrigation System',
  DeviceTypeId.waterFreezeDetector: 'Water Freeze Detector',
  DeviceTypeId.waterValve: 'Water Valve',
  DeviceTypeId.waterLeakDetector: 'Water Leak Detector',
  DeviceTypeId.rainSensor: 'Rain Sensor',
  DeviceTypeId.soilSensor: 'Soil Sensor',
  DeviceTypeId.refrigerator: 'Refrigerator',
  DeviceTypeId.temperatureControlledCabinet: 'Temperature Controlled Cabinet',
  DeviceTypeId.roomAirConditioner: 'Room Air Conditioner',
  DeviceTypeId.laundryWasher: 'Laundry Washer',
  DeviceTypeId.roboticVacuumCleaner: 'Robotic Vacuum Cleaner',
  DeviceTypeId.dishwasher: 'Dishwasher',
  DeviceTypeId.smokeCoAlarm: 'Smoke CO Alarm',
  DeviceTypeId.cookSurface: 'Cook Surface',
  DeviceTypeId.cooktop: 'Cooktop',
  DeviceTypeId.microwaveOven: 'Microwave Oven',
  DeviceTypeId.extractorHood: 'Extractor Hood',
  DeviceTypeId.oven: 'Oven',
  DeviceTypeId.laundryDryer: 'Laundry Dryer',
  DeviceTypeId.networkInfrastructureManager: 'Network Infrastructure Manager',
  DeviceTypeId.threadBorderRouter: 'Thread Border Router',
  DeviceTypeId.onOffLight: 'On/Off Light',
  DeviceTypeId.dimmableLight: 'Dimmable Light',
  DeviceTypeId.onOffLightSwitch: 'On/Off Light Switch',
  DeviceTypeId.dimmerSwitch: 'Dimmer Switch',
  DeviceTypeId.colorDimmerSwitch: 'Color Dimmer Switch',
  DeviceTypeId.lightSensor: 'Light Sensor',
  DeviceTypeId.occupancySensor: 'Occupancy Sensor',
  DeviceTypeId.onOffPlugInUnit: 'On/Off Plug-in Unit',
  DeviceTypeId.dimmablePlugInUnit: 'Dimmable Plug-in Unit',
  DeviceTypeId.colorTemperatureLight: 'Color Temperature Light',
  DeviceTypeId.extendedColorLight: 'Extended Color Light',
  DeviceTypeId.mountedOnOffControl: 'Mounted On/Off Control',
  DeviceTypeId.mountedDimmableLoadControl: 'Mounted Dimmable Load Control',
  DeviceTypeId.jointFabricAdministrator: 'Joint Fabric Administrator',
  DeviceTypeId.intercom: 'Intercom',
  DeviceTypeId.audioDoorbell: 'Audio Doorbell',
  DeviceTypeId.camera: 'Camera',
  DeviceTypeId.videoDoorbell: 'Video Doorbell',
  DeviceTypeId.floodlightCamera: 'Floodlight Camera',
  DeviceTypeId.snapshotCamera: 'Snapshot Camera',
  DeviceTypeId.chime: 'Chime',
  DeviceTypeId.cameraController: 'Camera Controller',
  DeviceTypeId.doorbell: 'Doorbell',
  DeviceTypeId.windowCovering: 'Window Covering',
  DeviceTypeId.windowCoveringController: 'Window Covering Controller',
  DeviceTypeId.closure: 'Closure',
  DeviceTypeId.closurePanel: 'Closure Panel',
  DeviceTypeId.closureController: 'Closure Controller',
  DeviceTypeId.thermostat: 'Thermostat',
  DeviceTypeId.temperatureSensor: 'Temperature Sensor',
  DeviceTypeId.pump: 'Pump',
  DeviceTypeId.pumpController: 'Pump Controller',
  DeviceTypeId.pressureSensor: 'Pressure Sensor',
  DeviceTypeId.flowSensor: 'Flow Sensor',
  DeviceTypeId.humiditySensor: 'Humidity Sensor',
  DeviceTypeId.heatPump: 'Heat Pump',
  DeviceTypeId.thermostatController: 'Thermostat Controller',
  DeviceTypeId.energyEvse: 'Energy EVSE',
  DeviceTypeId.deviceEnergyManagement: 'Device Energy Management',
  DeviceTypeId.waterHeater: 'Water Heater',
  DeviceTypeId.electricalSensor: 'Electrical Sensor',
  DeviceTypeId.electricalUtilityMeter: 'Electrical Utility Meter',
  DeviceTypeId.meterReferencePoint: 'Meter Reference Point',
  DeviceTypeId.electricalEnergyTariff: 'Electrical Energy Tariff',
  DeviceTypeId.electricalMeter: 'Electrical Meter',
  DeviceTypeId.controlBridge: 'Control Bridge',
  DeviceTypeId.onOffSensor: 'On/Off Sensor',
};
