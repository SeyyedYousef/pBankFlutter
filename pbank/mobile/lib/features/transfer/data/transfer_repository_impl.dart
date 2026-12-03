import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../shared/network/api_client.dart';
import '../../../shared/security/biometric_transaction_signer.dart';
import '../../../shared/security/native_security_bridge.dart';

/// Data Repository Implementation for Transfer Feature Slice:
/// Signs canonical transfer payload with StrongBox / Secure Enclave EC P-256 key (`X-PBank-Device-Sig`)
/// and dispatches idempotent `/v1/transfers` and `/v1/transfers/{id}/undo` requests.
class TransferRepositoryImpl {
  const TransferRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;
  static const Uuid _uuid = Uuid();

  Future<Map<String, Object?>> initiateHardwareSignedTransfer({
    required int senderTbAccountId,
    required String recipientUserId,
    required int recipientTbAccountId,
    required int amountAfn,
    required String memo,
    bool isNewRecipient = false,
  }) async {
    final idemKey = _uuid.v7();
    final nowEpochMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final signer = BiometricTransactionSigner(NativeSecurityBridge.instance);

    final envelope = await signer.signFinancialTransfer(
      CanonicalTransferSignRequest(
        idempotencyKey: idemKey,
        senderAccountId: senderTbAccountId.toString(),
        recipientAccountId: recipientTbAccountId.toString(),
        amountPuls: amountAfn * 100,
        timestampEpochMs: nowEpochMs,
        isNewRecipient: isNewRecipient,
      ),
    );

    final res = await _apiClient.client.post<Map<String, Object?>>(
      '/v1/transfers',
      options: Options(
        headers: <String, Object>{
          'Idempotency-Key': idemKey,
          'X-PBank-Timestamp': (nowEpochMs ~/ 1000).toString(),
          'X-PBank-Device-Sig': envelope.signatureBase64,
        },
      ),
      data: <String, Object>{
        'recipient_user_id': recipientUserId,
        'recipient_tb_account_id': recipientTbAccountId,
        'amount_afn': amountAfn,
        'memo': memo,
        'recipient_is_new': isNewRecipient,
      },
    );
    return res.data ?? <String, Object?>{};
  }

  Future<void> undoPendingTransfer(String transferIdUuidV7) async {
    await _apiClient.client.post<Map<String, Object?>>('/v1/transfers/$transferIdUuidV7/undo');
  }
}
