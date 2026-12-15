import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Strings for [matter_ui]. Defaults are English. [MatterUiText.zh] is Chinese.
///
/// Widgets read [MatterUiText.of]. Changing [MaterialApp.locale] rebuilds them.
class MatterUiText {
  const MatterUiText({
    this.devices = 'Devices',
    this.addDevice = 'Add device',
    this.discover = 'Discover',
    this.searching = 'Searching the local network',
    this.nothingFound = 'No Matter devices found',
    this.readyToAdd = 'Ready to add',
    this.onNetwork = 'Already on the network',
    this.otherFabric = 'This device belongs to another fabric',
    this.refresh = 'Refresh',
    this.pairingCode = 'Pairing code',
    this.pairingHint = 'Manual code or QR payload',
    this.commission = 'Commission',
    this.commissioning = 'Commissioning',
    this.noDevices = 'No devices yet',
    this.online = 'Online',
    this.offline = 'Offline',
    this.connecting = 'Connecting',
    this.reconnect = 'Reconnect',
    this.remove = 'Remove',
    this.rename = 'Rename',
    this.renameHint = 'Device name',
    this.deleteDevice = 'Delete device',
    this.deleteConfirm =
        'Remove this device from the controller and try to unpair it?',
    this.deleteOffline =
        'The device is unreachable. Remove it from this app only?',
    this.cancel = 'Cancel',
    this.language = 'Language',
    this.followSystem = 'System',
    this.scanQr = 'Scan pairing code',
    this.on = 'On',
    this.off = 'Off',
    this.brightness = 'Brightness',
    this.colorTemperature = 'Color temperature',
    this.temperature = 'Temperature',
    this.humidity = 'Humidity',
    this.illuminance = 'Illuminance',
    this.pressure = 'Pressure',
    this.flow = 'Flow',
    this.airQuality = 'Air quality',
    this.contact = 'Contact',
    this.open = 'Open',
    this.closed = 'Closed',
    this.occupied = 'Occupied',
    this.clear = 'Clear',
    this.leak = 'Leak',
    this.dry = 'Dry',
    this.lock = 'Lock',
    this.unlock = 'Unlock',
    this.locked = 'Locked',
    this.unlocked = 'Unlocked',
    this.stop = 'Stop',
    this.position = 'Position',
    this.heat = 'Heat',
    this.cool = 'Cool',
    this.auto = 'Auto',
    this.mode = 'Mode',
    this.room = 'Room',
    this.heatSetpoint = 'Heat setpoint',
    this.coolSetpoint = 'Cool setpoint',
    this.fan = 'Fan',
    this.low = 'Low',
    this.medium = 'Medium',
    this.high = 'High',
    this.details = 'Attributes',
    this.deviceTypes = 'Device types',
    this.attributes = 'attributes',
    this.pause = 'Pause',
    this.resume = 'Resume',
    this.start = 'Start',
    this.goHome = 'Dock',
    this.play = 'Play',
    this.enable = 'Enable',
    this.disable = 'Disable',
    this.state = 'State',
  });

  /// Chinese labels for the same controls.
  static const MatterUiText zh = MatterUiText(
    devices: '设备',
    addDevice: '添加设备',
    discover: '发现设备',
    searching: '正在搜索局域网',
    nothingFound: '没有发现 Matter 设备',
    readyToAdd: '可以添加',
    onNetwork: '已在网络上',
    otherFabric: '这台设备属于别的 Fabric',
    refresh: '刷新',
    pairingCode: '配对码',
    pairingHint: '手动配对码或二维码内容',
    commission: '配网',
    commissioning: '正在配网',
    noDevices: '还没有设备',
    online: '在线',
    offline: '离线',
    connecting: '连接中',
    reconnect: '重新连接',
    remove: '移除',
    rename: '改名',
    renameHint: '设备名称',
    deleteDevice: '删除设备',
    deleteConfirm: '从控制器删除这台设备，并尝试解除配对？',
    deleteOffline: '设备连不上。只从本应用里删除？',
    cancel: '取消',
    language: '语言',
    followSystem: '跟随系统',
    scanQr: '扫描配对码',
    on: '开',
    off: '关',
    brightness: '亮度',
    colorTemperature: '色温',
    temperature: '温度',
    humidity: '湿度',
    illuminance: '照度',
    pressure: '气压',
    flow: '流量',
    airQuality: '空气质量',
    contact: '门磁',
    open: '开',
    closed: '关',
    occupied: '有人',
    clear: '无人',
    leak: '漏水',
    dry: '干燥',
    lock: '上锁',
    unlock: '开锁',
    locked: '已上锁',
    unlocked: '已开锁',
    stop: '停止',
    position: '位置',
    heat: '制热',
    cool: '制冷',
    auto: '自动',
    mode: '模式',
    room: '室温',
    heatSetpoint: '制热目标',
    coolSetpoint: '制冷目标',
    fan: '风速',
    low: '低',
    medium: '中',
    high: '高',
    details: '属性',
    deviceTypes: '设备类型',
    attributes: '个属性',
    pause: '暂停',
    resume: '继续',
    start: '开始',
    goHome: '回充',
    play: '播放',
    enable: '启用',
    disable: '停用',
    state: '状态',
  );

  final String devices;
  final String addDevice;
  final String discover;
  final String searching;
  final String nothingFound;
  final String readyToAdd;
  final String onNetwork;
  final String otherFabric;
  final String refresh;
  final String pairingCode;
  final String pairingHint;
  final String commission;
  final String commissioning;
  final String noDevices;
  final String online;
  final String offline;
  final String connecting;
  final String reconnect;
  final String remove;
  final String rename;
  final String renameHint;
  final String deleteDevice;
  final String deleteConfirm;
  final String deleteOffline;
  final String cancel;
  final String language;
  final String followSystem;
  final String scanQr;
  final String on;
  final String off;
  final String brightness;
  final String colorTemperature;
  final String temperature;
  final String humidity;
  final String illuminance;
  final String pressure;
  final String flow;
  final String airQuality;
  final String contact;
  final String open;
  final String closed;
  final String occupied;
  final String clear;
  final String leak;
  final String dry;
  final String lock;
  final String unlock;
  final String locked;
  final String unlocked;
  final String stop;
  final String position;
  final String heat;
  final String cool;
  final String auto;
  final String mode;
  final String room;
  final String heatSetpoint;
  final String coolSetpoint;
  final String fan;
  final String low;
  final String medium;
  final String high;
  final String details;
  final String deviceTypes;
  final String attributes;
  final String pause;
  final String resume;
  final String start;
  final String goHome;
  final String play;
  final String enable;
  final String disable;
  final String state;

  /// The strings for the current locale. English when no delegate is installed.
  static MatterUiText of(BuildContext context) {
    return Localizations.of<MatterUiLocalizations>(
          context,
          MatterUiLocalizations,
        )?.text ??
        const MatterUiText();
  }
}

/// Locale data for [MatterUiText].
class MatterUiLocalizations {
  const MatterUiLocalizations(this.text);

  final MatterUiText text;

  static const List<Locale> supportedLocales = [Locale('en'), Locale('zh')];

  static const List<LocalizationsDelegate<dynamic>> delegates = [
    MatterUiLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];
}

/// Loads [MatterUiText.zh] for Chinese and English for every other language.
class MatterUiLocalizationsDelegate
    extends LocalizationsDelegate<MatterUiLocalizations> {
  const MatterUiLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MatterUiLocalizations> load(Locale locale) async {
    final chinese = locale.languageCode.toLowerCase() == 'zh';
    return MatterUiLocalizations(
      chinese ? MatterUiText.zh : const MatterUiText(),
    );
  }

  @override
  bool shouldReload(MatterUiLocalizationsDelegate old) => false;
}
