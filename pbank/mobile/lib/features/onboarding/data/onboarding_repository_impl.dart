import '../../../shared/network/api_client.dart';
import '../../../shared/security/native_security_bridge.dart';

/// Data Repository Implementation for Onboarding Feature Slice (Play Integrity / App Attest + SMS OTP).
class OnboardingRepositoryImpl {
  const OnboardingRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;

  Future<String> requestAttestedSmsOtp(String phoneRaw) async {
    final nonceRes = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/auth/attestation/nonce',
    );
    final serverNonce = (nonceRes.data?['nonce'] as String?) ?? '';
    await NativeSecurityBridge.instance.requestDeviceAttestation(serverNonce);

    final otpRes = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/auth/otp/request',
      data: <String, Object>{
        'phone': phoneRaw,
        'attestation_nonce': serverNonce,
      },
    );
    return (otpRes.data?['phone'] as String?) ?? phoneRaw;
  }
}
