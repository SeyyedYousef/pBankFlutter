import '../../../shared/network/api_client.dart';

/// Data Repository Implementation for Services Feature Slice (5 Afghan Telecoms + DABS Breshna).
class UtilitiesRepositoryImpl {
  const UtilitiesRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;

  Future<Map<String, dynamic>> executeMobileTopUp({
    required String phone,
    required int amountAfn,
    required bool isPlatinum,
  }) async {
    final res = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/utilities/topup/execute',
      data: <String, Object>{
        'phone': phone,
        'amount_afn': amountAfn,
        'is_platinum': isPlatinum,
      },
    );
    return res.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> executeBreshnaBillPayment({
    required String meterNumber,
    required int billAmountAfn,
    required bool isPlatinum,
  }) async {
    final res = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/utilities/breshna/execute',
      data: <String, Object>{
        'meter_number': meterNumber,
        'bill_amount_afn': billAmountAfn,
        'is_premium_or_platinum': isPlatinum,
      },
    );
    return res.data ?? <String, dynamic>{};
  }
}
