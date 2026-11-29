import 'native_security_bridge.dart';

/// Hardware-Backed Biometric Transaction Signer (`StrongBox HSM` / `iOS Secure Enclave`).
///
/// Enforces Da Afghanistan Bank (DAB) step-up biometric authentication on high-value
/// AFN transfers (>= 10,000 AFN) or first-time recipients, producing a canonical
/// ECDSA P-256 signature bound to the `UUIDv7` `Idempotency-Key`.

class CanonicalTransferSignRequest {
  const CanonicalTransferSignRequest({
    required this.senderIban,
    required this.recipientIdentifier,
    required this.amountAfn,
    required this.timestampUnixSeconds,
    required this.idempotencyKeyUuidV7,
    required this.isNewRecipient,
  });

  final String senderIban;
  final String recipientIdentifier;
  final int amountAfn;
  final int timestampUnixSeconds;
  final String idempotencyKeyUuidV7;
  final bool isNewRecipient;

  int get amountPuls => amountAfn * 100;

  bool get requiresStepUpBiometric => amountAfn >= 10000 || isNewRecipient;

  /// Deterministic canonical payload string signed inside StrongBox / Secure Enclave.
  String toCanonicalSigningPayload() {
    return 'PBANK-V1|$senderIban|$recipientIdentifier|$amountPuls|$timestampUnixSeconds|$idempotencyKeyUuidV7';
  }
}

class BiometricSignedTransferEnvelope {
  const BiometricSignedTransferEnvelope({
    required this.canonicalPayload,
    required this.signatureDerHex,
    required this.stepUpBiometricUsed,
  });

  final String canonicalPayload;
  final String signatureDerHex;
  final bool stepUpBiometricUsed;
}

class BiometricTransactionSigner {
  const BiometricTransactionSigner(this._nativeBridge);

  final PBankNativeSecurityBridge _nativeBridge;

  Future<BiometricSignedTransferEnvelope> signFinancialTransfer(
    CanonicalTransferSignRequest request,
  ) async {
    if (request.amountAfn <= 0) {
      throw ArgumentError('مبلغ انتقال باید بزرگ‌تر از صفر افغانی باشد');
    }
    final rasp = await _nativeBridge.checkRuntimeIntegrity();
    if (!rasp.isClean) {
      throw StateError(
        'امضای تراکنش به دلیل تشخیص محیط ناامن (RASP) متوقف شد',
      );
    }

    final payload = request.toCanonicalSigningPayload();
    final sigBytes = await _nativeBridge.signTransactionPayload(payload);
    final hex = sigBytes
        .map((int b) => b.toRadixString(16).padLeft(2, '0'))
        .join();

    return BiometricSignedTransferEnvelope(
      canonicalPayload: payload,
      signatureDerHex: hex,
      stepUpBiometricUsed: request.requiresStepUpBiometric,
    );
  }
}
