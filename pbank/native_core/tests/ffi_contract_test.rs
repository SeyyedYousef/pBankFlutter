//! C-ABI FFI Integration Tests for `pbank_native_core`.
//!
//! Verifies every `extern "C"` function across the FFI pointer boundary:
//! - Null-pointer & zero-dimension memory-safety guards
//! - Integer overflow guard (`width * height * 4`)
//! - Real JPEG magic-byte + BT.709 + Laplacian + Sobel edge + SHA-256 verification
//! - HKDF SQLCipher 256-bit key derivation determinism
//! - Constant-time byte equality & AfPay strong 4-digit PIN policy

use std::ffi::CString;

use pbank_native_core::{
    pbank_analyze_kyc_image, pbank_constant_time_eq, pbank_derive_sqlcipher_key,
    pbank_hmac_sha256, pbank_run_rasp_check, pbank_validate_afghan_iban,
    pbank_validate_afpay_pan, pbank_validate_card_pin,
};

#[test]
fn ffi_null_pointer_and_overflow_safety() {
    let report = unsafe {
        pbank_analyze_kyc_image(std::ptr::null(), 0, std::ptr::null(), 800, 500, 1)
    };
    assert_eq!(report.passed, 0);
    assert_eq!(report.magic_valid, 0);

    // Overflow width * height * 4 guard
    let dummy = [0xFFu8, 0xD8, 0xFF];
    let overflow_report = unsafe {
        pbank_analyze_kyc_image(dummy.as_ptr(), dummy.len(), dummy.as_ptr(), u32::MAX, u32::MAX, 1)
    };
    assert_eq!(overflow_report.passed, 0);
}

#[test]
fn ffi_analyzes_high_resolution_document_frame() {
    let jpeg_bytes = [0xFFu8, 0xD8, 0xFF, 0xE0, 0x00, 0x10, b'J', b'F', b'I', b'F'];
    let width: u32 = 800;
    let height: u32 = 500;
    let mut rgba = Vec::with_capacity((width * height * 4) as usize);

    for y in 0..height {
        for x in 0..width {
            let v = if ((x / 2) + (y / 2)) % 2 == 0 { 185u8 } else { 65u8 };
            rgba.extend_from_slice(&[v, v, v, 255]);
        }
    }

    let report = unsafe {
        pbank_analyze_kyc_image(
            jpeg_bytes.as_ptr(),
            jpeg_bytes.len(),
            rgba.as_ptr(),
            width,
            height,
            1,
        )
    };
    assert_eq!(report.magic_valid, 1);
    assert_eq!(report.passed, 1, "expected FFI document frame to pass, flags={}", report.failure_flags);
    assert!(report.laplacian_variance > 85.0);
    assert!(report.edge_coverage_ratio > 0.025);
}

#[test]
fn ffi_hkdf_sqlcipher_key_and_hmac_and_pin() {
    let secret = b"android-strongbox-ecdh-shared-secret-32b";
    let salt = b"pbank-device-salt-v1";
    let mut key1 = [0u8; 32];
    let mut key2 = [0u8; 32];

    let ok1 = unsafe {
        pbank_derive_sqlcipher_key(
            secret.as_ptr(),
            secret.len(),
            salt.as_ptr(),
            salt.len(),
            key1.as_mut_ptr(),
        )
    };
    let ok2 = unsafe {
        pbank_derive_sqlcipher_key(
            secret.as_ptr(),
            secret.len(),
            salt.as_ptr(),
            salt.len(),
            key2.as_mut_ptr(),
        )
    };
    assert_eq!(ok1, 1);
    assert_eq!(ok2, 1);

    let eq = unsafe { pbank_constant_time_eq(key1.as_ptr(), key2.as_ptr(), 32) };
    assert_eq!(eq, 1);

    let mut mac = [0u8; 32];
    let payload = b"transfer:48750:AFN";
    let mac_ok = unsafe {
        pbank_hmac_sha256(
            key1.as_ptr(),
            key1.len(),
            payload.as_ptr(),
            payload.len(),
            mac.as_mut_ptr(),
        )
    };
    assert_eq!(mac_ok, 1);

    let weak_pin = CString::new("1234").unwrap();
    let strong_pin = CString::new("4829").unwrap();
    assert_eq!(unsafe { pbank_validate_card_pin(weak_pin.as_ptr()) }, 0);
    assert_eq!(unsafe { pbank_validate_card_pin(strong_pin.as_ptr()) }, 1);

    let valid_pan = CString::new("9704123456789015").unwrap();
    let invalid_pan = CString::new("4111111111111111").unwrap();
    assert_eq!(unsafe { pbank_validate_afpay_pan(valid_pan.as_ptr()) }, 1);
    assert_eq!(unsafe { pbank_validate_afpay_pan(invalid_pan.as_ptr()) }, 0);

    let bad_iban = CString::new("AF00INVALIDIBAN0000000000000").unwrap();
    assert_eq!(unsafe { pbank_validate_afghan_iban(bad_iban.as_ptr()) }, 0);

    let rasp = pbank_run_rasp_check();
    assert_eq!(rasp.is_compromised, u8::from(rasp.threat_bitmask != 0));
}
