import '../../../shared/network/api_client.dart';
import '../../../shared/security/native_security_bridge.dart';

/// Data Repository Implementation for Onboarding Feature Slice:
/// Play Integrity / App Attest challenge -> SMS OTP -> EC P-256 Hardware Key Binding & Bearer Session Token.
class OnboardingRepositoryImpl {
  const OnboardingRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;

  Future<String> requestAttestedSmsOtp(String phoneRaw) async {
    final nonceRes = await _apiClient.client.post<Map<String, Object?>>(
      '/v1/auth/attestation/nonce',
    );
    final serverNonce = (nonceRes.data?['nonce'] as String?) ?? '';
    await NativeSecurityBridge.instance.requestDeviceAttestation(serverNonce);

    final otpRes = await _apiClient.client.post<Map<String, Object?>>(
      '/v1/auth/otp/request',
      data: <String, Object>{
        'phone': phoneRaw,
        'attestation_nonce': serverNonce,
      },
    );
    return (otpRes.data?['phone'] as String?) ?? phoneRaw;
  }

  Future<Map<String, Object?>> verifyOtpAndBindHardwareKey({
    required String phoneRaw,
    required String otpCode,
  }) async {
    await NativeSecurityBridge.instance.ensureHardwareSigningKey();
    final pubKeySpki = await NativeSecurityBridge.instance.getHardwarePublicKeySpkiBase64();
    final res = await _apiClient.client.post<Map<String, Object?>>(
      '/v1/auth/otp/verify',
      data: <String, Object?>{
        'phone': phoneRaw,
        'otp_code': otpCode,
        'hardware_backing': 'STRONGBOX',
        'ec_p256_public_key_spki_b64': pubKeySpki,
      },
    );
    final token = res.data?['session_token'] as String?;
    if (token != null && token.isNotEmpty) {
      _apiClient.setSessionToken(token);
    }
    return res.data ?? <String, Object?>{};
  }
}
