import 'package:flutter/material.dart';
import 'package:matter_ui/matter_ui.dart';

import 'language.dart';

/// Light, dark, or the platform setting.
enum ControllerThemeMode {
  system,
  light,
  dark;

  static ControllerThemeMode parse(String? value) => switch (value) {
    'light' => ControllerThemeMode.light,
    'dark' => ControllerThemeMode.dark,
    _ => ControllerThemeMode.system,
  };

  ThemeMode get material => switch (this) {
    ControllerThemeMode.system => ThemeMode.system,
    ControllerThemeMode.light => ThemeMode.light,
    ControllerThemeMode.dark => ThemeMode.dark,
  };
}

/// Seed color chosen in settings.
enum ControllerAccent {
  teal(Color(0xFF0F766E)),
  blue(Color(0xFF1D4ED8)),
  green(Color(0xFF15803D)),
  amber(Color(0xFFB45309)),
  orange(Color(0xFFC2410C)),
  red(Color(0xFFB91C1C)),
  pink(Color(0xFFBE185D)),
  purple(Color(0xFF6D28D9));

  const ControllerAccent(this.color);

  final Color color;

  static ControllerAccent parse(String? value) =>
      ControllerAccent.values.asNameMap()[value] ?? ControllerAccent.teal;
}

/// Saved theme mode and seed color. One value per line.
class ControllerAppearance {
  const ControllerAppearance({required this.mode, required this.accent});

  final ControllerThemeMode mode;
  final ControllerAccent accent;

  static ControllerAppearance parse(String? raw) {
    final lines = raw?.split('\n') ?? const <String>[];
    return ControllerAppearance(
      mode: ControllerThemeMode.parse(lines.isEmpty ? null : lines.first),
      accent: ControllerAccent.parse(lines.length < 2 ? null : lines[1]),
    );
  }

  String encode() => '${mode.name}\n${accent.name}\n';
}

/// Labels for the controller's own settings chrome.
class ControllerChrome {
  const ControllerChrome({
    required this.settings,
    required this.appearance,
    required this.light,
    required this.dark,
    required this.themeColor,
    this.devices = 'Devices',
    this.exportDevices = 'Export devices',
    this.importDevices = 'Import devices',
    this.shareWarning =
        'The file contains the fabric key. Anyone with it can control these devices.',
    this.replaceFabric =
        'This file is another fabric. Replace the devices on this device?',
    this.mergeDevices = 'Add the devices from this file?',
    this.selectDevices = 'Choose devices',
    this.selectAll = 'Select all',
  });

  final String settings;
  final String appearance;
  final String light;
  final String dark;
  final String themeColor;
  final String devices;
  final String exportDevices;
  final String importDevices;
  final String shareWarning;
  final String replaceFabric;
  final String mergeDevices;
  final String selectDevices;
  final String selectAll;

  static const english = ControllerChrome(
    settings: 'Settings',
    appearance: 'Appearance',
    light: 'Light',
    dark: 'Dark',
    themeColor: 'Theme color',
  );

  static ControllerChrome of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode.toLowerCase();
    return _chrome[code == 'no' ? 'nb' : code] ?? english;
  }
}

const _chrome = <String, ControllerChrome>{
  'en': ControllerChrome.english,
  'zh': ControllerChrome(
    settings: '设置',
    appearance: '外观',
    light: '浅色',
    dark: '深色',
    themeColor: '主题色',
    devices: '设备',
    exportDevices: '导出设备',
    importDevices: '导入设备',
    shareWarning: '文件里有 Fabric 根密钥。拿到文件的人可以控制这些设备。',
    replaceFabric: '这是另一个 Fabric。要换成这份设备列表吗？',
    mergeDevices: '把文件里的设备加到这台控制器？',
    selectDevices: '选择设备',
    selectAll: '全选',
  ),
  'es': ControllerChrome(
    settings: 'Ajustes',
    appearance: 'Apariencia',
    light: 'Claro',
    dark: 'Oscuro',
    themeColor: 'Color del tema',
  ),
  'fr': ControllerChrome(
    settings: 'Réglages',
    appearance: 'Apparence',
    light: 'Clair',
    dark: 'Sombre',
    themeColor: 'Couleur du thème',
  ),
  'de': ControllerChrome(
    settings: 'Einstellungen',
    appearance: 'Darstellung',
    light: 'Hell',
    dark: 'Dunkel',
    themeColor: 'Themenfarbe',
  ),
  'ja': ControllerChrome(
    settings: '設定',
    appearance: '外観',
    light: 'ライト',
    dark: 'ダーク',
    themeColor: 'テーマカラー',
  ),
  'ko': ControllerChrome(
    settings: '설정',
    appearance: '모양',
    light: '라이트',
    dark: '다크',
    themeColor: '테마 색',
  ),
  'pt': ControllerChrome(
    settings: 'Definições',
    appearance: 'Aparência',
    light: 'Claro',
    dark: 'Escuro',
    themeColor: 'Cor do tema',
  ),
  'it': ControllerChrome(
    settings: 'Impostazioni',
    appearance: 'Aspetto',
    light: 'Chiaro',
    dark: 'Scuro',
    themeColor: 'Colore del tema',
  ),
  'ru': ControllerChrome(
    settings: 'Настройки',
    appearance: 'Оформление',
    light: 'Светлая',
    dark: 'Тёмная',
    themeColor: 'Цвет темы',
  ),
  'ar': ControllerChrome(
    settings: 'الإعدادات',
    appearance: 'المظهر',
    light: 'فاتح',
    dark: 'داكن',
    themeColor: 'لون السمة',
  ),
  'hi': ControllerChrome(
    settings: 'सेटिंग्स',
    appearance: 'दिखावट',
    light: 'हल्का',
    dark: 'गहरा',
    themeColor: 'थीम रंग',
  ),
  'tr': ControllerChrome(
    settings: 'Ayarlar',
    appearance: 'Görünüm',
    light: 'Açık',
    dark: 'Koyu',
    themeColor: 'Tema rengi',
  ),
  'nl': ControllerChrome(
    settings: 'Instellingen',
    appearance: 'Weergave',
    light: 'Licht',
    dark: 'Donker',
    themeColor: 'Themakleur',
  ),
  'pl': ControllerChrome(
    settings: 'Ustawienia',
    appearance: 'Wygląd',
    light: 'Jasny',
    dark: 'Ciemny',
    themeColor: 'Kolor motywu',
  ),
  'vi': ControllerChrome(
    settings: 'Cài đặt',
    appearance: 'Giao diện',
    light: 'Sáng',
    dark: 'Tối',
    themeColor: 'Màu chủ đề',
  ),
  'id': ControllerChrome(
    settings: 'Setelan',
    appearance: 'Tampilan',
    light: 'Terang',
    dark: 'Gelap',
    themeColor: 'Warna tema',
  ),
  'bn': ControllerChrome(
    settings: 'সেটিংস',
    appearance: 'চেহারা',
    light: 'আলো',
    dark: 'গাঢ়',
    themeColor: 'থিম রং',
  ),
  'ur': ControllerChrome(
    settings: 'ترتیبات',
    appearance: 'ظاہری شکل',
    light: 'روشن',
    dark: 'گہرا',
    themeColor: 'تھیم رنگ',
  ),
  'fa': ControllerChrome(
    settings: 'تنظیمات',
    appearance: 'ظاهر',
    light: 'روشن',
    dark: 'تیره',
    themeColor: 'رنگ زمینه',
  ),
  'th': ControllerChrome(
    settings: 'การตั้งค่า',
    appearance: 'ลักษณะ',
    light: 'สว่าง',
    dark: 'มืด',
    themeColor: 'สีธีม',
  ),
  'uk': ControllerChrome(
    settings: 'Налаштування',
    appearance: 'Вигляд',
    light: 'Світла',
    dark: 'Темна',
    themeColor: 'Колір теми',
  ),
  'sv': ControllerChrome(
    settings: 'Inställningar',
    appearance: 'Utseende',
    light: 'Ljust',
    dark: 'Mörkt',
    themeColor: 'Temafärg',
  ),
  'cs': ControllerChrome(
    settings: 'Nastavení',
    appearance: 'Vzhled',
    light: 'Světlý',
    dark: 'Tmavý',
    themeColor: 'Barva motivu',
  ),
  'ro': ControllerChrome(
    settings: 'Setări',
    appearance: 'Aspect',
    light: 'Luminos',
    dark: 'Întunecat',
    themeColor: 'Culoarea temei',
  ),
  'el': ControllerChrome(
    settings: 'Ρυθμίσεις',
    appearance: 'Εμφάνιση',
    light: 'Ανοιχτό',
    dark: 'Σκούρο',
    themeColor: 'Χρώμα θέματος',
  ),
  'ms': ControllerChrome(
    settings: 'Tetapan',
    appearance: 'Penampilan',
    light: 'Cerah',
    dark: 'Gelap',
    themeColor: 'Warna tema',
  ),
  'fi': ControllerChrome(
    settings: 'Asetukset',
    appearance: 'Ulkoasu',
    light: 'Vaalea',
    dark: 'Tumma',
    themeColor: 'Teeman väri',
  ),
  'hu': ControllerChrome(
    settings: 'Beállítások',
    appearance: 'Megjelenés',
    light: 'Világos',
    dark: 'Sötét',
    themeColor: 'Témaszín',
  ),
  'da': ControllerChrome(
    settings: 'Indstillinger',
    appearance: 'Udseende',
    light: 'Lys',
    dark: 'Mørk',
    themeColor: 'Temafarve',
  ),
  'nb': ControllerChrome(
    settings: 'Innstillinger',
    appearance: 'Utseende',
    light: 'Lys',
    dark: 'Mørkt',
    themeColor: 'Temafarge',
  ),
  'he': ControllerChrome(
    settings: 'הגדרות',
    appearance: 'מראה',
    light: 'בהיר',
    dark: 'כהה',
    themeColor: 'צבע ערכת נושא',
  ),
  'ta': ControllerChrome(
    settings: 'அமைப்புகள்',
    appearance: 'தோற்றம்',
    light: 'வெளிச்சம்',
    dark: 'இருட்டு',
    themeColor: 'தீம் நிறம்',
  ),
  'te': ControllerChrome(
    settings: 'సెట్టింగ్‌లు',
    appearance: 'రూపం',
    light: 'లైట్',
    dark: 'డార్క్',
    themeColor: 'థీమ్ రంగు',
  ),
  'mr': ControllerChrome(
    settings: 'सेटिंग्ज',
    appearance: 'देखावा',
    light: 'प्रकाश',
    dark: 'गडद',
    themeColor: 'थीम रंग',
  ),
  'fil': ControllerChrome(
    settings: 'Mga setting',
    appearance: 'Anyo',
    light: 'Maliwanag',
    dark: 'Madilim',
    themeColor: 'Kulay ng tema',
  ),
  'tl': ControllerChrome(
    settings: 'Mga setting',
    appearance: 'Anyo',
    light: 'Maliwanag',
    dark: 'Madilim',
    themeColor: 'Kulay ng tema',
  ),
  'sw': ControllerChrome(
    settings: 'Mipangilio',
    appearance: 'Muonekano',
    light: 'Mwanga',
    dark: 'Giza',
    themeColor: 'Rangi ya mandhari',
  ),
  'gu': ControllerChrome(
    settings: 'સેટિંગ્સ',
    appearance: 'દેખાવ',
    light: 'હલકો',
    dark: 'ઘાટો',
    themeColor: 'થીમ રંગ',
  ),
  'kn': ControllerChrome(
    settings: 'ಸೆಟ್ಟಿಂಗ್‌ಗಳು',
    appearance: 'ನೋಟ',
    light: 'ಬೆಳಕು',
    dark: 'ಕತ್ತಲೆ',
    themeColor: 'ಥೀಮ್ ಬಣ್ಣ',
  ),
  'ml': ControllerChrome(
    settings: 'ക്രമീകരണങ്ങൾ',
    appearance: 'രൂപം',
    light: 'ഇളം',
    dark: 'ഇരുട്ട്',
    themeColor: 'തീം നിറം',
  ),
  'pa': ControllerChrome(
    settings: 'ਸੈਟਿੰਗਾਂ',
    appearance: 'ਦਿੱਖ',
    light: 'ਹਲਕਾ',
    dark: 'ਗੂੜ੍ਹਾ',
    themeColor: 'ਥੀਮ ਰੰਗ',
  ),
  'ne': ControllerChrome(
    settings: 'सेटिङ',
    appearance: 'रूप',
    light: 'उज्यालो',
    dark: 'अँध्यारो',
    themeColor: 'थिम रङ',
  ),
  'or': ControllerChrome(
    settings: 'ସେଟିଂ',
    appearance: 'ଦେଖା',
    light: 'ହାଲୁକା',
    dark: 'ଗାଢ଼',
    themeColor: 'ଥିମ୍ ରଙ୍ଗ',
  ),
  'my': ControllerChrome(
    settings: 'ဆက်တင်',
    appearance: 'ပုံစံ',
    light: 'အလင်း',
    dark: 'အမှောင်',
    themeColor: 'အပြင်အဆင်အရောင်',
  ),
  'am': ControllerChrome(
    settings: 'ቅንብሮች',
    appearance: 'ገጽታ',
    light: 'ብሩህ',
    dark: 'ጨለማ',
    themeColor: 'የገጽታ ቀለም',
  ),
  'si': ControllerChrome(
    settings: 'සැකසුම්',
    appearance: 'පෙනුම',
    light: 'දීප්ත',
    dark: 'අඳුරු',
    themeColor: 'තේමා වර්ණය',
  ),
  'km': ControllerChrome(
    settings: 'ការកំណត់',
    appearance: 'រូបរាង',
    light: 'ភ្លឺ',
    dark: 'ងងឹត',
    themeColor: 'ពណ៌ស្បែក',
  ),
};

/// Values shared with every route under [MaterialApp].
class ControllerSettings extends InheritedWidget {
  const ControllerSettings({
    super.key,
    required this.language,
    required this.themeMode,
    required this.accent,
    required this.onLanguage,
    required this.onThemeMode,
    required this.onAccent,
    required this.onExport,
    required this.onImport,
    required super.child,
  });

  final ControllerLanguage language;
  final ControllerThemeMode themeMode;
  final ControllerAccent accent;
  final ValueChanged<ControllerLanguage> onLanguage;
  final ValueChanged<ControllerThemeMode> onThemeMode;
  final ValueChanged<ControllerAccent> onAccent;
  final Future<void> Function(BuildContext context) onExport;
  final Future<void> Function(BuildContext context) onImport;

  static ControllerSettings of(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<ControllerSettings>();
    assert(settings != null, 'ControllerSettings is missing');
    return settings!;
  }

  @override
  bool updateShouldNotify(ControllerSettings oldWidget) {
    return language != oldWidget.language ||
        themeMode != oldWidget.themeMode ||
        accent != oldWidget.accent;
  }
}

ThemeData controllerTheme(Brightness brightness, Color seed) {
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
  final radius = BorderRadius.circular(16);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      extendedPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
  );
}

/// Language, theme mode, and theme color.
class ControllerSettingsPage extends StatelessWidget {
  const ControllerSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = ControllerSettings.of(context);
    final text = MatterUiText.of(context);
    final chrome = ControllerChrome.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(chrome.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            chrome.appearance,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final mode in ControllerThemeMode.values)
                  ListTile(
                    leading: Icon(switch (mode) {
                      ControllerThemeMode.system => Icons.brightness_auto,
                      ControllerThemeMode.light => Icons.light_mode_outlined,
                      ControllerThemeMode.dark => Icons.dark_mode_outlined,
                    }),
                    title: Text(switch (mode) {
                      ControllerThemeMode.system => text.followSystem,
                      ControllerThemeMode.light => chrome.light,
                      ControllerThemeMode.dark => chrome.dark,
                    }),
                    trailing: settings.themeMode == mode
                        ? Icon(Icons.check, color: scheme.primary)
                        : null,
                    onTap: () => settings.onThemeMode(mode),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            chrome.themeColor,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final accent in ControllerAccent.values)
                _ColorChoice(
                  color: accent.color,
                  selected: settings.accent == accent,
                  onTap: () => settings.onAccent(accent),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Text(chrome.devices, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.ios_share),
                  title: Text(chrome.exportDevices),
                  subtitle: Text(chrome.shareWarning),
                  onTap: () => settings.onExport(context),
                ),
                ListTile(
                  leading: const Icon(Icons.file_open_outlined),
                  title: Text(chrome.importDevices),
                  subtitle: Text(chrome.shareWarning),
                  onTap: () => settings.onImport(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text(text.language, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final language in ControllerLanguage.values)
                  ListTile(
                    title: Text(
                      language == ControllerLanguage.system
                          ? text.followSystem
                          : language.nativeName,
                    ),
                    trailing: settings.language == language
                        ? Icon(Icons.check, color: scheme.primary)
                        : null,
                    onTap: () => settings.onLanguage(language),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.onSurface
                  : Colors.transparent,
              width: 3,
            ),
          ),
          child: selected ? Icon(Icons.check, color: onColor) : null,
        ),
      ),
    );
  }
}
