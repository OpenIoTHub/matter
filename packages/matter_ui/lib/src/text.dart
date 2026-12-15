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

  /// Spanish labels.
  static const MatterUiText es = MatterUiText(
    devices: 'Dispositivos',
    addDevice: 'Añadir dispositivo',
    discover: 'Buscar',
    searching: 'Buscando en la red local',
    nothingFound: 'No se encontraron dispositivos Matter',
    readyToAdd: 'Listo para añadir',
    onNetwork: 'Ya en la red',
    otherFabric: 'Este dispositivo pertenece a otro Fabric',
    refresh: 'Actualizar',
    pairingCode: 'Código de emparejamiento',
    pairingHint: 'Código manual o contenido del QR',
    commission: 'Emparejar',
    commissioning: 'Emparejando',
    noDevices: 'Aún no hay dispositivos',
    online: 'En línea',
    offline: 'Sin conexión',
    connecting: 'Conectando',
    reconnect: 'Reconectar',
    remove: 'Quitar',
    rename: 'Renombrar',
    renameHint: 'Nombre del dispositivo',
    deleteDevice: 'Eliminar dispositivo',
    deleteConfirm:
        '¿Quitar este dispositivo del controlador e intentar desemparejarlo?',
    deleteOffline:
        'El dispositivo no está accesible. ¿Quitarlo solo de esta aplicación?',
    cancel: 'Cancelar',
    language: 'Idioma',
    followSystem: 'Sistema',
    scanQr: 'Escanear código',
    on: 'Encendido',
    off: 'Apagado',
    brightness: 'Brillo',
    colorTemperature: 'Temperatura de color',
    temperature: 'Temperatura',
    humidity: 'Humedad',
    illuminance: 'Iluminancia',
    pressure: 'Presión',
    flow: 'Caudal',
    airQuality: 'Calidad del aire',
    contact: 'Contacto',
    open: 'Abrir',
    closed: 'Cerrado',
    occupied: 'Ocupado',
    clear: 'Libre',
    leak: 'Fuga',
    dry: 'Seco',
    lock: 'Cerrar',
    unlock: 'Abrir',
    locked: 'Cerrado',
    unlocked: 'Abierto',
    stop: 'Detener',
    position: 'Posición',
    heat: 'Calor',
    cool: 'Frío',
    auto: 'Auto',
    mode: 'Modo',
    room: 'Ambiente',
    heatSetpoint: 'Consigna de calor',
    coolSetpoint: 'Consigna de frío',
    fan: 'Ventilador',
    low: 'Bajo',
    medium: 'Medio',
    high: 'Alto',
    details: 'Atributos',
    deviceTypes: 'Tipos de dispositivo',
    attributes: 'atributos',
    pause: 'Pausa',
    resume: 'Reanudar',
    start: 'Iniciar',
    goHome: 'Base',
    play: 'Reproducir',
    enable: 'Activar',
    disable: 'Desactivar',
    state: 'Estado',
  );

  /// French labels.
  static const MatterUiText fr = MatterUiText(
    devices: 'Appareils',
    addDevice: 'Ajouter un appareil',
    discover: 'Découvrir',
    searching: 'Recherche sur le réseau local',
    nothingFound: 'Aucun appareil Matter trouvé',
    readyToAdd: 'Prêt à ajouter',
    onNetwork: 'Déjà sur le réseau',
    otherFabric: 'Cet appareil appartient à un autre Fabric',
    refresh: 'Actualiser',
    pairingCode: 'Code d\'appairage',
    pairingHint: 'Code manuel ou contenu du QR',
    commission: 'Appairer',
    commissioning: 'Appairage',
    noDevices: 'Aucun appareil pour l\'instant',
    online: 'En ligne',
    offline: 'Hors ligne',
    connecting: 'Connexion',
    reconnect: 'Reconnecter',
    remove: 'Retirer',
    rename: 'Renommer',
    renameHint: 'Nom de l\'appareil',
    deleteDevice: 'Supprimer l\'appareil',
    deleteConfirm:
        'Retirer cet appareil du contrôleur et tenter de le désappairer ?',
    deleteOffline:
        'L\'appareil est injoignable. Le retirer seulement de cette application ?',
    cancel: 'Annuler',
    language: 'Langue',
    followSystem: 'Système',
    scanQr: 'Scanner le code',
    on: 'Marche',
    off: 'Arrêt',
    brightness: 'Luminosité',
    colorTemperature: 'Température de couleur',
    temperature: 'Température',
    humidity: 'Humidité',
    illuminance: 'Éclairement',
    pressure: 'Pression',
    flow: 'Débit',
    airQuality: 'Qualité de l\'air',
    contact: 'Contact',
    open: 'Ouvrir',
    closed: 'Fermé',
    occupied: 'Occupé',
    clear: 'Libre',
    leak: 'Fuite',
    dry: 'Sec',
    lock: 'Verrouiller',
    unlock: 'Déverrouiller',
    locked: 'Verrouillé',
    unlocked: 'Déverrouillé',
    stop: 'Stop',
    position: 'Position',
    heat: 'Chauffage',
    cool: 'Climatisation',
    auto: 'Auto',
    mode: 'Mode',
    room: 'Pièce',
    heatSetpoint: 'Consigne chauffage',
    coolSetpoint: 'Consigne climatisation',
    fan: 'Ventilation',
    low: 'Bas',
    medium: 'Moyen',
    high: 'Haut',
    details: 'Attributs',
    deviceTypes: 'Types d\'appareil',
    attributes: 'attributs',
    pause: 'Pause',
    resume: 'Reprendre',
    start: 'Démarrer',
    goHome: 'Base',
    play: 'Lecture',
    enable: 'Activer',
    disable: 'Désactiver',
    state: 'État',
  );

  /// German labels.
  static const MatterUiText de = MatterUiText(
    devices: 'Geräte',
    addDevice: 'Gerät hinzufügen',
    discover: 'Suchen',
    searching: 'Suche im lokalen Netzwerk',
    nothingFound: 'Keine Matter-Geräte gefunden',
    readyToAdd: 'Bereit zum Hinzufügen',
    onNetwork: 'Bereits im Netzwerk',
    otherFabric: 'Dieses Gerät gehört zu einem anderen Fabric',
    refresh: 'Aktualisieren',
    pairingCode: 'Kopplungscode',
    pairingHint: 'Manueller Code oder QR-Inhalt',
    commission: 'Koppeln',
    commissioning: 'Kopplung läuft',
    noDevices: 'Noch keine Geräte',
    online: 'Online',
    offline: 'Offline',
    connecting: 'Verbinden',
    reconnect: 'Erneut verbinden',
    remove: 'Entfernen',
    rename: 'Umbenennen',
    renameHint: 'Gerätename',
    deleteDevice: 'Gerät löschen',
    deleteConfirm:
        'Dieses Gerät aus der Steuerung entfernen und die Kopplung aufheben?',
    deleteOffline:
        'Das Gerät ist nicht erreichbar. Nur aus dieser App entfernen?',
    cancel: 'Abbrechen',
    language: 'Sprache',
    followSystem: 'System',
    scanQr: 'Code scannen',
    on: 'Ein',
    off: 'Aus',
    brightness: 'Helligkeit',
    colorTemperature: 'Farbtemperatur',
    temperature: 'Temperatur',
    humidity: 'Luftfeuchtigkeit',
    illuminance: 'Beleuchtungsstärke',
    pressure: 'Druck',
    flow: 'Durchfluss',
    airQuality: 'Luftqualität',
    contact: 'Kontakt',
    open: 'Öffnen',
    closed: 'Geschlossen',
    occupied: 'Belegt',
    clear: 'Frei',
    leak: 'Leck',
    dry: 'Trocken',
    lock: 'Verriegeln',
    unlock: 'Entriegeln',
    locked: 'Verriegelt',
    unlocked: 'Entriegelt',
    stop: 'Stopp',
    position: 'Position',
    heat: 'Heizen',
    cool: 'Kühlen',
    auto: 'Auto',
    mode: 'Modus',
    room: 'Raum',
    heatSetpoint: 'Heizsollwert',
    coolSetpoint: 'Kühlsollwert',
    fan: 'Lüfter',
    low: 'Niedrig',
    medium: 'Mittel',
    high: 'Hoch',
    details: 'Attribute',
    deviceTypes: 'Gerätetypen',
    attributes: 'Attribute',
    pause: 'Pause',
    resume: 'Fortsetzen',
    start: 'Start',
    goHome: 'Dock',
    play: 'Wiedergeben',
    enable: 'Aktivieren',
    disable: 'Deaktivieren',
    state: 'Status',
  );

  /// Japanese labels.
  static const MatterUiText ja = MatterUiText(
    devices: 'デバイス',
    addDevice: 'デバイスを追加',
    discover: '検出',
    searching: 'ローカルネットワークを検索中',
    nothingFound: 'Matter デバイスが見つかりません',
    readyToAdd: '追加できます',
    onNetwork: 'ネットワーク上にあります',
    otherFabric: 'このデバイスは別の Fabric に属しています',
    refresh: '更新',
    pairingCode: 'ペアリングコード',
    pairingHint: '手動コードまたは QR の内容',
    commission: 'ペアリング',
    commissioning: 'ペアリング中',
    noDevices: 'デバイスはまだありません',
    online: 'オンライン',
    offline: 'オフライン',
    connecting: '接続中',
    reconnect: '再接続',
    remove: '削除',
    rename: '名前を変更',
    renameHint: 'デバイス名',
    deleteDevice: 'デバイスを削除',
    deleteConfirm: 'このデバイスをコントローラーから削除し、ペアリング解除を試みますか？',
    deleteOffline: 'デバイスに接続できません。このアプリからのみ削除しますか？',
    cancel: 'キャンセル',
    language: '言語',
    followSystem: 'システムに従う',
    scanQr: 'コードをスキャン',
    on: 'オン',
    off: 'オフ',
    brightness: '明るさ',
    colorTemperature: '色温度',
    temperature: '温度',
    humidity: '湿度',
    illuminance: '照度',
    pressure: '気圧',
    flow: '流量',
    airQuality: '空気質',
    contact: '開閉',
    open: '開く',
    closed: '閉',
    occupied: '在室',
    clear: '不在',
    leak: '漏水',
    dry: '乾燥',
    lock: '施錠',
    unlock: '解錠',
    locked: '施錠中',
    unlocked: '解錠中',
    stop: '停止',
    position: '位置',
    heat: '暖房',
    cool: '冷房',
    auto: '自動',
    mode: 'モード',
    room: '室温',
    heatSetpoint: '暖房設定',
    coolSetpoint: '冷房設定',
    fan: '風量',
    low: '弱',
    medium: '中',
    high: '強',
    details: '属性',
    deviceTypes: 'デバイスタイプ',
    attributes: '件の属性',
    pause: '一時停止',
    resume: '再開',
    start: '開始',
    goHome: '充電へ',
    play: '再生',
    enable: '有効',
    disable: '無効',
    state: '状態',
  );

  /// Korean labels.
  static const MatterUiText ko = MatterUiText(
    devices: '기기',
    addDevice: '기기 추가',
    discover: '찾기',
    searching: '로컬 네트워크 검색 중',
    nothingFound: 'Matter 기기를 찾지 못했습니다',
    readyToAdd: '추가 가능',
    onNetwork: '네트워크에 있음',
    otherFabric: '이 기기는 다른 Fabric에 속해 있습니다',
    refresh: '새로고침',
    pairingCode: '페어링 코드',
    pairingHint: '수동 코드 또는 QR 내용',
    commission: '페어링',
    commissioning: '페어링 중',
    noDevices: '아직 기기가 없습니다',
    online: '온라인',
    offline: '오프라인',
    connecting: '연결 중',
    reconnect: '다시 연결',
    remove: '제거',
    rename: '이름 변경',
    renameHint: '기기 이름',
    deleteDevice: '기기 삭제',
    deleteConfirm: '컨트롤러에서 이 기기를 제거하고 페어링 해제를 시도할까요?',
    deleteOffline: '기기에 연결할 수 없습니다. 이 앱에서만 제거할까요?',
    cancel: '취소',
    language: '언어',
    followSystem: '시스템',
    scanQr: '코드 스캔',
    on: '켜짐',
    off: '꺼짐',
    brightness: '밝기',
    colorTemperature: '색온도',
    temperature: '온도',
    humidity: '습도',
    illuminance: '조도',
    pressure: '기압',
    flow: '유량',
    airQuality: '공기질',
    contact: '접촉',
    open: '열기',
    closed: '닫힘',
    occupied: '재실',
    clear: '없음',
    leak: '누수',
    dry: '건조',
    lock: '잠금',
    unlock: '잠금 해제',
    locked: '잠김',
    unlocked: '열림',
    stop: '정지',
    position: '위치',
    heat: '난방',
    cool: '냉방',
    auto: '자동',
    mode: '모드',
    room: '실내',
    heatSetpoint: '난방 설정',
    coolSetpoint: '냉방 설정',
    fan: '풍량',
    low: '약',
    medium: '중',
    high: '강',
    details: '속성',
    deviceTypes: '기기 유형',
    attributes: '개 속성',
    pause: '일시정지',
    resume: '다시 시작',
    start: '시작',
    goHome: '충전',
    play: '재생',
    enable: '사용',
    disable: '사용 안 함',
    state: '상태',
  );

  /// Strings for [languageCode]. Unknown codes use English.
  static MatterUiText forLanguageCode(String languageCode) {
    return switch (languageCode.toLowerCase()) {
      'zh' => zh,
      'es' => es,
      'fr' => fr,
      'de' => de,
      'ja' => ja,
      'ko' => ko,
      _ => const MatterUiText(),
    };
  }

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

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('zh'),
    Locale('es'),
    Locale('fr'),
    Locale('de'),
    Locale('ja'),
    Locale('ko'),
  ];

  static const List<LocalizationsDelegate<dynamic>> delegates = [
    MatterUiLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];
}

/// Loads Chinese, Spanish, French, German, Japanese, Korean, or English.
class MatterUiLocalizationsDelegate
    extends LocalizationsDelegate<MatterUiLocalizations> {
  const MatterUiLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MatterUiLocalizations> load(Locale locale) async {
    return MatterUiLocalizations(
      MatterUiText.forLanguageCode(locale.languageCode),
    );
  }

  @override
  bool shouldReload(MatterUiLocalizationsDelegate old) => false;
}
