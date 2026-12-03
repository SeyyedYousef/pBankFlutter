//! PBank Native Binary Security & Forensics Core (`pbank_native_core`)
//!
//! Exposed to Flutter (`dart:ffi`) via a strict, memory-safe C-ABI boundary.
//! Compiled to `arm64-v8a` `.so` on Android NDK and static `.xcframework` on iOS.

#![deny(clippy::all)]
#![deny(unsafe_op_in_unsafe_fn)]

pub mod crypto;
pub mod forensics;
pub mod rasp;

use core::ffi::{CStr, c_char};
use core::slice;
use subtle::ConstantTimeEq;

/// C-ABI result struct returned by `pbank_analyze_kyc_image`.
#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct ForensicsReportC {
    pub image_format: u8,
    pub magic_valid: u8,
    pub mean_luma: f64,
    pub laplacian_variance: f64,
    pub glare_ratio: f64,
    pub edge_coverage_ratio: f64,
    pub passed: u8,
    pub failure_flags: u32,
    pub sha256_digest: [u8; 32],
}

/// C-ABI result struct returned by `pbank_run_rasp_check`.
#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RaspReportC {
    pub is_compromised: u8,
    pub debugger_detected: u8,
    pub hook_framework_detected: u8,
    pub root_or_jailbreak_detected: u8,
    pub frida_port_detected: u8,
    pub threat_bitmask: u32,
}

/// Analyzes raw encoded bytes (magic bytes + SHA-256 + size bomb guard) and decoded RGBA pixel buffer.
///
/// # Safety
/// - `encoded_ptr` must be valid for `encoded_len` bytes.
/// - `rgba_ptr` must be valid for `width * height * 4` bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pbank_analyze_kyc_image(
    encoded_ptr: *const u8,
    encoded_len: usize,
    rgba_ptr: *const u8,
    width: u32,
    height: u32,
    is_document: u8,
) -> ForensicsReportC {
    if encoded_ptr.is_null() || rgba_ptr.is_null() || encoded_len == 0 || width == 0 || height == 0 {
        return ForensicsReportC {
            image_format: 0,
            magic_valid: 0,
            mean_luma: 0.0,
            laplacian_variance: 0.0,
            glare_ratio: 1.0,
            edge_coverage_ratio: 0.0,
            passed: 0,
            failure_flags: 0xFF,
            sha256_digest: [0u8; 32],
        };
    }

    let Some(expected_rgba) = (width as usize)
        .checked_mul(height as usize)
        .and_then(|px| px.checked_mul(4))
    else {
        return ForensicsReportC {
            image_format: 0,
            magic_valid: 0,
            mean_luma: 0.0,
            laplacian_variance: 0.0,
            glare_ratio: 1.0,
            edge_coverage_ratio: 0.0,
            passed: 0,
            failure_flags: 0xFF,
            sha256_digest: [0u8; 32],
        };
    };

    // SAFETY: Caller upholds buffer bounds across the Dart FFI boundary.
    let encoded = unsafe { slice::from_raw_parts(encoded_ptr, encoded_len) };
    let rgba = unsafe { slice::from_raw_parts(rgba_ptr, expected_rgba) };

    let report = forensics::analyze_kyc_frame(encoded, rgba, width, height, is_document != 0);
    ForensicsReportC {
        image_format: report.format as u8,
        magic_valid: u8::from(report.format != forensics::ImageFormat::Unknown),
        mean_luma: report.mean_luma,
        laplacian_variance: report.laplacian_variance,
        glare_ratio: report.glare_ratio,
        edge_coverage_ratio: report.edge_coverage_ratio,
        passed: u8::from(report.passed),
        failure_flags: report.failure_flags,
        sha256_digest: report.sha256_digest,
    }
}

/// Executes native Runtime Application Self-Protection (RASP) telemetry on Android/iOS.
#[unsafe(no_mangle)]
pub extern "C" fn pbank_run_rasp_check() -> RaspReportC {
    let report = rasp::evaluate_runtime_integrity();
    RaspReportC {
        is_compromised: u8::from(report.is_compromised()),
        debugger_detected: u8::from(report.debugger_detected),
        hook_framework_detected: u8::from(report.hook_framework_detected),
        root_or_jailbreak_detected: u8::from(report.root_or_jailbreak_detected),
        frida_port_detected: u8::from(report.frida_port_detected),
        threat_bitmask: report.threat_bitmask,
    }
}

/// Computes HMAC-SHA256 over a financial request payload using a hardware-unwrapped session key.
///
/// # Safety
/// - `key_ptr`, `payload_ptr`, and `out_mac_ptr` must be valid non-null pointers.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pbank_hmac_sha256(
    key_ptr: *const u8,
    key_len: usize,
    payload_ptr: *const u8,
    payload_len: usize,
    out_mac_ptr: *mut u8,
) -> u8 {
    if key_ptr.is_null() || payload_ptr.is_null() || out_mac_ptr.is_null() || key_len == 0 {
        return 0;
    }
    // SAFETY: Caller guarantees valid slices and 32-byte writable output buffer.
    let key = unsafe { slice::from_raw_parts(key_ptr, key_len) };
    let payload = unsafe { slice::from_raw_parts(payload_ptr, payload_len) };
    let out_mac = unsafe { slice::from_raw_parts_mut(out_mac_ptr, 32) };

    match crypto::sign_hmac_sha256(key, payload) {
        Ok(mac) => {
            out_mac.copy_from_slice(&mac);
            1
        }
        Err(_) => 0,
    }
}

/// Derives a 256-bit SQLCipher AES key via HKDF-Expand-style HMAC-SHA256 from StrongBox/Enclave secret + salt.
///
/// # Safety
/// - All pointers must be valid; `out_key_32` must be writable for 32 bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pbank_derive_sqlcipher_key(
    hw_secret_ptr: *const u8,
    hw_secret_len: usize,
    salt_ptr: *const u8,
    salt_len: usize,
    out_key_32: *mut u8,
) -> u8 {
    if hw_secret_ptr.is_null() || salt_ptr.is_null() || out_key_32.is_null() || hw_secret_len < 16 {
        return 0;
    }
    // SAFETY: Caller upholds slice bounds.
    let secret = unsafe { slice::from_raw_parts(hw_secret_ptr, hw_secret_len) };
    let salt = unsafe { slice::from_raw_parts(salt_ptr, salt_len) };
    let out = unsafe { slice::from_raw_parts_mut(out_key_32, 32) };

    match crypto::derive_hkdf_sqlcipher_key(secret, salt) {
        Ok(mut derived) => {
            out.copy_from_slice(&derived);
            zeroize::Zeroize::zeroize(&mut derived);
            1
        }
        Err(_) => 0,
    }
}

/// Validates a 16-digit AfPay `9704` White Card PAN via Luhn-16 across C-ABI.
///
/// # Safety
/// - `pan_cstr` must be a valid NUL-terminated UTF-8 C string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pbank_validate_afpay_pan(pan_cstr: *const c_char) -> u8 {
    if pan_cstr.is_null() {
        return 0;
    }
    let Ok(pan) = unsafe { CStr::from_ptr(pan_cstr) }.to_str() else {
        return 0;
    };
    u8::from(crypto::validate_afpay_pan(pan).is_ok())
}

/// Validates an Afghanistan IBAN (`AF` + 26 alphanumeric, ISO 7064 Mod-97-10) across C-ABI.
///
/// # Safety
/// - `iban_cstr` must be a valid NUL-terminated UTF-8 C string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pbank_validate_afghan_iban(iban_cstr: *const c_char) -> u8 {
    if iban_cstr.is_null() {
        return 0;
    }
    let Ok(iban) = unsafe { CStr::from_ptr(iban_cstr) }.to_str() else {
        return 0;
    };
    u8::from(crypto::validate_afghan_iban(iban).is_ok())
}

/// Validates a 4-digit AfPay White Card PIN against PBank strong-PIN policy.
///
/// # Safety
/// - `pin_cstr` must be a valid NUL-terminated UTF-8 C string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pbank_validate_card_pin(pin_cstr: *const c_char) -> u8 {
    if pin_cstr.is_null() {
        return 0;
    }
    // SAFETY: Caller passes a valid NUL-terminated C string.
    let Ok(pin) = unsafe { CStr::from_ptr(pin_cstr) }.to_str() else {
        return 0;
    };
    u8::from(crypto::validate_strong_afpay_pin(pin).is_ok())
}

/// Constant-time byte comparison for sensitive digests/passcodes across FFI.
///
/// # Safety
/// - `a_ptr` and `b_ptr` must be valid for `len` bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pbank_constant_time_eq(
    a_ptr: *const u8,
    b_ptr: *const u8,
    len: usize,
) -> u8 {
    if a_ptr.is_null() || b_ptr.is_null() {
        return 0;
    }
    // SAFETY: Caller upholds slice bounds.
    let a = unsafe { slice::from_raw_parts(a_ptr, len) };
    let b = unsafe { slice::from_raw_parts(b_ptr, len) };
    u8::from(bool::from(a.ct_eq(b)))
}
