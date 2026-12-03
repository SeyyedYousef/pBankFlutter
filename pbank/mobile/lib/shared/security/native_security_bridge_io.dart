import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'native_security_bridge_models.dart';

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

final class PlatformSecurityAdapter {
  ffi.DynamicLibrary? _nativeLib;
  bool _ffiProbeAttempted = false;

  bool get isAndroidPlatform => Platform.isAndroid;

  ffi.DynamicLibrary? _tryLoadNativeLib() {
    if (_nativeLib != null) return _nativeLib;
    if (_ffiProbeAttempted) return null;
    _ffiProbeAttempted = true;
    try {
      if (Platform.isAndroid) {
        _nativeLib = ffi.DynamicLibrary.open('libpbank_native_core.so');
      } else if (Platform.isIOS || Platform.isMacOS) {
        _nativeLib = ffi.DynamicLibrary.process();
      } else if (Platform.isWindows) {
        final candidates = <String>[
          'pbank_native_core.dll',
          '../native_core/target/release/pbank_native_core.dll',
        ];
        for (final path in candidates) {
          if (File(path).existsSync()) {
            _nativeLib = ffi.DynamicLibrary.open(path);
            break;
          }
        }
      } else if (Platform.isLinux) {
        final candidates = <String>[
          'libpbank_native_core.so',
          '../native_core/target/release/libpbank_native_core.so',
        ];
        for (final path in candidates) {
          if (File(path).existsSync()) {
            _nativeLib = ffi.DynamicLibrary.open(path);
            break;
          }
        }
      }
    } catch (_) {
      _nativeLib = null;
    }
    return _nativeLib;
  }

  RaspSecurityStatus? tryRunFfiRaspCheck() {
    final lib = _tryLoadNativeLib();
    if (lib == null) return null;
    try {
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
    } catch (_) {
      return null;
    }
  }

  bool? tryValidateCardPinFfi(String pin) {
    final lib = _tryLoadNativeLib();
    if (lib == null) return null;
    try {
      final fn = lib.lookupFunction<_ValidatePinNative, _ValidatePinDart>(
        'pbank_validate_card_pin',
      );
      final cStr = pin.toNativeUtf8();
      try {
        return fn(cStr) == 1;
      } finally {
        malloc.free(cStr);
      }
    } catch (_) {
      return null;
    }
  }

  KycForensicsResult? tryAnalyzeKycImageFfi({
    required Uint8List encodedBytes,
    required Uint8List rgbaPixels,
    required int width,
    required int height,
    required bool isDocument,
  }) {
    final lib = _tryLoadNativeLib();
    if (lib == null) return null;
    try {
      final fn = lib.lookupFunction<_AnalyzeKycNative, _AnalyzeKycDart>(
        'pbank_analyze_kyc_image',
      );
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
    } catch (_) {
      return null;
    }
  }
}
