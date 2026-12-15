/// 常用簇、设备类型与全局属性的编号（Matter Application Cluster / Device Library Specification）。
///
/// 协议栈自己只用到配网相关的几个；其余的给应用里的设备插件用，省得各处写魔数。
/// 这里只有编号和名字，不含任何设备的控制逻辑。
library;

/// 簇 id。
abstract final class ClusterId {
  static const int identify = 0x0003;
  static const int groups = 0x0004;
  static const int onOff = 0x0006;
  static const int levelControl = 0x0008;
  static const int descriptor = 0x001d;
  static const int binding = 0x001e;
  static const int accessControl = 0x001f;
  static const int basicInformation = 0x0028;
  static const int powerSource = 0x002f;
  static const int generalCommissioning = 0x0030;
  static const int networkCommissioning = 0x0031;
  static const int generalDiagnostics = 0x0033;
  static const int switchCluster = 0x003b;
  static const int administratorCommissioning = 0x003c;
  static const int operationalCredentials = 0x003e;
  static const int fixedLabel = 0x0040;
  static const int userLabel = 0x0041;
  static const int booleanState = 0x0045;
  static const int bridgedDeviceBasicInformation = 0x0039;
  static const int modeSelect = 0x0050;
  static const int airQuality = 0x005b;
  static const int smokeCoAlarm = 0x005c;
  static const int rvcRunMode = 0x0054;
  static const int rvcOperationalState = 0x0061;
  static const int temperatureControl = 0x0056;
  static const int operationalState = 0x0060;
  static const int microwaveOvenControl = 0x005f;
  static const int valveConfigurationAndControl = 0x0081;
  static const int pumpConfigurationAndControl = 0x0200;
  static const int soilMeasurement = 0x0430;
  static const int chime = 0x0556;
  static const int energyEvse = 0x0099;
  static const int closureControl = 0x0104;
  static const int closureDimension = 0x0105;
  static const int commodityPrice = 0x0095;
  static const int meterIdentification = 0x0b06;
  static const int electricalPowerMeasurement = 0x0090;
  static const int electricalEnergyMeasurement = 0x0091;
  static const int doorLock = 0x0101;
  static const int windowCovering = 0x0102;
  static const int thermostat = 0x0201;
  static const int fanControl = 0x0202;
  static const int colorControl = 0x0300;
  static const int illuminanceMeasurement = 0x0400;
  static const int temperatureMeasurement = 0x0402;
  static const int pressureMeasurement = 0x0403;
  static const int flowMeasurement = 0x0404;
  static const int relativeHumidityMeasurement = 0x0405;
  static const int occupancySensing = 0x0406;
  static const int carbonDioxideConcentration = 0x040d;
  static const int pm25Concentration = 0x042a;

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
  ClusterId.basicInformation: 'Basic Information',
  0x0029: 'OTA Software Update Provider',
  0x002a: 'OTA Software Update Requestor',
  0x002b: 'Localization Configuration',
  0x002c: 'Time Format Localization',
  0x002d: 'Unit Localization',
  ClusterId.powerSource: 'Power Source',
  ClusterId.generalCommissioning: 'General Commissioning',
  ClusterId.networkCommissioning: 'Network Commissioning',
  0x0032: 'Diagnostic Logs',
  ClusterId.generalDiagnostics: 'General Diagnostics',
  0x0034: 'Software Diagnostics',
  0x0035: 'Thread Network Diagnostics',
  0x0036: 'Wi-Fi Network Diagnostics',
  0x0037: 'Ethernet Network Diagnostics',
  0x0038: 'Time Synchronization',
  ClusterId.bridgedDeviceBasicInformation: 'Bridged Device Basic Information',
  ClusterId.switchCluster: 'Switch',
  ClusterId.administratorCommissioning: 'Administrator Commissioning',
  ClusterId.operationalCredentials: 'Operational Credentials',
  0x003f: 'Group Key Management',
  ClusterId.fixedLabel: 'Fixed Label',
  ClusterId.userLabel: 'User Label',
  ClusterId.booleanState: 'Boolean State',
  0x0046: 'ICD Management',
  ClusterId.modeSelect: 'Mode Select',
  ClusterId.airQuality: 'Air Quality',
  ClusterId.smokeCoAlarm: 'Smoke CO Alarm',
  ClusterId.rvcRunMode: 'RVC Run Mode',
  ClusterId.rvcOperationalState: 'RVC Operational State',
  ClusterId.temperatureControl: 'Temperature Control',
  ClusterId.operationalState: 'Operational State',
  ClusterId.microwaveOvenControl: 'Microwave Oven Control',
  ClusterId.valveConfigurationAndControl: 'Valve Configuration and Control',
  ClusterId.pumpConfigurationAndControl: 'Pump Configuration and Control',
  ClusterId.soilMeasurement: 'Soil Measurement',
  ClusterId.chime: 'Chime',
  ClusterId.energyEvse: 'Energy EVSE',
  ClusterId.closureControl: 'Closure Control',
  ClusterId.closureDimension: 'Closure Dimension',
  ClusterId.commodityPrice: 'Commodity Price',
  ClusterId.meterIdentification: 'Meter Identification',
  0x0062: 'Scenes Management',
  ClusterId.electricalPowerMeasurement: 'Electrical Power Measurement',
  ClusterId.electricalEnergyMeasurement: 'Electrical Energy Measurement',
  ClusterId.doorLock: 'Door Lock',
  ClusterId.windowCovering: 'Window Covering',
  ClusterId.thermostat: 'Thermostat',
  ClusterId.fanControl: 'Fan Control',
  0x0204: 'Thermostat User Interface Configuration',
  ClusterId.colorControl: 'Color Control',
  ClusterId.illuminanceMeasurement: 'Illuminance Measurement',
  ClusterId.temperatureMeasurement: 'Temperature Measurement',
  ClusterId.pressureMeasurement: 'Pressure Measurement',
  ClusterId.flowMeasurement: 'Flow Measurement',
  ClusterId.relativeHumidityMeasurement: 'Relative Humidity Measurement',
  ClusterId.occupancySensing: 'Occupancy Sensing',
  ClusterId.carbonDioxideConcentration: 'Carbon Dioxide Concentration',
  ClusterId.pm25Concentration: 'PM2.5 Concentration',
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

/// 设备类型 id（Device Library Specification）。
abstract final class DeviceTypeId {
  static const int rootNode = 0x0016;
  static const int powerSource = 0x0011;
  static const int otaRequestor = 0x0012;
  static const int bridgedNode = 0x0013;
  static const int aggregator = 0x000e;
  static const int onOffLight = 0x0100;
  static const int dimmableLight = 0x0101;
  static const int colorTemperatureLight = 0x010c;
  static const int extendedColorLight = 0x010d;
  static const int onOffPlugInUnit = 0x010a;
  static const int dimmablePlugInUnit = 0x010b;
  static const int onOffLightSwitch = 0x0103;
  static const int dimmerSwitch = 0x0104;
  static const int colorDimmerSwitch = 0x0105;
  static const int genericSwitch = 0x000f;
  static const int contactSensor = 0x0015;
  static const int lightSensor = 0x0106;
  static const int occupancySensor = 0x0107;
  static const int temperatureSensor = 0x0302;
  static const int pressureSensor = 0x0305;
  static const int flowSensor = 0x0306;
  static const int humiditySensor = 0x0307;
  static const int doorLock = 0x000a;
  static const int windowCovering = 0x0202;
  static const int thermostat = 0x0301;
  static const int fan = 0x002b;
  static const int airPurifier = 0x002d;
  static const int airQualitySensor = 0x002c;
  static const int smokeCoAlarm = 0x0076;
  static const int waterLeakDetector = 0x0043;
  static const int roboticVacuumCleaner = 0x0074;
  static const int waterValve = 0x0042;
  static const int pump = 0x0303;
  static const int temperatureControlledCabinet = 0x0071;
  static const int dishwasher = 0x0075;
  static const int laundryWasher = 0x0073;
  static const int laundryDryer = 0x007c;
  static const int microwaveOven = 0x0079;
  static const int speaker = 0x0022;
  static const int chime = 0x0146;
  static const int rainSensor = 0x0044;
  static const int waterFreezeDetector = 0x0041;
  static const int soilSensor = 0x0045;
  static const int cooktop = 0x0078;
  static const int extractorHood = 0x007a;
  static const int roomAirConditioner = 0x0072;
  static const int waterHeater = 0x050f;
  static const int modeSelect = 0x0027;
  static const int mountedOnOffControl = 0x010f;
  static const int mountedDimmableLoadControl = 0x0110;
  static const int doorbell = 0x0148;
  static const int cookSurface = 0x0077;
  static const int irrigationSystem = 0x0040;
  static const int electricalMeter = 0x0514;
  static const int energyEvse = 0x050c;
  static const int closure = 0x0230;
  static const int closurePanel = 0x0231;
  static const int electricalEnergyTariff = 0x0513;
  static const int electricalUtilityMeter = 0x0511;
  static const int meterReferencePoint = 0x0512;

  /// 只描述节点结构、本身没有可控制内容的设备类型。
  static const Set<int> utility = <int>{
    rootNode,
    powerSource,
    otaRequestor,
    bridgedNode,
    aggregator,
  };

  /// 设备类型的英文名；不认识的返回 null。
  static String? name(int id) => _deviceTypeNames[id];
}

const Map<int, String> _deviceTypeNames = <int, String>{
  DeviceTypeId.rootNode: 'Root Node',
  DeviceTypeId.powerSource: 'Power Source',
  DeviceTypeId.otaRequestor: 'OTA Requestor',
  DeviceTypeId.bridgedNode: 'Bridged Node',
  DeviceTypeId.aggregator: 'Aggregator',
  DeviceTypeId.onOffLight: 'On/Off Light',
  DeviceTypeId.dimmableLight: 'Dimmable Light',
  DeviceTypeId.colorTemperatureLight: 'Color Temperature Light',
  DeviceTypeId.extendedColorLight: 'Extended Color Light',
  DeviceTypeId.onOffPlugInUnit: 'On/Off Plug-in Unit',
  DeviceTypeId.dimmablePlugInUnit: 'Dimmable Plug-in Unit',
  DeviceTypeId.onOffLightSwitch: 'On/Off Light Switch',
  DeviceTypeId.dimmerSwitch: 'Dimmer Switch',
  DeviceTypeId.colorDimmerSwitch: 'Color Dimmer Switch',
  DeviceTypeId.genericSwitch: 'Generic Switch',
  DeviceTypeId.contactSensor: 'Contact Sensor',
  DeviceTypeId.lightSensor: 'Light Sensor',
  DeviceTypeId.occupancySensor: 'Occupancy Sensor',
  DeviceTypeId.temperatureSensor: 'Temperature Sensor',
  DeviceTypeId.pressureSensor: 'Pressure Sensor',
  DeviceTypeId.flowSensor: 'Flow Sensor',
  DeviceTypeId.humiditySensor: 'Humidity Sensor',
  DeviceTypeId.doorLock: 'Door Lock',
  DeviceTypeId.windowCovering: 'Window Covering',
  DeviceTypeId.thermostat: 'Thermostat',
  DeviceTypeId.fan: 'Fan',
  DeviceTypeId.airPurifier: 'Air Purifier',
  DeviceTypeId.airQualitySensor: 'Air Quality Sensor',
  DeviceTypeId.smokeCoAlarm: 'Smoke CO Alarm',
  DeviceTypeId.waterLeakDetector: 'Water Leak Detector',
  DeviceTypeId.roboticVacuumCleaner: 'Robotic Vacuum Cleaner',
  DeviceTypeId.waterValve: 'Water Valve',
  DeviceTypeId.pump: 'Pump',
  DeviceTypeId.temperatureControlledCabinet: 'Temperature Controlled Cabinet',
  DeviceTypeId.dishwasher: 'Dishwasher',
  DeviceTypeId.laundryWasher: 'Laundry Washer',
  DeviceTypeId.laundryDryer: 'Laundry Dryer',
  DeviceTypeId.microwaveOven: 'Microwave Oven',
  DeviceTypeId.speaker: 'Speaker',
  DeviceTypeId.chime: 'Chime',
  DeviceTypeId.rainSensor: 'Rain Sensor',
  DeviceTypeId.waterFreezeDetector: 'Water Freeze Detector',
  DeviceTypeId.soilSensor: 'Soil Sensor',
  DeviceTypeId.cooktop: 'Cooktop',
  DeviceTypeId.extractorHood: 'Extractor Hood',
  DeviceTypeId.roomAirConditioner: 'Room Air Conditioner',
  DeviceTypeId.waterHeater: 'Water Heater',
  DeviceTypeId.modeSelect: 'Mode Select',
  DeviceTypeId.mountedOnOffControl: 'Mounted On/Off Control',
  DeviceTypeId.mountedDimmableLoadControl: 'Mounted Dimmable Load Control',
  DeviceTypeId.doorbell: 'Doorbell',
  DeviceTypeId.cookSurface: 'Cook Surface',
  DeviceTypeId.irrigationSystem: 'Irrigation System',
  DeviceTypeId.electricalMeter: 'Electrical Meter',
  DeviceTypeId.energyEvse: 'Energy EVSE',
  DeviceTypeId.closure: 'Closure',
  DeviceTypeId.closurePanel: 'Closure Panel',
  DeviceTypeId.electricalEnergyTariff: 'Electrical Energy Tariff',
  DeviceTypeId.electricalUtilityMeter: 'Electrical Utility Meter',
  DeviceTypeId.meterReferencePoint: 'Meter Reference Point',
};
