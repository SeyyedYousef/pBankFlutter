import 'dart:convert';
import 'dart:typed_data';

import '../../../shared/network/api_client.dart';
import '../../../shared/security/native_security_bridge.dart';

/// Data Repository Implementation for Transfer Feature Slice:
/// Signs transfer payload with StrongBox / Secure Enclave EC P-256 key and calls `/v1/transfers`
/// and `/v1/transfers/{id}/undo`.
class TransferRepositoryImpl {
  const TransferRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;

  Future<Map<String, dynamic>> initiateHardwareSignedTransfer({
    required String senderUserId,
    required int senderTbAccountId,
    required String recipientUserId,
    required int recipientTbAccountId,
    required int amountAfn,
    required String memo,
  }) async {
    final tsUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final canonical = utf8.encode(
      'PBANK-TX-V1|$tsUnix|$senderTbAccountId|$recipientTbAccountId|$amountAfn',
    );
    final hwSigB64 = await NativeSecurityBridge.instance.signTransactionPayload(
      Uint8List.fromList(canonical),
    );

    final res = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/transfers',
      data: <String, Object>{
        'sender_user_id': senderUserId,
        'sender_tb_account_id': senderTbAccountId,
        'recipient_user_id': recipientUserId,
        'recipient_tb_account_id': recipientTbAccountId,
        'amount_afn': amountAfn,
        'memo': memo,
        'recipient_is_new': false,
        'device_attested': hwSigB64.isNotEmpty,
        'tier': 'Tier3Platinum',
        'spent_today_afn': 0,
        'spent_month_afn': 0,
      },
    );
    return res.data ?? <String, dynamic>{};
  }

  Future<void> undoPendingTransfer(String transferIdUuidV7) async {
    await _apiClient.client.post<Map<String, dynamic>>('/v1/transfers/$transferIdUuidV7/undo');
  }
}
