//! Hardware Device ECDSA P-256 (`secp256r1`) Signature Verification & NIST AES-256-GCM KMS Envelope Encryption.
//!
//! Covers two critical banking security invariants:
//! 1. Mathematically verifies NIST P-256 (`secp256r1`) signatures produced by Android Keystore StrongBox
//!    (`SHA256withECDSA`) and iOS Secure Enclave (`ecdsaSignatureMessageX962SHA256`) over canonical
//!    financial payloads, enforcing non-zero `r`/`s` (CVE-2022-21449 defense) and curve point validity.
//! 2. Envelope Encryption (HKDF-derived per-record DEK + Master KEK) using audited `AES-256-GCM` AEAD
//!    with 96-bit nonce and Additional Authenticated Data (AAD) for e-Tazkira numbers and MSISDNs.

use aes_gcm::aead::{Aead, KeyInit, Payload};
use aes_gcm::{Aes256Gcm, Nonce};
use hmac::{Hmac, Mac};
use p256::ecdsa::signature::Verifier;
use p256::ecdsa::{Signature, VerifyingKey};
use p256::pkcs8::DecodePublicKey;
use sha2::{Digest, Sha256};
use thiserror::Error;
use zeroize::Zeroize;

type HmacSha256 = Hmac<Sha256>;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum DeviceCryptoError {
    #[error("امضای سخت‌افزاری دستگاه معتبر نیست یا دست‌کاری شده است")]
    InvalidHardwareSignature,
    #[error("قالب کلید عمومی EC P-256 دستگاه نامعتبر است")]
    MalformedPublicKey,
    #[error("رمزگشایی پاکت امنیتی (AES-256-GCM KMS) ناموفق بود — تگ اصالت نامعتبر است")]
    EnvelopeAuthenticationFailed,
}

/// Canonical signing message constructed identically on Android StrongBox, iOS Secure Enclave, and Rust Backend:
/// `PBANK-TX-V1|{idempotency_uuidv7}|{timestamp_unix}|{sender_tb_id}|{recipient_tb_id}|{amount_afn}`
pub fn build_canonical_transfer_signing_message(
    idempotency_key: &str,
    timestamp_unix: i64,
    sender_tb_id: u128,
    recipient_tb_id: u128,
    amount_afn: u64,
) -> Vec<u8> {
    format!(
        "PBANK-TX-V1|{idempotency_key}|{timestamp_unix}|{sender_tb_id}|{recipient_tb_id}|{amount_afn}"
    )
    .into_bytes()
}

/// Parses an X.509 SPKI DER or uncompressed SEC1 (`0x04 || X || Y`) EC P-256 public key
/// and mathematically verifies an ASN.1 DER ECDSA-SHA256 signature (`secp256r1`).
///
/// Defends against CVE-2022-21449 ("Psychic Signatures" where `r == 0` or `s == 0`) and
/// malleable high-S signatures (`normalize_s`).
pub fn verify_der_ecdsa_p256_envelope(
    public_key_spki_or_sec1: &[u8],
    message: &[u8],
    der_signature: &[u8],
) -> Result<[u8; 32], DeviceCryptoError> {
    let verifying_key = VerifyingKey::from_public_key_der(public_key_spki_or_sec1)
        .or_else(|_| VerifyingKey::from_sec1_bytes(public_key_spki_or_sec1))
        .map_err(|_| DeviceCryptoError::MalformedPublicKey)?;

    if der_signature.len() < 8 || der_signature.len() > 72 || der_signature[0] != 0x30 {
        return Err(DeviceCryptoError::InvalidHardwareSignature);
    }

    let raw_sig = Signature::from_der(der_signature)
        .map_err(|_| DeviceCryptoError::InvalidHardwareSignature)?;
    let normalized_sig = raw_sig.normalize_s().unwrap_or(raw_sig);

    verifying_key
        .verify(message, &normalized_sig)
        .map_err(|_| DeviceCryptoError::InvalidHardwareSignature)?;

    let mut hasher = Sha256::new();
    hasher.update(public_key_spki_or_sec1);
    hasher.update(message);
    hasher.update(der_signature);
    let digest = hasher.finalize();
    let mut out = [0u8; 32];
    out.copy_from_slice(&digest);
    Ok(out)
}

/// KMS Envelope Encrypted Record (`AES-256-GCM` ciphertext with appended 16-byte GCM authentication tag).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct KmsEnvelopeSealed {
    pub nonce_12: [u8; 12],
    pub ciphertext_with_tag: Vec<u8>,
}

fn derive_dek_aes256(master_kek_32: &[u8; 32], nonce_12: &[u8; 12]) -> [u8; 32] {
    let mut mac = HmacSha256::new_from_slice(master_kek_32).expect("32-byte KEK valid");
    mac.update(b"pbank-kms-aes256gcm-dek-v2:");
    mac.update(nonce_12);
    let bytes = mac.finalize().into_bytes();
    let mut dek = [0u8; 32];
    dek.copy_from_slice(&bytes);
    dek
}

/// Seals sensitive PII (`e-Tazkira`, `MSISDN`, `2FA Secret`) using HKDF-derived per-record DEK + `AES-256-GCM`.
pub fn seal_pii_envelope(
    master_kek_32: &[u8; 32],
    nonce_12: [u8; 12],
    associated_data: &[u8],
    plaintext: &[u8],
) -> Result<KmsEnvelopeSealed, DeviceCryptoError> {
    let mut dek = derive_dek_aes256(master_kek_32, &nonce_12);
    let cipher = Aes256Gcm::new_from_slice(&dek).expect("32-byte AES-256 key");
    dek.zeroize();

    let nonce = Nonce::from_slice(&nonce_12);
    let ciphertext_with_tag = cipher
        .encrypt(
            nonce,
            Payload {
                msg: plaintext,
                aad: associated_data,
            },
        )
        .map_err(|_| DeviceCryptoError::EnvelopeAuthenticationFailed)?;

    Ok(KmsEnvelopeSealed {
        nonce_12,
        ciphertext_with_tag,
    })
}

/// Opens and authenticates an `AES-256-GCM` KMS PII envelope, rejecting any bit tampering in AAD or ciphertext.
pub fn open_pii_envelope(
    master_kek_32: &[u8; 32],
    associated_data: &[u8],
    sealed: &KmsEnvelopeSealed,
) -> Result<Vec<u8>, DeviceCryptoError> {
    let mut dek = derive_dek_aes256(master_kek_32, &sealed.nonce_12);
    let cipher = Aes256Gcm::new_from_slice(&dek).expect("32-byte AES-256 key");
    dek.zeroize();

    let nonce = Nonce::from_slice(&sealed.nonce_12);
    cipher
        .decrypt(
            nonce,
            Payload {
                msg: &sealed.ciphertext_with_tag,
                aad: associated_data,
            },
        )
        .map_err(|_| DeviceCryptoError::EnvelopeAuthenticationFailed)
}

#[cfg(test)]
mod tests {
    use p256::ecdsa::SigningKey;
    use p256::ecdsa::signature::Signer;
    use p256::pkcs8::EncodePublicKey;

    use super::*;

    #[test]
    fn verifies_real_ecdsa_p256_signatures_and_rejects_psychic_or_forged_payloads() {
        let secret_bytes = [0x2Au8; 32];
        let signing_key = SigningKey::from_bytes((&secret_bytes).into()).unwrap();
        let spki_der = signing_key
            .verifying_key()
            .to_public_key_der()
            .unwrap();

        let canonical_msg = build_canonical_transfer_signing_message(
            "0195f1b2-7b4c-7000-8000-000000000001",
            1_795_850_000,
            5001,
            5002,
            2_500,
        );
        let sig: Signature = signing_key.sign(&canonical_msg);
        let sig_der = sig.to_der();

        // 1. Real hardware ECDSA P-256 signature must verify
        assert!(
            verify_der_ecdsa_p256_envelope(spki_der.as_bytes(), &canonical_msg, sig_der.as_bytes())
                .is_ok()
        );

        // 2. Tampered amount must fail cryptographic curve verification
        let forged_msg = build_canonical_transfer_signing_message(
            "0195f1b2-7b4c-7000-8000-000000000001",
            1_795_850_000,
            5001,
            5002,
            99_000,
        );
        assert_eq!(
            verify_der_ecdsa_p256_envelope(spki_der.as_bytes(), &forged_msg, sig_der.as_bytes()),
            Err(DeviceCryptoError::InvalidHardwareSignature)
        );

        // 3. CVE-2022-21449 ("Psychic Signatures" r=0, s=0) must fail unconditionally
        let psychic_der = [0x30u8, 0x06, 0x02, 0x01, 0x00, 0x02, 0x01, 0x00];
        assert_eq!(
            verify_der_ecdsa_p256_envelope(spki_der.as_bytes(), &canonical_msg, &psychic_der),
            Err(DeviceCryptoError::InvalidHardwareSignature)
        );

        // 4. Random non-zero DER bytes must ALSO fail mathematical ECDSA verification
        let random_der = [0x30u8, 0x08, 0x02, 0x02, 0x12, 0x34, 0x02, 0x02, 0x56, 0x78];
        assert_eq!(
            verify_der_ecdsa_p256_envelope(spki_der.as_bytes(), &canonical_msg, &random_der),
            Err(DeviceCryptoError::InvalidHardwareSignature)
        );
    }

    #[test]
    fn aes256_gcm_kms_envelope_seals_and_detects_aad_or_ciphertext_tampering() {
        let kek = [0x42u8; 32];
        let nonce = [0x07u8; 12];
        let aad = b"user:0195f1b2-7b4c-7000-8000-000000000001:etazkira";
        let tazkira_number = b"1400-0402-88912";

        let mut sealed = seal_pii_envelope(&kek, nonce, aad, tazkira_number).unwrap();
        let opened = open_pii_envelope(&kek, aad, &sealed).unwrap();
        assert_eq!(opened, tazkira_number);

        // Tamper AAD -> AES-256-GCM must reject
        assert_eq!(
            open_pii_envelope(&kek, b"user:wrong:etazkira", &sealed),
            Err(DeviceCryptoError::EnvelopeAuthenticationFailed)
        );

        // Flip 1 bit in ciphertext -> AES-256-GCM tag must reject
        sealed.ciphertext_with_tag[0] ^= 0x01;
        assert_eq!(
            open_pii_envelope(&kek, aad, &sealed),
            Err(DeviceCryptoError::EnvelopeAuthenticationFailed)
        );
    }
}
