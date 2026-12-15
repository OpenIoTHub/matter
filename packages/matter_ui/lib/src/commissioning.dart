import 'package:matter/matter.dart';

import 'discover.dart';

/// Why standard onboarding stopped before a device joined the fabric.
enum MatterOnboardingIssue {
  /// The text is not an 11-digit code, a 21-digit code, or an `MT:` payload.
  invalidCode,

  /// Discovery found nothing, and the payload does not advertise the local network.
  notOnNetwork,
}

/// Onboarding could not start or finish for [issue].
class MatterOnboardingException implements Exception {
  const MatterOnboardingException(this.issue);

  final MatterOnboardingIssue issue;

  @override
  String toString() => 'MatterOnboardingException(${issue.name})';
}

/// Standard Matter onboarding over the local IP network.
///
/// Core Spec §5.1 parses the QR payload or manual pairing code. §5.5 then
/// finds the commissionable device by discriminator and runs PASE, attestation,
/// operational credentials, and commissioning complete. Bluetooth-only and
/// Soft-AP payloads are still attempted on the current network; a miss is
/// reported as [MatterOnboardingIssue.notOnNetwork].
class MatterStandardCommissioning {
  const MatterStandardCommissioning._();

  static Future<MatterNodeRecord> commission({
    required MatterController controller,
    required String payload,
    MatterDiscoveredDevice? device,
    void Function(CommissioningStage stage)? onProgress,
    Duration discoveryTimeout = const Duration(seconds: 10),
  }) async {
    final MatterPairingCode code;
    try {
      code = MatterPairingCode.parse(payload);
    } on FormatException {
      throw const MatterOnboardingException(MatterOnboardingIssue.invalidCode);
    }
    try {
      final added = await controller.commission(
        code,
        device: device,
        onProgress: onProgress,
        discoveryTimeout: discoveryTimeout,
      );
      return matterNodeRecord(device: added.device, node: added.node);
    } on MatterDeviceNotFoundException {
      final capabilities = code.discoveryCapabilities;
      if (capabilities != null && (capabilities & 4) == 0) {
        throw const MatterOnboardingException(
          MatterOnboardingIssue.notOnNetwork,
        );
      }
      rethrow;
    }
  }
}
