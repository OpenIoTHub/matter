import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Reads a Matter QR code and returns its payload.
class MatterScanPage extends StatelessWidget {
  const MatterScanPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('扫描配对码')),
      body: MobileScanner(
        onDetect: (capture) {
          final value = capture.barcodes.isEmpty
              ? null
              : capture.barcodes.first.rawValue;
          if (value == null || value.isEmpty || !context.mounted) return;
          Navigator.of(context).pop(value);
        },
      ),
    );
  }
}
