import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

/// C-ABI mirror of `ForensicsReportC` exported by `pbank_native_core`.
final class _ForensicsReportC extends ffi.Struct {
  @ffi.Uint8()
  external int imageFormat;

  @ffi.Uint8()
  external int magicValid;

  @ffi.Double()
  external double meanLuma;

  @ffi.Double()
  external double laplacianVariance;

  @ffi.Double()
  external double glareRatio;

  @ffi.Double()
  external double edgeCoverageRatio;

  @ffi.Uint8()
  external int passed;

  @ffi.Uint32()
  external int failureFlags;

  @ffi.Array<ffi.Uint8>(32)
  external ffi.Array<ffi.Uint8> sha256Digest;
}

/// C-ABI mirror of `RaspReportC` exported by `pbank_native_core`.
final class _RaspReportC extends ffi.Struct {
  @ffi.Uint8()
  external int isCompromised;

  @ffi.Uint8()
  external int debuggerDetected;

  @ffi.Uint8()
  external int hookFrameworkDetected;

  @ffi.Uint8()
  external int rootOrJailbreakDetected;

  @ffi.Uint8()
  external int fridaPortDetected;

  @ffi.Uint32()
  external int threatBitmask;
}

typedef _AnalyzeKycNative = _ForensicsReportC Function(
  ffi.Pointer<ffi.Uint8>,
  ffi.Size,
  ffi.Pointer<ffi.Uint8>,
  ffi.Uint32,
  ffi.Uint32,
  ffi.Uint8,
);
typedef _AnalyzeKycDart = _ForensicsReportC Function(
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Uint8>,
  int,
  int,
  int,
);

typedef _RunRaspNative = _RaspReportC Function();
typedef _RunRaspDart = _RaspReportC Function();

typedef _ValidatePinNative = ffi.Uint8 Function(ffi.Pointer<Utf8>);
typedef _ValidatePinDart = int Function(ffi.Pointer<Utf8>);

class KycForensicsResult {
  const KycForensicsResult({
    required this.passed,
    required this.magicValid,
    required this.meanLuma,
    required this.laplacianVariance,
    required this.glareRatio,
    required this.edgeCoverageRatio,
    required this.failureFlags,
    required this.sha256Hex,
  });

  final bool passed;
  final bool magicValid;
  final double meanLuma;
  final double laplacianVariance;
  final double glareRatio;
  final double edgeCoverageRatio;
  final int failureFlags;
  final String sha256Hex;
}

class RaspSecurityStatus {
  const RaspSecurityStatus({
    required this.isCompromised,
    required this.debuggerDetected,
    required this.hookFrameworkDetected,
    required this.rootOrJailbreakDetected,
    required this.fridaPortDetected,
    required this.threatBitmask,
  });

  final bool isCompromised;
  final bool debuggerDetected;
  final bool hookFrameworkDetected;
  final bool rootOrJailbreakDetected;
  final bool fridaPortDetected;
  final int threatBitmask;
}

/// Unified native security bridge:
/// 1. `dart:ffi` calls into Rust `pbank_native_core` (RASP + KYC Forensics + Strong PIN + HKDF)
/// 2. `MethodChannel` calls into Android StrongBox/Play Integrity/FLAG_SECURE & iOS Secure Enclave/App Attest
class NativeSecurityBridge {
  NativeSecurityBridge._();

  static final NativeSecurityBridge instance = NativeSecurityBridge._();
  static const MethodChannel _channel = MethodChannel('af.pbank.app/native_security');

  ffi.DynamicLibrary? _nativeLib;

  ffi.DynamicLibrary _loadNativeLib() {
    if (_nativeLib != null) return _nativeLib!;
    _nativeLib = Platform.isAndroid
        ? ffi.DynamicLibrary.open('libpbank_native_core.so')
        : ffi.DynamicLibrary.process();
    return _nativeLib!;
  }

  Future<void> setSecureScreen(bool enabled) async {
    await _channel.invokeMethod<bool>('setSecureScreen', <String, Object>{'enabled': enabled});
  }

  Future<bool> ensureHardwareSigningKey() async {
    final res = await _channel.invokeMapMethod<String, dynamic>('ensureHardwareSigningKey');
    return (res?['ready'] as bool?) ?? false;
  }

  Future<String> signTransactionPayload(Uint8List payload) async {
    final sig = await _channel.invokeMethod<String>(
      'signTransactionPayload',
      <String, Object>{'payload': payload},
    );
    if (sig == null || sig.isEmpty) {
      throw PlatformException(
        code: 'SIGN_EMPTY',
        message: 'Hardware signing returned empty signature',
      );
    }
    return sig;
  }

  Future<String> requestDeviceAttestation(String serverNonce) async {
    if (Platform.isAndroid) {
      return (await _channel.invokeMethod<String>(
            'requestPlayIntegrityToken',
            <String, Object>{'nonce': serverNonce},
          )) ??
          '';
    }
    final res = await _channel.invokeMapMethod<String, dynamic>(
      'requestAppAttest',
      <String, Object>{'nonce': serverNonce},
    );
    return (res?['attestationBase64'] as String?) ?? '';
  }

  Future<void> triggerHaptic(String style) async {
    await _channel.invokeMethod<bool>('triggerHaptic', <String, Object>{'style': style});
  }

  RaspSecurityStatus runNativeRaspCheck() {
    final lib = _loadNativeLib();
    final fn = lib.lookupFunction<_RunRaspNative, _RunRaspDart>('pbank_run_rasp_check');
    final raw = fn();
    return RaspSecurityStatus(
      isCompromised: raw.isCompromised != 0,
      debuggerDetected: raw.debuggerDetected != 0,
      hookFrameworkDetected: raw.hookFrameworkDetected != 0,
      rootOrJailbreakDetected: raw.rootOrJailbreakDetected != 0,
      fridaPortDetected: raw.fridaPortDetected != 0,
      threatBitmask: raw.threatBitmask,
    );
  }

  bool validateCardPinNative(String pin) {
    final lib = _loadNativeLib();
    final fn = lib.lookupFunction<_ValidatePinNative, _ValidatePinDart>('pbank_validate_card_pin');
    final cStr = pin.toNativeUtf8();
    try {
      return fn(cStr) == 1;
    } finally {
      malloc.free(cStr);
    }
  }

  KycForensicsResult analyzeKycImageNative({
    required Uint8List encodedBytes,
    required Uint8List rgbaPixels,
    required int width,
    required int height,
    required bool isDocument,
  }) {
    final lib = _loadNativeLib();
    final fn = lib.lookupFunction<_AnalyzeKycNative, _AnalyzeKycDart>('pbank_analyze_kyc_image');
    final encPtr = malloc.allocate<ffi.Uint8>(encodedBytes.length);
    final rgbaPtr = malloc.allocate<ffi.Uint8>(rgbaPixels.length);
    try {
      encPtr.asTypedList(encodedBytes.length).setAll(0, encodedBytes);
      rgbaPtr.asTypedList(rgbaPixels.length).setAll(0, rgbaPixels);
      final report = fn(
        encPtr,
        encodedBytes.length,
        rgbaPtr,
        width,
        height,
        isDocument ? 1 : 0,
      );
      final hexBuf = StringBuffer();
      for (var i = 0; i < 32; i++) {
        hexBuf.write(report.sha256Digest[i].toRadixString(16).padLeft(2, '0'));
      }
      return KycForensicsResult(
        passed: report.passed != 0,
        magicValid: report.magicValid != 0,
        meanLuma: report.meanLuma,
        laplacianVariance: report.laplacianVariance,
        glareRatio: report.glareRatio,
        edgeCoverageRatio: report.edgeCoverageRatio,
        failureFlags: report.failureFlags,
        sha256Hex: hexBuf.toString(),
      );
    } finally {
      malloc.free(encPtr);
      malloc.free(rgbaPtr);
    }
  }
}
