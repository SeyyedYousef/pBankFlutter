import '../../../shared/network/api_client.dart';

/// Data Repository Implementation for White Card Feature Slice (`/v1/cards/white/link` & `/freeze`).
class WhiteCardRepositoryImpl {
  const WhiteCardRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;

  Future<Map<String, dynamic>> linkWhiteCard({
    required String pan16Digits,
    required String pin4Digits,
  }) async {
    final res = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/cards/white/link',
      data: <String, Object>{
        'pan': pan16Digits,
        'pin': pin4Digits,
      },
    );
    return res.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> setCardFreezeState({
    required String cardIdUuidV7,
    required bool freeze,
  }) async {
    final res = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/cards/white/$cardIdUuidV7/freeze',
      data: <String, Object>{'freeze': freeze},
    );
    return res.data ?? <String, dynamic>{};
  }
}
