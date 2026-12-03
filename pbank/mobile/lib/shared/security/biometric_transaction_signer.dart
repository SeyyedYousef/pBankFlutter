import 'dart:convert';
import 'dart:typed_data';

import 'native_security_bridge.dart';

/// Hardware-Backed Biometric Transaction Signer (`StrongBox HSM` / `iOS Secure Enclave`).
///
/// Enforces Da Afghanistan Bank (DAB) step-up biometric authentication on high-value
/// AFN transfers (>= 10,000 AFN) or first-time recipients, producing a canonical
/// ECDSA P-256 signature bound to the `UUIDv7` `Idempotency-Key`.
class CanonicalTransferSignRequest {
  const CanonicalTransferSignRequest({
    required this.idempotencyKey,
    required this.senderAccountId,
    required this.recipientAccountId,
    required this.amountPuls,
    required this.timestampEpochMs,
    this.isNewRecipient = false,
  });

  final String idempotencyKey;
  final String senderAccountId;
  final String recipientAccountId;
  final int amountPuls;
  final int timestampEpochMs;
  final bool isNewRecipient;

  int get amountAfn => amountPuls ~/ 100;

  bool get requiresStepUpBiometric => amountAfn >= 10000 || isNewRecipient;

  /// Deterministic pipe-delimited canonical string verified on the backend.
  String toCanonicalString() {
    return 'PBANK_TX_V1|$idempotencyKey|$senderAccountId|$recipientAccountId|$amountPuls|$timestampEpochMs';
  }

  /// Canonical message aligned with `backend/src/platform/device_crypto.rs::build_canonical_transfer_signing_message`.
  String toBackendWirePayload() {
    final tsSecs = timestampEpochMs ~/ 1000;
    return 'PBANK-TX-V1|$idempotencyKey|$tsSecs|$senderAccountId|$recipientAccountId|$amountAfn';
  }
}

class BiometricSignedTransferEnvelope {
  const BiometricSignedTransferEnvelope({
    required this.canonicalPayload,
    required this.signatureBase64,
    required this.stepUpBiometricUsed,
  });

  final String canonicalPayload;
  final String signatureBase64;
  final bool stepUpBiometricUsed;
}

class BiometricTransactionSigner {
  const BiometricTransactionSigner(this._nativeBridge);

  final NativeSecurityBridge _nativeBridge;

  Future<BiometricSignedTransferEnvelope> signFinancialTransfer(
    CanonicalTransferSignRequest request,
  ) async {
    if (request.amountPuls <= 0) {
      throw ArgumentError('مبلغ انتقال باید بزرگ‌تر از صفر افغانی باشد');
    }
    final rasp = await _nativeBridge.checkRuntimeIntegrity();
    if (!rasp.isClean) {
      throw StateError(
        'امضای تراکنش به دلیل تشخیص محیط ناامن (RASP) متوقف شد',
      );
    }

    if (request.requiresStepUpBiometric) {
      final bioOk = await _nativeBridge.authenticateBiometric(
        'برای تأیید انتقال ${request.amountAfn} افغانی هویت خود را تأیید کنید',
      );
      if (!bioOk) {
        throw StateError('تأیید بیومتریک توسط کاربر لغو شد');
      }
    }

    final payload = request.toBackendWirePayload();
    final sigBase64 = await _nativeBridge.signTransactionPayload(
      Uint8List.fromList(utf8.encode(payload)),
    );

    return BiometricSignedTransferEnvelope(
      canonicalPayload: payload,
      signatureBase64: sigBase64,
      stepUpBiometricUsed: request.requiresStepUpBiometric,
    );
  }
}
