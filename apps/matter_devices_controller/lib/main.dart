import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:matter/matter.dart';
import 'package:matter_ui/matter_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'language.dart';
import 'scan_page.dart';
import 'settings_page.dart';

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
  final appearanceFile = File('${support.path}/appearance');
  final appearance = ControllerAppearance.parse(
    await appearanceFile.exists() ? await appearanceFile.readAsString() : null,
  );
  runApp(
    MatterDevicesApp(
      storage: storage,
      languageFile: languageFile,
      appearanceFile: appearanceFile,
      directory: directory,
      controller: controller,
      link: link,
      language: language,
      appearance: appearance,
    ),
  );
}

class MatterDevicesApp extends StatefulWidget {
  const MatterDevicesApp({
    super.key,
    required this.storage,
    required this.languageFile,
    required this.appearanceFile,
    required this.directory,
    required this.controller,
    required this.link,
    required this.language,
    required this.appearance,
  });

  final FileMatterStorage storage;
  final File languageFile;
  final File appearanceFile;
  final MatterDirectory directory;
  final MatterController controller;
  final LocalMatterLink link;
  final ControllerLanguage language;
  final ControllerAppearance appearance;

  @override
  State<MatterDevicesApp> createState() => _MatterDevicesAppState();
}

class _MatterDevicesAppState extends State<MatterDevicesApp> {
  late ControllerLanguage _language = widget.language;
  late ControllerThemeMode _themeMode = widget.appearance.mode;
  late ControllerAccent _accent = widget.appearance.accent;

  Future<void> _setLanguage(ControllerLanguage language) async {
    setState(() => _language = language);
    await widget.languageFile.writeAsString(language.name);
  }

  Future<void> _setThemeMode(ControllerThemeMode mode) async {
    setState(() => _themeMode = mode);
    await _writeAppearance();
  }

  Future<void> _setAccent(ControllerAccent accent) async {
    setState(() => _accent = accent);
    await _writeAppearance();
  }

  Future<void> _writeAppearance() {
    return widget.appearanceFile.writeAsString(
      ControllerAppearance(mode: _themeMode, accent: _accent).encode(),
    );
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
      localeListResolutionCallback: MatterUiLocalizations.resolve,
      localizationsDelegates: MatterUiLocalizations.delegates,
      supportedLocales: MatterUiLocalizations.supportedLocales,
      theme: controllerTheme(Brightness.light, _accent.color),
      darkTheme: controllerTheme(Brightness.dark, _accent.color),
      themeMode: _themeMode.material,
      builder: (context, child) => ControllerSettings(
        language: _language,
        themeMode: _themeMode,
        accent: _accent,
        onLanguage: _setLanguage,
        onThemeMode: _setThemeMode,
        onAccent: _setAccent,
        child: child ?? const SizedBox.shrink(),
      ),
      home: Builder(
        builder: (context) {
          final text = MatterUiText.of(context);
          return MatterHomePage(
            controller: widget.controller,
            directory: widget.directory,
            onDirectoryChanged: (_) => _save(),
            title: 'Matter Devices Controller',
            actions: [
              IconButton(
                tooltip: text.discover,
                onPressed: () => _discover(context),
                icon: const Icon(Icons.wifi_find_outlined),
              ),
              IconButton(
                tooltip: text.scanQr,
                onPressed: () => _scan(context),
                icon: const Icon(Icons.qr_code_scanner),
              ),
              IconButton(
                tooltip: ControllerChrome.of(context).settings,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ControllerSettingsPage(),
                    ),
                  );
                },
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          );
        },
      ),
    );
  }
}
