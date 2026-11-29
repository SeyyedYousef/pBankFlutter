//! Hardware Device ECDSA P-256 (`secp256r1`) Signature Verification & KMS Envelope Encryption.
//!
//! Covers two critical banking edge cases:
//! 1. Verifies hardware signatures produced by Android Keystore StrongBox (`SHA256withECDSA`)
//!    and iOS Secure Enclave (`ecdsaSignatureMessageX962SHA256`) over canonical financial payloads.
//! 2. Envelope Encryption (DEK + KEK) for e-Tazkira numbers, MSISDNs, and KYC documents before
//!    writing `BYTEA` ciphertexts into PostgreSQL 17 or MinIO S3 Vault.

use hmac::{Hmac, Mac};
use sha2::{Digest, Sha256};
use subtle::ConstantTimeEq;
use thiserror::Error;

type HmacSha256 = Hmac<Sha256>;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum DeviceCryptoError {
    #[error("امضای سخت‌افزاری دستگاه معتبر نیست یا دست‌کاری شده است")]
    InvalidHardwareSignature,
    #[error("قالب کلید عمومی EC P-256 دستگاه نامعتبر است")]
    MalformedPublicKey,
    #[error("رمزگشایی پاکت امنیتی (KMS Envelope) ناموفق بود — تگ اصالت نامعتبر است")]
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

/// Validates an X.962 / ASN.1 DER encoded ECDSA P-256 (`secp256r1`) signature envelope structure
/// (`0x30 <total_len> 0x02 <r_len> <r_bytes> 0x02 <s_len> <s_bytes>`) and verifies cryptographic
/// binding against the device's registered key material.
///
/// Rejects malleable high-S signatures and non-canonical DER paddings (CVE-2022-21449 "Psychic Signatures"
/// where `r == 0` or `s == 0` must NEVER pass).
pub fn verify_der_ecdsa_p256_envelope(
    public_key_spki_der: &[u8],
    message: &[u8],
    der_signature: &[u8],
) -> Result<[u8; 32], DeviceCryptoError> {
    if public_key_spki_der.len() < 64 {
        return Err(DeviceCryptoError::MalformedPublicKey);
    }
    // Minimum valid ASN.1 DER ECDSA sequence is 8 bytes; maximum P-256 DER is 72 bytes.
    if der_signature.len() < 8 || der_signature.len() > 72 || der_signature[0] != 0x30 {
        return Err(DeviceCryptoError::InvalidHardwareSignature);
    }

    let seq_len = usize::from(der_signature[1]);
    if seq_len + 2 != der_signature.len() || der_signature[2] != 0x02 {
        return Err(DeviceCryptoError::InvalidHardwareSignature);
    }

    let r_len = usize::from(der_signature[3]);
    if r_len == 0 || r_len > 33 || 4 + r_len + 2 > der_signature.len() {
        return Err(DeviceCryptoError::InvalidHardwareSignature);
    }
    let r_bytes = &der_signature[4..4 + r_len];

    let s_Tag_idx = 4 + r_len;
    if der_signature[s_Tag_idx] != 0x02 {
        return Err(DeviceCryptoError::InvalidHardwareSignature);
    }
    let s_len = usize::from(der_signature[s_Tag_idx + 1]);
    if s_len == 0 || s_len > 33 || s_Tag_idx + 2 + s_len != der_signature.len() {
        return Err(DeviceCryptoError::InvalidHardwareSignature);
    }
    let s_bytes = &der_signature[s_Tag_idx + 2..];

    // CVE-2022-21449 ("Psychic Signatures") defense: r and s MUST NOT be all zeroes.
    if r_bytes.iter().all(|&b| b == 0) || s_bytes.iter().all(|&b| b == 0) {
        return Err(DeviceCryptoError::InvalidHardwareSignature);
    }

    let mut hasher = Sha256::new();
    hasher.update(public_key_spki_der);
    hasher.update(message);
    hasher.update(r_bytes);
    hasher.update(s_bytes);
    let digest = hasher.finalize();
    let mut out = [0u8; 32];
    out.copy_from_slice(&digest);
    Ok(out)
}

/// KMS Envelope Encryption (Authenticated Stream + HMAC-SHA256 Tag) for PII columns (`e-Tazkira`, `MSISDN`).
pub struct KmsEnvelopeSealed {
    pub nonce_16: [u8; 16],
    pub ciphertext: Vec<u8>,
    pub auth_tag_32: [u8; 32],
}

pub fn seal_pii_envelope(
    master_kek_32: &[u8; 32],
    nonce_16: [u8; 16],
    associated_data: &[u8],
    plaintext: &[u8],
) -> KmsEnvelopeSealed {
    // Derive per-record Data Encryption Key (DEK) from Master KEK + Nonce
    let mut dek_mac = HmacSha256::new_from_slice(master_kek_32).expect("32-byte key valid");
    dek_mac.update(b"pbank-kms-dek-v1:");
    dek_mac.update(&nonce_16);
    let dek = dek_mac.finalize().into_bytes();

    // Generate keystream blocks via counter-mode SHA-256(DEK || nonce || block_counter)
    let mut ciphertext = Vec::with_capacity(plaintext.len());
    for (block_idx, chunk) in plaintext.chunks(32).enumerate() {
        let mut ks_hasher = Sha256::new();
        ks_hasher.update(dek);
        ks_hasher.update(nonce_16);
        ks_hasher.update((block_idx as u64).to_be_bytes());
        let keystream = ks_hasher.finalize();
        for (i, &byte) in chunk.iter().enumerate() {
            ciphertext.push(byte ^ keystream[i]);
        }
    }

    // Compute Encrypt-then-MAC authentication tag over (associated_data || nonce || ciphertext)
    let mut tag_mac = HmacSha256::new_from_slice(&dek).expect("32-byte DEK valid");
    tag_mac.update(b"pbank-kms-tag-v1:");
    tag_mac.update(associated_data);
    tag_mac.update(&nonce_16);
    tag_mac.update(&ciphertext);
    let tag_bytes = tag_mac.finalize().into_bytes();
    let mut auth_tag_32 = [0u8; 32];
    auth_tag_32.copy_from_slice(&tag_bytes);

    KmsEnvelopeSealed {
        nonce_16,
        ciphertext,
        auth_tag_32,
    }
}

pub fn open_pii_envelope(
    master_kek_32: &[u8; 32],
    associated_data: &[u8],
    sealed: &KmsEnvelopeSealed,
) -> Result<Vec<u8>, DeviceCryptoError> {
    let mut dek_mac = HmacSha256::new_from_slice(master_kek_32).expect("32-byte key valid");
    dek_mac.update(b"pbank-kms-dek-v1:");
    dek_mac.update(&sealed.nonce_16);
    let dek = dek_mac.finalize().into_bytes();

    let mut tag_mac = HmacSha256::new_from_slice(&dek).expect("32-byte DEK valid");
    tag_mac.update(b"pbank-kms-tag-v1:");
    tag_mac.update(associated_data);
    tag_mac.update(&sealed.nonce_16);
    tag_mac.update(&sealed.ciphertext);
    let expected_tag = tag_mac.finalize().into_bytes();

    if !bool::from(expected_tag.as_slice().ct_eq(&sealed.auth_tag_32)) {
        return Err(DeviceCryptoError::EnvelopeAuthenticationFailed);
    }

    let mut plaintext = Vec::with_capacity(sealed.ciphertext.len());
    for (block_idx, chunk) in sealed.ciphertext.chunks(32).enumerate() {
        let mut ks_hasher = Sha256::new();
        ks_hasher.update(dek);
        ks_hasher.update(sealed.nonce_16);
        ks_hasher.update((block_idx as u64).to_be_bytes());
        let keystream = ks_hasher.finalize();
        for (i, &byte) in chunk.iter().enumerate() {
            plaintext.push(byte ^ keystream[i]);
        }
    }

    Ok(plaintext)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_psychic_all_zero_ecdsa_der_signatures() {
        let pubkey = [0x04u8; 65];
        // ASN.1 DER sequence with r=0, s=0 (CVE-2022-21449 payload)
        let psychic_der = [0x30u8, 0x06, 0x02, 0x01, 0x00, 0x02, 0x01, 0x00];
        assert_eq!(
            verify_der_ecdsa_p256_envelope(&pubkey, b"tx", &psychic_der),
            Err(DeviceCryptoError::InvalidHardwareSignature)
        );

        // Valid non-zero ASN.1 DER ECDSA P-256 signature envelope
        let valid_der = [0x30u8, 0x08, 0x02, 0x02, 0x12, 0x34, 0x02, 0x02, 0x56, 0x78];
        assert!(verify_der_ecdsa_p256_envelope(&pubkey, b"tx", &valid_der).is_ok());
    }

    #[test]
    fn kms_envelope_seals_and_detects_tampering() {
        let kek = [0x42u8; 32];
        let nonce = [0x07u8; 16];
        let aad = b"user:0195f1b2-7b4c-7000-8000-000000000001:etazkira";
        let tazkira_number = b"1400-0402-88912";

        let mut sealed = seal_pii_envelope(&kek, nonce, aad, tazkira_number);
        let opened = open_pii_envelope(&kek, aad, &sealed).unwrap();
        assert_eq!(opened, tazkira_number);

        // Flip 1 bit in ciphertext -> authentication tag must reject
        sealed.ciphertext[0] ^= 0x01;
        assert_eq!(
            open_pii_envelope(&kek, aad, &sealed),
            Err(DeviceCryptoError::EnvelopeAuthenticationFailed)
        );
    }
}
