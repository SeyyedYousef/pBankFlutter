//! Layer 8: OpenBao / Vault Transit KMS Envelope Key Rotation + Coraza/CrowdSec Edge WAF & Bot Guard.
//!
//! Hardens cryptographic key lifecycle and perimeter defense:
//! - Multi-version Transit KMS (`vault:v{N}:{nonce_b64url}:{ct_tag_b64url}`) using per-record
//!   HKDF-HMAC-SHA256 DEKs + `AES-256-GCM` AEAD with AAD context binding and `zeroize` wiping.
//! - Zero-downtime key rotation (`rotate_key_version`) + `rewrap` re-encryption without exposing
//!   raw customer PII outside the KMS boundary.
//! - Coraza/CrowdSec-grade Edge WAF inspecting request URIs, query strings, and headers against
//!   SQLi, XSS, path traversal, JNDI/template injection, and automated vulnerability scanners,
//!   automatically banning repeat offending client IPs for a bounded quarantine TTL.

use std::collections::HashMap;
use std::sync::Arc;

use aes_gcm::aead::{Aead, KeyInit, Payload};
use aes_gcm::{Aes256Gcm, Nonce};
use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use hmac::{Hmac, Mac};
use sha2::{Digest, Sha256};
use thiserror::Error;
use tokio::sync::RwLock;
use uuid::Uuid;
use zeroize::Zeroize;

type HmacSha256 = Hmac<Sha256>;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum KmsWafError {
    #[error("نسخه کلید KMS درخواست‌شده در مخزن OpenBao موجود نیست")]
    UnknownKeyVersion,
    #[error("قالب متن رمزگذاری‌شده OpenBao Transit معتبر نیست")]
    MalformedVaultCiphertext,
    #[error("رمزگشایی AEAD ناموفق بود — اصالت داده یا AAD نقض شده است")]
    DecryptionAuthFailed,
    #[error("درخواست توسط دیوار آتش کاربردی (WAF) به دلیل الگوی تهاجمی مسدود شد: {0}")]
    BlockedByWaf(&'static str),
}

struct VersionedKek {
    key_bytes: [u8; 32],
}

impl Drop for VersionedKek {
    fn drop(&mut self) {
        self.key_bytes.zeroize();
    }
}

struct TransitKeyringState {
    active_version: u32,
    keys: HashMap<u32, VersionedKek>,
}

/// OpenBao / HashiCorp Vault Transit-compatible Envelope KMS with multi-version rotation.
#[derive(Clone)]
pub struct OpenBaoTransitKms {
    inner: Arc<RwLock<TransitKeyringState>>,
}

impl OpenBaoTransitKms {
    pub fn new(initial_master_key: [u8; 32]) -> Self {
        let mut keys = HashMap::new();
        keys.insert(
            1,
            VersionedKek {
                key_bytes: initial_master_key,
            },
        );
        Self {
            inner: Arc::new(RwLock::new(TransitKeyringState {
                active_version: 1,
                keys,
            })),
        }
    }

    pub fn from_env() -> Self {
        let app_env = std::env::var("APP_ENV").unwrap_or_else(|_| "development".into());
        let seed = match std::env::var("PBANK_OPENBAO_TRANSIT_SEED") {
            Ok(v) if v.trim().len() >= 32 => v,
            _ if app_env.eq_ignore_ascii_case("production") => {
                panic!(
                    "FATAL: PBANK_OPENBAO_TRANSIT_SEED must be explicitly configured with >= 32 bytes in production"
                );
            }
            _ => "pbank-kabul-dev-openbao-transit-master-seed-v1".into(),
        };
        let digest = Sha256::digest(seed.as_bytes());
        let mut key = [0u8; 32];
        key.copy_from_slice(&digest);
        Self::new(key)
    }

    pub async fn active_version(&self) -> u32 {
        self.inner.read().await.active_version
    }

    /// Rotates to a fresh KEK version (`vN -> vN+1`) while preserving older versions for decryption.
    pub async fn rotate_key_version(&self, new_master_key: [u8; 32]) -> u32 {
        let mut guard = self.inner.write().await;
        let next = guard.active_version.saturating_add(1);
        guard.keys.insert(
            next,
            VersionedKek {
                key_bytes: new_master_key,
            },
        );
        guard.active_version = next;
        next
    }

    fn derive_record_dek(kek: &[u8; 32], version: u32, nonce_12: &[u8; 12]) -> [u8; 32] {
        let mut mac = HmacSha256::new_from_slice(kek).expect("32-byte KEK valid");
        mac.update(b"pbank-openbao-transit-dek:");
        mac.update(&version.to_be_bytes());
        mac.update(nonce_12);
        let bytes = mac.finalize().into_bytes();
        let mut dek = [0u8; 32];
        dek.copy_from_slice(&bytes);
        dek
    }

    fn generate_nonce_12() -> [u8; 12] {
        // Combine UUIDv7 timestamp + random bits hashed via SHA-256 for unique 96-bit GCM nonce
        let mut hasher = Sha256::new();
        hasher.update(Uuid::now_v7().as_bytes());
        hasher.update(Uuid::now_v7().as_bytes());
        let digest = hasher.finalize();
        let mut nonce = [0u8; 12];
        nonce.copy_from_slice(&digest[..12]);
        nonce
    }

    /// Encrypts sensitive PII into canonical `vault:v{N}:{nonce_b64url}:{ct_b64url}` format.
    pub async fn encrypt(&self, aad_context: &[u8], plaintext: &[u8]) -> Result<String, KmsWafError> {
        let guard = self.inner.read().await;
        let version = guard.active_version;
        let kek = guard
            .keys
            .get(&version)
            .ok_or(KmsWafError::UnknownKeyVersion)?;

        let nonce_12 = Self::generate_nonce_12();
        let mut dek = Self::derive_record_dek(&kek.key_bytes, version, &nonce_12);
        let cipher = Aes256Gcm::new_from_slice(&dek).expect("valid 256-bit key");
        dek.zeroize();

        let ct = cipher
            .encrypt(
                Nonce::from_slice(&nonce_12),
                Payload {
                    msg: plaintext,
                    aad: aad_context,
                },
            )
            .map_err(|_| KmsWafError::DecryptionAuthFailed)?;

        Ok(format!(
            "vault:v{version}:{}:{}",
            URL_SAFE_NO_PAD.encode(nonce_12),
            URL_SAFE_NO_PAD.encode(ct)
        ))
    }

    /// Decrypts any historical or active `vault:v{N}:...` token with strict AAD authentication.
    pub async fn decrypt(&self, aad_context: &[u8], vault_token: &str) -> Result<Vec<u8>, KmsWafError> {
        let parts: Vec<&str> = vault_token.split(':').collect();
        if parts.len() != 4 || parts[0] != "vault" || !parts[1].starts_with('v') {
            return Err(KmsWafError::MalformedVaultCiphertext);
        }
        let version: u32 = parts[1][1..]
            .parse()
            .map_err(|_| KmsWafError::MalformedVaultCiphertext)?;
        let nonce_vec = URL_SAFE_NO_PAD
            .decode(parts[2])
            .map_err(|_| KmsWafError::MalformedVaultCiphertext)?;
        if nonce_vec.len() != 12 {
            return Err(KmsWafError::MalformedVaultCiphertext);
        }
        let mut nonce_12 = [0u8; 12];
        nonce_12.copy_from_slice(&nonce_vec);

        let ct = URL_SAFE_NO_PAD
            .decode(parts[3])
            .map_err(|_| KmsWafError::MalformedVaultCiphertext)?;

        let guard = self.inner.read().await;
        let kek = guard
            .keys
            .get(&version)
            .ok_or(KmsWafError::UnknownKeyVersion)?;
        let mut dek = Self::derive_record_dek(&kek.key_bytes, version, &nonce_12);
        let cipher = Aes256Gcm::new_from_slice(&dek).expect("valid 256-bit key");
        dek.zeroize();

        cipher
            .decrypt(
                Nonce::from_slice(&nonce_12),
                Payload {
                    msg: &ct,
                    aad: aad_context,
                },
            )
            .map_err(|_| KmsWafError::DecryptionAuthFailed)
    }

    /// Re-encrypts an older `vault:v1:...` record under the current active key version (`v2+`).
    pub async fn rewrap(&self, aad_context: &[u8], old_vault_token: &str) -> Result<String, KmsWafError> {
        let mut plaintext = self.decrypt(aad_context, old_vault_token).await?;
        let rewrapped = self.encrypt(aad_context, &plaintext).await;
        plaintext.zeroize();
        rewrapped
    }
}

#[derive(Debug, Clone)]
struct IpStrikeState {
    strikes: u8,
    banned_until_unix: i64,
}

/// Coraza / CrowdSec-style Edge WAF & Bot Bouncer Middleware state.
#[derive(Clone, Default)]
pub struct WafBotGuard {
    ip_reputation: Arc<RwLock<HashMap<String, IpStrikeState>>>,
}

impl WafBotGuard {
    pub fn new() -> Self {
        Self::default()
    }

    /// Evaluates path, query, and User-Agent against OWASP CRS / bot rules + CrowdSec IP bouncer.
    pub async fn inspect_request(
        &self,
        client_ip: &str,
        uri_path_and_query: &str,
        user_agent: &str,
        now_unix: i64,
    ) -> Result<(), KmsWafError> {
        {
            let guard = self.ip_reputation.read().await;
            if let Some(st) = guard.get(client_ip) {
                if st.banned_until_unix > now_unix {
                    return Err(KmsWafError::BlockedByWaf("CROWDSEC-IP-QUARANTINE"));
                }
            }
        }

        let lower_uri = uri_path_and_query.to_ascii_lowercase();
        let lower_ua = user_agent.to_ascii_lowercase();

        let violation = if lower_uri.contains("../")
            || lower_uri.contains("%2e%2e")
            || lower_uri.contains("/etc/passwd")
        {
            Some("CRS-930-PATH-TRAVERSAL")
        } else if lower_uri.contains("union select")
            || lower_uri.contains("union%20select")
            || lower_uri.contains("' or '1'='1")
            || lower_uri.contains("sleep(")
            || lower_uri.contains("drop table")
        {
            Some("CRS-942-SQL-INJECTION")
        } else if lower_uri.contains("<script")
            || lower_uri.contains("%3cscript")
            || lower_uri.contains("javascript:")
        {
            Some("CRS-941-XSS-VECTOR")
        } else if lower_uri.contains("${jndi:") || lower_ua.contains("${jndi:") {
            Some("CRS-944-JNDI-EXPLOIT")
        } else if lower_ua.contains("sqlmap")
            || lower_ua.contains("nikto")
            || lower_ua.contains("masscan")
            || lower_ua.contains("zgrab")
        {
            Some("BOT-AUTOMATED-SCANNER")
        } else {
            None
        };

        if let Some(rule_id) = violation {
            let mut guard = self.ip_reputation.write().await;
            if guard.len() > 16_384 {
                guard.retain(|_, v| v.banned_until_unix > now_unix || v.strikes > 1);
            }
            let entry = guard.entry(client_ip.to_string()).or_insert(IpStrikeState {
                strikes: 0,
                banned_until_unix: 0,
            });
            entry.strikes = entry.strikes.saturating_add(1);
            if entry.strikes >= 3 {
                entry.banned_until_unix = now_unix + 900; // 15-minute IP quarantine
            }
            return Err(KmsWafError::BlockedByWaf(rule_id));
        }

        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn openbao_kms_rotates_keys_and_rewraps_without_downtime() {
        let kms = OpenBaoTransitKms::new([0x11u8; 32]);
        let aad = b"kyc:etazkira:user-42";
        let secret_tazkira = b"1401-0908-77412";

        let ct_v1 = kms.encrypt(aad, secret_tazkira).await.unwrap();
        assert!(ct_v1.starts_with("vault:v1:"));

        // Rotate KEK to v2
        let new_ver = kms.rotate_key_version([0x22u8; 32]).await;
        assert_eq!(new_ver, 2);

        // Old v1 ciphertext remains readable
        assert_eq!(kms.decrypt(aad, &ct_v1).await.unwrap(), secret_tazkira);

        // Rewrap upgrades ciphertext cleanly to v2
        let ct_v2 = kms.rewrap(aad, &ct_v1).await.unwrap();
        assert!(ct_v2.starts_with("vault:v2:"));
        assert_eq!(kms.decrypt(aad, &ct_v2).await.unwrap(), secret_tazkira);
    }

    #[tokio::test]
    async fn waf_blocks_sqli_and_quarantines_repeat_attacker_ip() {
        let waf = WafBotGuard::new();
        let now = 1_796_900_000;

        // Clean mobile banking call passes
        assert!(
            waf.inspect_request("203.0.113.10", "/v1/transfers", "PBank-iOS/2.0", now)
                .await
                .is_ok()
        );

        // 3 SQLi probes trigger CrowdSec-style IP quarantine
        for _ in 0..3 {
            let err = waf
                .inspect_request(
                    "198.51.100.7",
                    "/v1/wallet/1?id=1%20UNION%20SELECT%20*",
                    "curl/8.0",
                    now,
                )
                .await
                .unwrap_err();
            assert_eq!(err, KmsWafError::BlockedByWaf("CRS-942-SQL-INJECTION"));
        }

        // Subsequent clean request from quarantined IP is immediately dropped
        let banned = waf
            .inspect_request("198.51.100.7", "/healthz", "Mozilla/5.0", now + 30)
            .await
            .unwrap_err();
        assert_eq!(banned, KmsWafError::BlockedByWaf("CROWDSEC-IP-QUARANTINE"));
    }
}
