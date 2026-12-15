import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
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
  late MatterDirectory _directory = widget.directory;
  late MatterController _controller = widget.controller;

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
    unawaited(_controller.close());
    unawaited(widget.link.close());
    super.dispose();
  }

  Future<void> _save() async {
    await widget.storage.write(_directory.encode());
    if (mounted) setState(() {});
  }

  void _remember(MatterNodeRecord record) {
    _directory.devices.removeWhere((item) => item.nodeId == record.nodeId);
    _directory.devices.add(record);
  }

  void _open(BuildContext context, MatterNodeRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MatterNodePage(
          controller: _controller,
          record: record,
          onRename: (name) async {
            _remember(record.copyWith(name: name));
            await _save();
          },
          onRemove: () async {
            _directory.devices.removeWhere(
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
          directory: _directory,
          controller: _controller,
          discover: () =>
              _controller.discover(timeout: const Duration(seconds: 4)),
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
          controller: _controller,
          initialCode: initialCode,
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

  Future<void> _export(BuildContext context) async {
    final chrome = ControllerChrome.of(context);
    final text = MatterUiText.of(context);
    if (_directory.devices.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(text.noDevices)));
      return;
    }
    final chosen = await _chooseDevices(
      context,
      devices: _directory.devices,
      title: chrome.exportDevices,
      message: chrome.shareWarning,
      action: chrome.exportDevices,
    );
    if (chosen == null) return;
    await FilePicker.saveFile(
      fileName: 'matter-devices.json',
      bytes: utf8.encode(
        MatterDeviceShare.encode(
          MatterDirectory(fabric: _directory.fabric, devices: chosen),
          preferences: {
            'language': _language.name,
            'themeMode': _themeMode.name,
            'accent': _accent.name,
          },
        ),
      ),
      mimeType: 'application/json',
      dialogTitle: chrome.exportDevices,
      darwinOptions: const DarwinOptions(saveExtensions: ['json']),
      windowsOptions: const WindowsOptions(saveExtensions: ['json']),
      linuxOptions: const LinuxOptions(saveExtensions: ['json']),
    );
  }

  Future<void> _import(BuildContext context) async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null || !context.mounted) return;
    final MatterDeviceShare share;
    try {
      share = MatterDeviceShare.decode(utf8.decode(await picked.readAsBytes()));
    } on FormatException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
      return;
    }
    if (!context.mounted) return;
    final chrome = ControllerChrome.of(context);
    if (share.devices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(MatterUiText.of(context).noDevices)),
      );
      return;
    }
    final preview = share.apply(_directory);
    final chosen = await _chooseDevices(
      context,
      devices: share.devices,
      title: chrome.importDevices,
      message:
          '${preview.replacesFabric ? chrome.replaceFabric : chrome.mergeDevices}\n\n${chrome.shareWarning}',
      action: chrome.importDevices,
    );
    if (chosen == null || !context.mounted) return;
    final plan = share.apply(
      _directory,
      nodeIds: {for (final device in chosen) device.nodeId},
    );
    final previous = _controller;
    if (plan.replacesFabric) {
      _controller = MatterController(
        fabric: plan.directory.fabric,
        link: widget.link,
      );
    }
    _directory = plan.directory;
    await _save();
    final language = plan.preferences['language'];
    if (language != null) {
      await _setLanguage(ControllerLanguage.parse(language));
    }
    final mode = plan.preferences['themeMode'];
    if (mode != null) {
      await _setThemeMode(ControllerThemeMode.parse(mode));
    }
    final accent = plan.preferences['accent'];
    if (accent != null) {
      await _setAccent(ControllerAccent.parse(accent));
    }
    if (plan.replacesFabric) {
      await previous.close();
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(chrome.importDevices)));
  }

  Future<List<MatterNodeRecord>?> _chooseDevices(
    BuildContext context, {
    required List<MatterNodeRecord> devices,
    required String title,
    required String message,
    required String action,
  }) {
    final selected = {for (final device in devices) device.nodeId};
    return showDialog<List<MatterNodeRecord>>(
      context: context,
      builder: (context) {
        final chrome = ControllerChrome.of(context);
        return StatefulBuilder(
          builder: (context, setState) {
            final all = selected.length == devices.length;
            return AlertDialog(
              title: Text(title),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(message),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      value: all,
                      title: Text(chrome.selectAll),
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (value) {
                        setState(() {
                          selected
                            ..clear()
                            ..addAll([
                              if (value ?? false)
                                for (final device in devices) device.nodeId,
                            ]);
                        });
                      },
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final device in devices)
                            CheckboxListTile(
                              value: selected.contains(device.nodeId),
                              title: Text(
                                device.name.isEmpty ? device.key : device.name,
                              ),
                              subtitle: Text(
                                [
                                  if (device.productName.isNotEmpty)
                                    device.productName,
                                  device.key,
                                ].join(' · '),
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (value) {
                                setState(() {
                                  if (value ?? false) {
                                    selected.add(device.nodeId);
                                  } else {
                                    selected.remove(device.nodeId);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(MatterUiText.of(context).cancel),
                ),
                FilledButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(context, [
                          for (final device in devices)
                            if (selected.contains(device.nodeId)) device,
                        ]),
                  child: Text(action),
                ),
              ],
            );
          },
        );
      },
    );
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
        onExport: _export,
        onImport: _import,
        child: child ?? const SizedBox.shrink(),
      ),
      home: Builder(
        builder: (context) {
          final text = MatterUiText.of(context);
          return MatterHomePage(
            controller: _controller,
            directory: _directory,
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
