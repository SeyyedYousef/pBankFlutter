import 'dart:typed_data';

import 'native_security_bridge_models.dart';

/// Web/Browser platform security adapter when `dart:ffi` is unavailable.
/// Delegates seamlessly to `NativeSecurityBridge`'s pure-Dart BT.709 + Laplacian + Sobel + SHA-256
/// forensic analyzer and strong AfPay PIN validator.
final class PlatformSecurityAdapter {
  bool get isAndroidPlatform => false;

  RaspSecurityStatus? tryRunFfiRaspCheck() => null;

  bool? tryValidateCardPinFfi(String pin) => null;

  KycForensicsResult? tryAnalyzeKycImageFfi({
    required Uint8List encodedBytes,
    required Uint8List rgbaPixels,
    required int width,
    required int height,
    required bool isDocument,
  }) =>
      null;
}
