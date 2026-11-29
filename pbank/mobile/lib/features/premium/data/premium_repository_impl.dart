import '../../../shared/network/api_client.dart';
import '../domain/premium_plan_usecase.dart';

/// Data Repository Implementation for Premium Feature Slice (`/v1/premium/activate`).
class PremiumRepositoryImpl {
  const PremiumRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;

  Future<Map<String, dynamic>> activatePlan({
    required int userTbAccountId,
    required PremiumTierPlan plan,
    String? requestedAlias,
  }) async {
    final planCode = switch (plan) {
      PremiumTierPlan.monthly => 'Monthly',
      PremiumTierPlan.sixMonth => 'SixMonth',
      PremiumTierPlan.annual => 'Annual',
    };
    final res = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/premium/activate',
      data: <String, Object?>{
        'user_tb_account_id': userTbAccountId,
        'plan': planCode,
        'requested_alias': requestedAlias,
      },
    );
    return res.data ?? <String, dynamic>{};
  }
}
