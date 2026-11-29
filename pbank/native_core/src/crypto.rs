//! Hardware-Bound Cryptographic Primitives & Afghan Financial Validators.
//!
//! All sensitive key material is cleared via `Zeroize` on drop.

use hmac::{Hmac, Mac};
use sha2::Sha256;
use subtle::ConstantTimeEq;
use zeroize::Zeroize;

type HmacSha256 = Hmac<Sha256>;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CryptoError {
    EmptyKey,
    WeakPin,
    InvalidPinLength,
    NonNumericPin,
    InvalidAfghanPhone,
    InvalidAfghanIban,
}

/// Computes HMAC-SHA256 for device-bound transaction request signing.
pub fn sign_hmac_sha256(key: &[u8], payload: &[u8]) -> Result<[u8; 32], CryptoError> {
    if key.is_empty() {
        return Err(CryptoError::EmptyKey);
    }
    let mut key_copy = key.to_vec();
    let result = {
        let mut mac = HmacSha256::new_from_slice(&key_copy).map_err(|_| CryptoError::EmptyKey)?;
        mac.update(payload);
        let bytes = mac.finalize().into_bytes();
        let mut out = [0u8; 32];
        out.copy_from_slice(&bytes);
        out
    };
    key_copy.zeroize();
    Ok(result)
}

/// Constant-time HMAC-SHA256 verification.
pub fn verify_hmac_sha256(key: &[u8], payload: &[u8], expected_mac: &[u8; 32]) -> bool {
    match sign_hmac_sha256(key, payload) {
        Ok(actual) => bool::from(actual.ct_eq(expected_mac)),
        Err(_) => false,
    }
}

/// Enforces PBank AfPay White Card strong 4-digit PIN policy:
/// - Exactly 4 ASCII digits
/// - Rejects repeating digits (`0000`..`9999`)
/// - Rejects ascending/descending sequences (`1234`, `4321`, `6789`, etc.)
/// - Rejects known high-risk PINs (`1357`, `2468`, `1990`, `2000`, `2026`, `1405`, `1212`, `0852`)
pub fn validate_strong_afpay_pin(pin: &str) -> Result<(), CryptoError> {
    let bytes = pin.as_bytes();
    if bytes.len() != 4 {
        return Err(CryptoError::InvalidPinLength);
    }
    if !bytes.iter().all(|b| b.is_ascii_digit()) {
        return Err(CryptoError::NonNumericPin);
    }

    let d: [i16; 4] = [
        i16::from(bytes[0] - b'0'),
        i16::from(bytes[1] - b'0'),
        i16::from(bytes[2] - b'0'),
        i16::from(bytes[3] - b'0'),
    ];

    // All identical digits (e.g. 1111, 7777)
    if d[0] == d[1] && d[1] == d[2] && d[2] == d[3] {
        return Err(CryptoError::WeakPin);
    }

    // Paired repetition (e.g. 1212, 1122, 1221)
    if (d[0] == d[2] && d[1] == d[3])
        || (d[0] == d[1] && d[2] == d[3])
        || (d[0] == d[3] && d[1] == d[2])
    {
        return Err(CryptoError::WeakPin);
    }

    // Strict arithmetic progression (+1, -1, +2, -2)
    let diff1 = d[1] - d[0];
    let diff2 = d[2] - d[1];
    let diff3 = d[3] - d[2];
    if diff1 == diff2 && diff2 == diff3 && (diff1.abs() == 1 || diff1.abs() == 2) {
        return Err(CryptoError::WeakPin);
    }

    const BLOCKLIST: &[&str] = &[
        "1990", "1995", "1998", "1999", "2000", "2001", "2024", "2025", "2026", "1403", "1404",
        "1405", "0852", "2580", "1004", "6969",
    ];
    if BLOCKLIST.contains(&pin) {
        return Err(CryptoError::WeakPin);
    }

    Ok(())
}

/// Validates and normalizes an Afghanistan MSISDN to `+937XXXXXXXX` (all 5 Afghan carriers).
pub fn normalize_afghan_phone(raw: &str) -> Result<String, CryptoError> {
    let digits: String = raw.chars().filter(|c| c.is_ascii_digit()).collect();
    let local = if let Some(rest) = digits.strip_prefix("0093") {
        rest
    } else if let Some(rest) = digits.strip_prefix("93") {
        rest
    } else if let Some(rest) = digits.strip_prefix('0') {
        rest
    } else {
        digits.as_str()
    };

    if local.len() != 9 || !local.starts_with('7') {
        return Err(CryptoError::InvalidAfghanPhone);
    }

    let prefix = &local[0..2];
    const VALID_PREFIXES: &[&str] = &["70", "71", "72", "73", "74", "76", "77", "78", "79"];
    if !VALID_PREFIXES.contains(&prefix) {
        return Err(CryptoError::InvalidAfghanPhone);
    }

    Ok(format!("+93{local}"))
}

/// Validates an Afghanistan IBAN (`AF` + 2 check digits + 24 alphanumeric = 28 chars, ISO 13616 MOD-97).
pub fn validate_afghan_iban(iban_raw: &str) -> Result<String, CryptoError> {
    let cleaned: String = iban_raw
        .chars()
        .filter(|c| !c.is_ascii_whitespace() && *c != '-')
        .map(|c| c.to_ascii_uppercase())
        .collect();

    if cleaned.len() != 28 || !cleaned.starts_with("AF") {
        return Err(CryptoError::InvalidAfghanIban);
    }
    if !cleaned.chars().all(|c| c.is_ascii_alphanumeric()) {
        return Err(CryptoError::InvalidAfghanIban);
    }

    // ISO 7064 Mod-97-10 check: move first 4 chars to end, replace A-Z with 10-35, remainder must be 1.
    let rearranged = format!("{}{}", &cleaned[4..], &cleaned[0..4]);
    let mut remainder: u32 = 0;
    for ch in rearranged.chars() {
        if let Some(d) = ch.to_digit(10) {
            remainder = (remainder * 10 + d) % 97;
        } else {
            let val = (ch as u32) - ('A' as u32) + 10;
            remainder = (remainder * 100 + val) % 97;
        }
    }

    if remainder != 1 {
        return Err(CryptoError::InvalidAfghanIban);
    }

    Ok(cleaned)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn enforces_afpay_strong_pin_policy() {
        assert!(validate_strong_afpay_pin("1111").is_err());
        assert!(validate_strong_afpay_pin("1234").is_err());
        assert!(validate_strong_afpay_pin("9876").is_err());
        assert!(validate_strong_afpay_pin("1212").is_err());
        assert!(validate_strong_afpay_pin("1357").is_err());
        assert!(validate_strong_afpay_pin("2026").is_err());
        assert!(validate_strong_afpay_pin("4829").is_ok());
        assert!(validate_strong_afpay_pin("7391").is_ok());
    }

    #[test]
    fn normalizes_all_afghan_carrier_prefixes() {
        assert_eq!(normalize_afghan_phone("077 456 7890"), Ok("+93774567890".into()));
        assert_eq!(normalize_afghan_phone("+93791234567"), Ok("+93791234567".into()));
        assert_eq!(normalize_afghan_phone("0751234567"), Err(CryptoError::InvalidAfghanPhone));
    }

    #[test]
    fn signs_and_verifies_hmac_sha256() {
        let key = b"strongbox-wrapped-session-key-32b";
        let payload = b"transfer:AFN:150000:uuidv7";
        let sig = sign_hmac_sha256(key, payload).unwrap();
        assert!(verify_hmac_sha256(key, payload, &sig));
        assert!(!verify_hmac_sha256(key, b"tampered", &sig));
    }
}
