import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:matter/matter.dart';
import 'package:matter_ui/matter_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'scan_page.dart';

/// `system` follows the phone or desktop language. The other values are fixed.
enum ControllerLanguage {
  system,
  en,
  zh,
  es,
  fr,
  de,
  ja,
  ko,
  pt,
  it,
  ru,
  ar,
  hi,
  tr,
  nl,
  pl,
  vi,
  id,
  bn,
  ur,
  fa,
  th,
  uk,
  sv,
  cs,
  ro,
  el,
  ms,
  fi,
  hu,
  da,
  nb,
  he,
  ta,
  te,
  mr,
  fil,
  sw,
  gu,
  kn,
  ml,
  pa,
  ne,
  or,
  my,
  am,
  si,
  km;

  static ControllerLanguage parse(String? value) => switch (value) {
    'en' => ControllerLanguage.en,
    'zh' => ControllerLanguage.zh,
    'es' => ControllerLanguage.es,
    'fr' => ControllerLanguage.fr,
    'de' => ControllerLanguage.de,
    'ja' => ControllerLanguage.ja,
    'ko' => ControllerLanguage.ko,
    'pt' => ControllerLanguage.pt,
    'it' => ControllerLanguage.it,
    'ru' => ControllerLanguage.ru,
    'ar' => ControllerLanguage.ar,
    'hi' => ControllerLanguage.hi,
    'tr' => ControllerLanguage.tr,
    'nl' => ControllerLanguage.nl,
    'pl' => ControllerLanguage.pl,
    'vi' => ControllerLanguage.vi,
    'id' => ControllerLanguage.id,
    'bn' => ControllerLanguage.bn,
    'ur' => ControllerLanguage.ur,
    'fa' => ControllerLanguage.fa,
    'th' => ControllerLanguage.th,
    'uk' => ControllerLanguage.uk,
    'sv' => ControllerLanguage.sv,
    'cs' => ControllerLanguage.cs,
    'ro' => ControllerLanguage.ro,
    'el' => ControllerLanguage.el,
    'ms' => ControllerLanguage.ms,
    'fi' => ControllerLanguage.fi,
    'hu' => ControllerLanguage.hu,
    'da' => ControllerLanguage.da,
    'nb' || 'no' => ControllerLanguage.nb,
    'he' => ControllerLanguage.he,
    'ta' => ControllerLanguage.ta,
    'te' => ControllerLanguage.te,
    'mr' => ControllerLanguage.mr,
    'fil' || 'tl' => ControllerLanguage.fil,
    'sw' => ControllerLanguage.sw,
    'gu' => ControllerLanguage.gu,
    'kn' => ControllerLanguage.kn,
    'ml' => ControllerLanguage.ml,
    'pa' => ControllerLanguage.pa,
    'ne' => ControllerLanguage.ne,
    'or' => ControllerLanguage.or,
    'my' => ControllerLanguage.my,
    'am' => ControllerLanguage.am,
    'si' => ControllerLanguage.si,
    'km' => ControllerLanguage.km,
    _ => ControllerLanguage.system,
  };

  Locale? get locale => switch (this) {
    ControllerLanguage.system => null,
    ControllerLanguage.en => const Locale('en'),
    ControllerLanguage.zh => const Locale('zh'),
    ControllerLanguage.es => const Locale('es'),
    ControllerLanguage.fr => const Locale('fr'),
    ControllerLanguage.de => const Locale('de'),
    ControllerLanguage.ja => const Locale('ja'),
    ControllerLanguage.ko => const Locale('ko'),
    ControllerLanguage.pt => const Locale('pt'),
    ControllerLanguage.it => const Locale('it'),
    ControllerLanguage.ru => const Locale('ru'),
    ControllerLanguage.ar => const Locale('ar'),
    ControllerLanguage.hi => const Locale('hi'),
    ControllerLanguage.tr => const Locale('tr'),
    ControllerLanguage.nl => const Locale('nl'),
    ControllerLanguage.pl => const Locale('pl'),
    ControllerLanguage.vi => const Locale('vi'),
    ControllerLanguage.id => const Locale('id'),
    ControllerLanguage.bn => const Locale('bn'),
    ControllerLanguage.ur => const Locale('ur'),
    ControllerLanguage.fa => const Locale('fa'),
    ControllerLanguage.th => const Locale('th'),
    ControllerLanguage.uk => const Locale('uk'),
    ControllerLanguage.sv => const Locale('sv'),
    ControllerLanguage.cs => const Locale('cs'),
    ControllerLanguage.ro => const Locale('ro'),
    ControllerLanguage.el => const Locale('el'),
    ControllerLanguage.ms => const Locale('ms'),
    ControllerLanguage.fi => const Locale('fi'),
    ControllerLanguage.hu => const Locale('hu'),
    ControllerLanguage.da => const Locale('da'),
    ControllerLanguage.nb => const Locale('nb'),
    ControllerLanguage.he => const Locale('he'),
    ControllerLanguage.ta => const Locale('ta'),
    ControllerLanguage.te => const Locale('te'),
    ControllerLanguage.mr => const Locale('mr'),
    ControllerLanguage.fil => const Locale('fil'),
    ControllerLanguage.sw => const Locale('sw'),
    ControllerLanguage.gu => const Locale('gu'),
    ControllerLanguage.kn => const Locale('kn'),
    ControllerLanguage.ml => const Locale('ml'),
    ControllerLanguage.pa => const Locale('pa'),
    ControllerLanguage.ne => const Locale('ne'),
    ControllerLanguage.or => const Locale('or'),
    ControllerLanguage.my => const Locale('my'),
    ControllerLanguage.am => const Locale('am'),
    ControllerLanguage.si => const Locale('si'),
    ControllerLanguage.km => const Locale('km'),
  };

  /// Name shown in the language menu, in that language.
  String get nativeName => switch (this) {
    ControllerLanguage.system => '',
    ControllerLanguage.en => 'English',
    ControllerLanguage.zh => '中文',
    ControllerLanguage.es => 'Español',
    ControllerLanguage.fr => 'Français',
    ControllerLanguage.de => 'Deutsch',
    ControllerLanguage.ja => '日本語',
    ControllerLanguage.ko => '한국어',
    ControllerLanguage.pt => 'Português',
    ControllerLanguage.it => 'Italiano',
    ControllerLanguage.ru => 'Русский',
    ControllerLanguage.ar => 'العربية',
    ControllerLanguage.hi => 'हिन्दी',
    ControllerLanguage.tr => 'Türkçe',
    ControllerLanguage.nl => 'Nederlands',
    ControllerLanguage.pl => 'Polski',
    ControllerLanguage.vi => 'Tiếng Việt',
    ControllerLanguage.id => 'Bahasa Indonesia',
    ControllerLanguage.bn => 'বাংলা',
    ControllerLanguage.ur => 'اردو',
    ControllerLanguage.fa => 'فارسی',
    ControllerLanguage.th => 'ไทย',
    ControllerLanguage.uk => 'Українська',
    ControllerLanguage.sv => 'Svenska',
    ControllerLanguage.cs => 'Čeština',
    ControllerLanguage.ro => 'Română',
    ControllerLanguage.el => 'Ελληνικά',
    ControllerLanguage.ms => 'Bahasa Melayu',
    ControllerLanguage.fi => 'Suomi',
    ControllerLanguage.hu => 'Magyar',
    ControllerLanguage.da => 'Dansk',
    ControllerLanguage.nb => 'Norsk',
    ControllerLanguage.he => 'עברית',
    ControllerLanguage.ta => 'தமிழ்',
    ControllerLanguage.te => 'తెలుగు',
    ControllerLanguage.mr => 'मराठी',
    ControllerLanguage.fil => 'Filipino',
    ControllerLanguage.sw => 'Kiswahili',
    ControllerLanguage.gu => 'ગુજરાતી',
    ControllerLanguage.kn => 'ಕನ್ನಡ',
    ControllerLanguage.ml => 'മലയാളം',
    ControllerLanguage.pa => 'ਪੰਜਾਬੀ',
    ControllerLanguage.ne => 'नेपाली',
    ControllerLanguage.or => 'ଓଡ଼ିଆ',
    ControllerLanguage.my => 'မြန်မာ',
    ControllerLanguage.am => 'አማርኛ',
    ControllerLanguage.si => 'සිංහල',
    ControllerLanguage.km => 'ខ្មែរ',
  };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final storage = FileMatterStorage('${support.path}/matter.json');
  final saved = await storage.read();
  final directory = saved == null
      ? MatterDirectory.create()
      : MatterDirectory.decode(saved);
  final link = await LocalMatterLink.open();
  final controller = MatterController(fabric: directory.fabric, link: link);
  final languageFile = File('${support.path}/language');
  final language = ControllerLanguage.parse(
    await languageFile.exists() ? await languageFile.readAsString() : null,
  );
  runApp(
    MatterDevicesApp(
      storage: storage,
      languageFile: languageFile,
      directory: directory,
      controller: controller,
      link: link,
      language: language,
    ),
  );
}

class MatterDevicesApp extends StatefulWidget {
  const MatterDevicesApp({
    super.key,
    required this.storage,
    required this.languageFile,
    required this.directory,
    required this.controller,
    required this.link,
    required this.language,
  });

  final FileMatterStorage storage;
  final File languageFile;
  final MatterDirectory directory;
  final MatterController controller;
  final LocalMatterLink link;
  final ControllerLanguage language;

  @override
  State<MatterDevicesApp> createState() => _MatterDevicesAppState();
}

class _MatterDevicesAppState extends State<MatterDevicesApp> {
  late ControllerLanguage _language = widget.language;

  Future<void> _setLanguage(ControllerLanguage language) async {
    setState(() => _language = language);
    await widget.languageFile.writeAsString(language.name);
  }

  @override
  void dispose() {
    unawaited(widget.controller.close());
    unawaited(widget.link.close());
    super.dispose();
  }

  Future<void> _save() async {
    await widget.storage.write(widget.directory.encode());
    if (mounted) setState(() {});
  }

  void _remember(MatterNodeRecord record) {
    widget.directory.devices.removeWhere(
      (item) => item.nodeId == record.nodeId,
    );
    widget.directory.devices.add(record);
  }

  Future<MatterNodeRecord> _commission(
    MatterPairingCode code,
    void Function(CommissioningStage stage) onProgress, {
    MatterDiscoveredDevice? device,
  }) async {
    final added = await widget.controller.commission(
      code,
      device: device,
      onProgress: onProgress,
    );
    return matterNodeRecord(device: added.device, node: added.node);
  }

  void _open(BuildContext context, MatterNodeRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MatterNodePage(
          controller: widget.controller,
          record: record,
          onRename: (name) async {
            _remember(record.copyWith(name: name));
            await _save();
          },
          onRemove: () async {
            widget.directory.devices.removeWhere(
              (item) => item.nodeId == record.nodeId,
            );
            await _save();
          },
        ),
      ),
    );
  }

  Future<void> _discover(BuildContext context) async {
    final selection = await Navigator.of(context).push<MatterDiscoverSelection>(
      MaterialPageRoute(
        builder: (context) => MatterDiscoverPage(
          directory: widget.directory,
          discover: () =>
              widget.controller.discover(timeout: const Duration(seconds: 4)),
          commission: (device, code, onProgress) => _commission(
            MatterPairingCode.parse(code),
            onProgress,
            device: device,
          ),
        ),
      ),
    );
    if (selection == null || !context.mounted) return;
    if (selection.openExisting) {
      _open(context, selection.record);
      return;
    }
    _remember(selection.record);
    await _save();
  }

  Future<void> _manual(BuildContext context, {String initialCode = ''}) async {
    final record = await Navigator.of(context).push<MatterNodeRecord>(
      MaterialPageRoute(
        builder: (context) => MatterCommissionPage(
          initialCode: initialCode,
          commission: (code, onProgress) =>
              _commission(MatterPairingCode.parse(code), onProgress),
        ),
      ),
    );
    if (record == null) return;
    _remember(record);
    await _save();
  }

  Future<void> _scan(BuildContext context) async {
    final code = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const MatterScanPage()));
    if (code == null || !context.mounted) return;
    await _manual(context, initialCode: code);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Matter Devices Controller',
      locale: _language.locale,
      localizationsDelegates: MatterUiLocalizations.delegates,
      supportedLocales: MatterUiLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          final text = MatterUiText.of(context);
          return MatterHomePage(
            controller: widget.controller,
            directory: widget.directory,
            onDirectoryChanged: (_) => _save(),
            title: 'Matter Devices Controller',
            actions: [
              PopupMenuButton<ControllerLanguage>(
                tooltip: text.language,
                icon: const Icon(Icons.language),
                onSelected: _setLanguage,
                itemBuilder: (context) => [
                  CheckedPopupMenuItem(
                    value: ControllerLanguage.system,
                    checked: _language == ControllerLanguage.system,
                    child: Text(text.followSystem),
                  ),
                  CheckedPopupMenuItem(
                    value: ControllerLanguage.en,
                    checked: _language == ControllerLanguage.en,
                    child: const Text('English'),
                  ),
                  CheckedPopupMenuItem(
                    value: ControllerLanguage.zh,
                    checked: _language == ControllerLanguage.zh,
                    child: const Text('中文'),
                  ),
                  for (final language in const [
                    ControllerLanguage.es,
                    ControllerLanguage.fr,
                    ControllerLanguage.de,
                    ControllerLanguage.ja,
                    ControllerLanguage.ko,
                    ControllerLanguage.pt,
                    ControllerLanguage.it,
                    ControllerLanguage.ru,
                    ControllerLanguage.ar,
                    ControllerLanguage.hi,
                    ControllerLanguage.tr,
                    ControllerLanguage.nl,
                    ControllerLanguage.pl,
                    ControllerLanguage.vi,
                    ControllerLanguage.id,
                    ControllerLanguage.bn,
                    ControllerLanguage.ur,
                    ControllerLanguage.fa,
                    ControllerLanguage.th,
                    ControllerLanguage.uk,
                    ControllerLanguage.sv,
                    ControllerLanguage.cs,
                    ControllerLanguage.ro,
                    ControllerLanguage.el,
                    ControllerLanguage.ms,
                    ControllerLanguage.fi,
                    ControllerLanguage.hu,
                    ControllerLanguage.da,
                    ControllerLanguage.nb,
                    ControllerLanguage.he,
                    ControllerLanguage.ta,
                    ControllerLanguage.te,
                    ControllerLanguage.mr,
                    ControllerLanguage.fil,
                    ControllerLanguage.sw,
                    ControllerLanguage.gu,
                    ControllerLanguage.kn,
                    ControllerLanguage.ml,
                    ControllerLanguage.pa,
                    ControllerLanguage.ne,
                    ControllerLanguage.or,
                    ControllerLanguage.my,
                    ControllerLanguage.am,
                    ControllerLanguage.si,
                    ControllerLanguage.km,
                  ])
                    CheckedPopupMenuItem(
                      value: language,
                      checked: _language == language,
                      child: Text(language.nativeName),
                    ),
                ],
              ),
              IconButton(
                tooltip: text.discover,
                onPressed: () => _discover(context),
                icon: const Icon(Icons.wifi_find),
              ),
              IconButton(
                tooltip: text.scanQr,
                onPressed: () => _scan(context),
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ],
          );
        },
      ),
    );
  }
}
