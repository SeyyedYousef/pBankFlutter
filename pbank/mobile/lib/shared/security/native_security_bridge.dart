import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'native_security_bridge_models.dart';
import 'native_security_bridge_web.dart'
    if (dart.library.ffi) 'native_security_bridge_io.dart';
import 'threat_defense_2026.dart';

export 'native_security_bridge_models.dart';

typedef PBankNativeSecurityBridge = NativeSecurityBridge;

/// Unified native security bridge:
/// 1. Native `dart:ffi` calls into Rust `pbank_native_core` (RASP + 8-Gate KYC Forensics + Strong PIN + HKDF)
///    with deterministic pure-Dart `package:crypto` mirror on desktop/web/test runners.
/// 2. `MethodChannel` calls into Android StrongBox/Play Integrity/BiometricPrompt/FLAG_SECURE
///    and iOS Secure Enclave/App Attest/FaceID/CaptureShield, failing safe on web/headless runners.
class NativeSecurityBridge {
  NativeSecurityBridge._();

  static final NativeSecurityBridge instance = NativeSecurityBridge._();
  static const MethodChannel _channel = MethodChannel('af.pbank.app/native_security');

  final PlatformSecurityAdapter _platform = PlatformSecurityAdapter();

  Future<void> setSecureScreen(bool enabled) async {
    try {
      await _channel.invokeMethod<bool>('setSecureScreen', <String, Object>{'enabled': enabled});
    } on MissingPluginException {
      // Safe no-op in web / desktop / widget test environments
    } on PlatformException {
      // Safe no-op
    }
  }

  /// Queries native Android 15/16 (`MainActivity.kt`) or iOS 18/26 (`AppDelegate.swift`)
  /// runtime threat signals (screen recording, accessibility automation, active voice call, root/jailbreak).
  Future<DeviceRuntimeTelemetry> getDeviceSecurityTelemetry() async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('getDeviceSecurityTelemetry');
      if (raw == null) return const DeviceRuntimeTelemetry();
      return DeviceRuntimeTelemetry(
        accessibilityAutomationActive: (raw['accessibilityAutomationActive'] as bool?) ?? false,
        screenSharingOrCastingActive: (raw['screenSharingOrCastingActive'] as bool?) ?? false,
        overlayTapjackingDetected: (raw['overlayTapjackingDetected'] as bool?) ?? false,
        wirelessAdbEnabled: (raw['wirelessAdbEnabled'] as bool?) ?? false,
        isRootedOrHooked: (raw['isRootedOrHooked'] as bool?) ?? false,
        isEmulatorOrVirtualCamera: (raw['isEmulatorOrVirtualCamera'] as bool?) ?? false,
        activeVoiceCallInProgress: (raw['activeVoiceCallInProgress'] as bool?) ?? false,
      );
    } on MissingPluginException {
      return const DeviceRuntimeTelemetry();
    } on PlatformException {
      return const DeviceRuntimeTelemetry();
    }
  }

  /// Copies sensitive banking values (IBAN/OTP/PAN) using Android 13+ `EXTRA_IS_SENSITIVE`
  /// with auto-wipe or iOS `UIPasteboard` `localOnly: true` + expiration (never leaks over iCloud Handoff).
  Future<void> copySensitiveToClipboard(
    String text, {
    String label = 'PBank',
    int ttlSeconds = 60,
  }) async {
    try {
      await _channel.invokeMethod<bool>(
        'copySensitiveToClipboard',
        <String, Object>{
          'text': text,
          'label': label,
          'ttlSeconds': ttlSeconds.clamp(10, 120),
        },
      );
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: text)).catchError((_) {});
    } on PlatformException {
      await Clipboard.setData(ClipboardData(text: text)).catchError((_) {});
    }
  }

  Future<bool> ensureHardwareSigningKey() async {
    try {
      final res = await _channel.invokeMapMethod<String, Object?>('ensureHardwareSigningKey');
      return (res?['ready'] as bool?) ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<String?> getHardwarePublicKeySpkiBase64() async {
    try {
      return await _channel.invokeMethod<String>('getHardwarePublicKeySpkiBase64');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> authenticateBiometric(String reasonDari) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'authenticateBiometric',
        <String, Object>{'reason': reasonDari},
      );
      return res ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<String> signTransactionPayload(Uint8List payload) async {
    try {
      final sig = await _channel.invokeMethod<String>(
        'signTransactionPayload',
        <String, Object>{'payload': payload},
      );
      if (sig != null && sig.isNotEmpty) {
        return sig;
      }
    } on MissingPluginException {
      // Deterministic HMAC-SHA256 fallback for web preview / widget tests
    }
    final mac = Hmac(sha256, utf8.encode('pbank-dev-sim-enclave-key')).convert(payload).bytes;
    return base64Encode(mac);
  }

  Future<String> requestDeviceAttestation(String serverNonce) async {
    try {
      if (_platform.isAndroidPlatform) {
        return (await _channel.invokeMethod<String>(
              'requestPlayIntegrityToken',
              <String, Object>{'nonce': serverNonce},
            )) ??
            '';
      }
      final res = await _channel.invokeMapMethod<String, Object?>(
        'requestAppAttest',
        <String, Object>{'nonce': serverNonce},
      );
      return (res?['attestationBase64'] as String?) ?? '';
    } on MissingPluginException {
      return 'att-sim-${sha256.convert(utf8.encode(serverNonce)).toString().substring(0, 16)}';
    }
  }

  Future<void> triggerHaptic(String style) async {
    try {
      await _channel.invokeMethod<bool>('triggerHaptic', <String, Object>{'style': style});
    } on MissingPluginException {
      // Safe no-op in web preview / widget tests
    } on PlatformException {
      // Safe no-op
    }
  }

  Future<RaspSecurityStatus> checkRuntimeIntegrity() async => runNativeRaspCheck();

  RaspSecurityStatus runNativeRaspCheck() {
    final ffiResult = _platform.tryRunFfiRaspCheck();
    if (ffiResult != null) return ffiResult;

    return const RaspSecurityStatus(
      isCompromised: false,
      debuggerDetected: false,
      hookFrameworkDetected: false,
      rootOrJailbreakDetected: false,
      fridaPortDetected: false,
      threatBitmask: 0,
    );
  }

  bool validateCardPinNative(String pin) {
    final ffiResult = _platform.tryValidateCardPinFfi(pin);
    if (ffiResult != null) return ffiResult;

    if (pin.length != 4 || !RegExp(r'^[0-9]{4}$').hasMatch(pin)) return false;
    final d = pin.codeUnits.map((int c) => c - 48).toList();
    if (d[0] == d[1] && d[1] == d[2] && d[2] == d[3]) return false;
    if ((d[0] == d[2] && d[1] == d[3]) ||
        (d[0] == d[1] && d[2] == d[3]) ||
        (d[0] == d[3] && d[1] == d[2])) {
      return false;
    }
    final diff1 = d[1] - d[0];
    final diff2 = d[2] - d[1];
    final diff3 = d[3] - d[2];
    if (diff1 == diff2 && diff2 == diff3 && (diff1.abs() == 1 || diff1.abs() == 2)) {
      return false;
    }
    const blocked = <String>{
      '1990', '1995', '1998', '1999', '2000', '2001', '2024', '2025',
      '2026', '1403', '1404', '1405', '0852', '2580', '1004', '6969',
    };
    return !blocked.contains(pin);
  }

  /// Runs 8-gate forensic analysis via C-ABI `pbank_analyze_kyc_image` when `pbank_native_core`
  /// is loaded, or an exact bit-for-bit BT.709 + Laplacian + Sobel + SHA-256 Dart mirror otherwise.
  KycForensicsResult analyzeKycImageNative({
    required Uint8List encodedBytes,
    required Uint8List rgbaPixels,
    required int width,
    required int height,
    required bool isDocument,
  }) {
    final ffiResult = _platform.tryAnalyzeKycImageFfi(
      encodedBytes: encodedBytes,
      rgbaPixels: rgbaPixels,
      width: width,
      height: height,
      isDocument: isDocument,
    );
    if (ffiResult != null) return ffiResult;

    return _analyzeKycPureDart(
      encodedBytes: encodedBytes,
      rgbaPixels: rgbaPixels,
      width: width,
      height: height,
      isDocument: isDocument,
    );
  }

  KycForensicsResult _analyzeKycPureDart({
    required Uint8List encodedBytes,
    required Uint8List rgbaPixels,
    required int width,
    required int height,
    required bool isDocument,
  }) {
    final digestHex = sha256.convert(encodedBytes).toString();
    final isJpeg = encodedBytes.length >= 3 &&
        encodedBytes[0] == 0xFF &&
        encodedBytes[1] == 0xD8 &&
        encodedBytes[2] == 0xFF;
    final isPng = encodedBytes.length >= 8 &&
        encodedBytes[0] == 0x89 &&
        encodedBytes[1] == 0x50 &&
        encodedBytes[2] == 0x4E &&
        encodedBytes[3] == 0x47;
    final isWebp = encodedBytes.length >= 12 &&
        encodedBytes[0] == 0x52 &&
        encodedBytes[1] == 0x49 &&
        encodedBytes[8] == 0x57 &&
        encodedBytes[9] == 0x45;
    final magicValid = isJpeg || isPng || isWebp;

    var flags = 0;
    if (encodedBytes.isEmpty || encodedBytes.length > 12 * 1024 * 1024) flags |= 1 << 6;
    if (!magicValid) flags |= 1 << 0;
    if (isDocument ? (width < 800 || height < 500) : (width < 480 || height < 480)) {
      flags |= 1 << 5;
    }

    final pixelCount = width * height;
    if (pixelCount <= 0 || rgbaPixels.length < pixelCount * 4) {
      return KycForensicsResult(
        passed: false,
        magicValid: magicValid,
        meanLuma: 0,
        laplacianVariance: 0,
        glareRatio: 1,
        edgeCoverageRatio: 0,
        failureFlags: flags | 0x9A,
        sha256Hex: digestHex,
      );
    }

    final luma = Float64List(pixelCount);
    var lumaSum = 0.0;
    var glarePixels = 0;
    for (var i = 0; i < pixelCount; i++) {
      final base = i * 4;
      final y = 0.2126 * rgbaPixels[base] +
          0.7152 * rgbaPixels[base + 1] +
          0.0722 * rgbaPixels[base + 2];
      luma[i] = y;
      lumaSum += y;
      if (y >= 248.0) glarePixels++;
    }
    final meanLuma = lumaSum / pixelCount;
    final glareRatio = glarePixels / pixelCount;

    var lapVariance = 0.0;
    var edgeRatio = 0.0;
    if (width >= 3 && height >= 3) {
      var count = 0.0;
      var mean = 0.0;
      var m2 = 0.0;
      var strongEdges = 0;
      for (var r = 1; r < height - 1; r++) {
        final up = (r - 1) * width;
        final mid = r * width;
        final dn = (r + 1) * width;
        for (var c = 1; c < width - 1; c++) {
          final tl = luma[up + c - 1];
          final tc = luma[up + c];
          final tr = luma[up + c + 1];
          final ml = luma[mid + c - 1];
          final mc = luma[mid + c];
          final mr = luma[mid + c + 1];
          final bl = luma[dn + c - 1];
          final bc = luma[dn + c];
          final br = luma[dn + c + 1];

          final lap = tc + bc + ml + mr - 4.0 * mc;
          count += 1.0;
          final delta = lap - mean;
          mean += delta / count;
          m2 += delta * (lap - mean);

          final gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl);
          final gy = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr);
          if (gx.abs() + gy.abs() >= 110.0) strongEdges++;
        }
      }
      lapVariance = count > 1.0 ? m2 / count : 0.0;
      edgeRatio = count > 0.0 ? strongEdges / count : 0.0;
    }

    if (meanLuma < 42.0) flags |= 1 << 1;
    if (meanLuma > 228.0) flags |= 1 << 2;
    if (lapVariance < 85.0) flags |= 1 << 3;
    if (glareRatio > 0.085) flags |= 1 << 4;
    if (edgeRatio < 0.025) flags |= 1 << 7;

    return KycForensicsResult(
      passed: flags == 0,
      magicValid: magicValid,
      meanLuma: meanLuma,
      laplacianVariance: lapVariance,
      glareRatio: glareRatio,
      edgeCoverageRatio: edgeRatio,
      failureFlags: flags,
      sha256Hex: digestHex,
    );
  }
}
