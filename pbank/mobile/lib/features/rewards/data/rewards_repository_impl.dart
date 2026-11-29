import '../../../shared/network/api_client.dart';

/// Data Repository Implementation for Rewards Feature Slice (`/v1/rewards/claim` Sharia Hibah Vault).
class RewardsRepositoryImpl {
  const RewardsRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;

  Future<Map<String, dynamic>> executeInstantClaim({
    required int userTbAccountId,
    required int claimableVaultAfn,
    required int season1ClaimedAfn,
  }) async {
    final res = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/rewards/claim',
      data: <String, Object>{
        'user_tb_account_id': userTbAccountId,
        'claimable_vault_afn': claimableVaultAfn,
        'season1_claimed_afn': season1ClaimedAfn,
      },
    );
    return res.data ?? <String, dynamic>{};
  }
}
