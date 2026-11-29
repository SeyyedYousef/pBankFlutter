import 'dart:typed_data';

import '../../../shared/network/api_client.dart';
import '../../../shared/security/native_security_bridge.dart';

/// Data Repository Implementation for KYC Feature Slice:
/// Runs on-device Rust FFI forensics (`analyzeKycImageNative`) before requesting a KMS upload ticket.
class KycRepositoryImpl {
  const KycRepositoryImpl({required PBankApiClient apiClient}) : _apiClient = apiClient;

  final PBankApiClient _apiClient;

  Future<Map<String, dynamic>> attachForensicallyVerifiedImage({
    required String submissionId,
    required String stageName,
    required Uint8List encodedBytes,
    required Uint8List rgbaPixels,
    required int width,
    required int height,
    required bool isDocument,
  }) async {
    final report = NativeSecurityBridge.instance.analyzeKycImageNative(
      encodedBytes: encodedBytes,
      rgbaPixels: rgbaPixels,
      width: width,
      height: height,
      isDocument: isDocument,
    );
    if (!report.passed) {
      throw StateError('تصویر معیارهای کیفیت نوری و وضوح فارنزیک پی‌بانک را ندارد');
    }

    final res = await _apiClient.client.post<Map<String, dynamic>>(
      '/v1/kyc/sessions/$submissionId/evidence',
      data: <String, Object>{
        'stage': stageName,
        'evidence': <String, Object>{
          'sha256_hex': report.sha256Hex,
          'mean_luma': report.meanLuma.round(),
          'laplacian_variance_x10': (report.laplacianVariance * 10).round(),
          'glare_permille': (report.glareRatio * 1000).round(),
        },
      },
    );
    return res.data ?? <String, dynamic>{};
  }
}
