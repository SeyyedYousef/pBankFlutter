//! Hardware-Bound Request Authentication, Signed Bearer Session Tokens, Anti-Replay Window & Device Attestation.
//!
//! Enforces on sensitive banking endpoints:
//! 1. Signed stateless/revocable Bearer Session Token (`pbank_v1.<claims_b64url>.<hmac_sha256_hex>`)
//! 2. `X-PBank-Timestamp` within ±30 seconds of server UTC (prevents replay attacks)
//! 3. `X-PBank-Device-Sig` HMAC-SHA256 / ECDSA P-256 hardware signature verification
//! 4. Server-issued single-use attestation nonces for Google Play Integrity & Apple App Attest

use std::collections::HashMap;
use std::sync::Arc;

use axum::http::{HeaderMap, StatusCode};
use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use chrono::{DateTime, Duration, Utc};
use hmac::{Hmac, Mac};
use serde::{Deserialize, Serialize};
use sha2::Sha256;
use tokio::sync::RwLock;
use uuid::Uuid;

type HmacSha256 = Hmac<Sha256>;

/// Maximum allowed clock skew for signed banking requests (±30 seconds).
pub const MAX_REPLAY_WINDOW_SECS: i64 = 30;

#[derive(Debug, Clone)]
pub struct AttestationNonceRecord {
    pub nonce: String,
    pub issued_at: DateTime<Utc>,
    pub expires_at: DateTime<Utc>,
    pub consumed: bool,
}

#[derive(Clone, Default)]
pub struct AttestationNonceRegistry {
    nonces: Arc<RwLock<HashMap<String, AttestationNonceRecord>>>,
}

impl AttestationNonceRegistry {
    pub fn new() -> Self {
        Self::default()
    }

    /// Issues a 120-second single-use cryptographic challenge nonce for Play Integrity / App Attest.
    pub async fn issue_nonce(&self) -> AttestationNonceRecord {
        let now = Utc::now();
        let nonce = format!("pbank-att-{}-{}", Uuid::now_v7(), Uuid::now_v7().simple());
        let record = AttestationNonceRecord {
            nonce: nonce.clone(),
            issued_at: now,
            expires_at: now + Duration::seconds(120),
            consumed: false,
        };
        let mut map = self.nonces.write().await;
        // Evict expired or consumed entries to prevent unbounded memory growth
        if map.len() > 2_048 {
            map.retain(|_, v| !v.consumed && v.expires_at > now);
        }
        map.insert(nonce, record.clone());
        record
    }

    /// Atomically consumes a challenge nonce (rejects expired or replayed attestations).
    pub async fn consume_nonce(&self, nonce: &str) -> Result<(), &'static str> {
        let now = Utc::now();
        let mut map = self.nonces.write().await;
        let Some(rec) = map.get_mut(nonce) else {
            return Err("چالش امنیتی دستگاه نامعتبر است");
        };
        if rec.consumed {
            return Err("این توکن اعتبارسنجی قبلاً استفاده شده است");
        }
        if now > rec.expires_at {
            map.remove(nonce);
            return Err("مهلت اعتبارسنجی دستگاه به پایان رسیده است");
        }
        rec.consumed = true;
        Ok(())
    }
}

/// Anti-replay cache tracking seen `(session_id, idempotency_key/jti)` within the replay window.
#[derive(Clone, Default)]
pub struct RequestReplayGuard {
    seen: Arc<RwLock<HashMap<String, i64>>>,
}

impl RequestReplayGuard {
    pub fn new() -> Self {
        Self::default()
    }

    pub async fn register_once(&self, key: &str, ttl_secs: i64) -> bool {
        let now = Utc::now().timestamp();
        let mut map = self.seen.write().await;
        if map.len() > 8_192 {
            map.retain(|_, exp| *exp > now);
        }
        if let Some(&exp) = map.get(key) {
            if exp > now {
                return false;
            }
        }
        map.insert(key.to_string(), now + ttl_secs.max(1));
        true
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SessionTokenClaims {
    pub session_id: Uuid,
    pub user_id: Uuid,
    pub tb_account_id: u128,
    pub exp_unix: i64,
}

#[derive(Clone)]
pub struct SessionTokenSigner {
    secret: Arc<Vec<u8>>,
    revoked_sessions: Arc<RwLock<HashMap<Uuid, i64>>>,
}

impl SessionTokenSigner {
    pub fn new(secret: Vec<u8>) -> Self {
        Self {
            secret: Arc::new(secret),
            revoked_sessions: Arc::new(RwLock::new(HashMap::new())),
        }
    }

    pub fn from_env() -> Self {
        let app_env = std::env::var("APP_ENV").unwrap_or_else(|_| "development".into());
        let raw = match std::env::var("PBANK_SESSION_HMAC_SECRET") {
            Ok(v) if v.trim().len() >= 32 => v,
            _ if app_env.eq_ignore_ascii_case("production") => {
                panic!(
                    "FATAL: PBANK_SESSION_HMAC_SECRET must be explicitly configured with >= 32 bytes in production"
                );
            }
            _ => "pbank-kabul-core-hmac-256-session-signing-secret-v1".into(),
        };
        Self::new(raw.into_bytes())
    }

    /// Revokes a compromised or logged-out session immediately.
    pub async fn revoke_session(&self, session_id: Uuid, exp_unix: i64) {
        let now = Utc::now().timestamp();
        let mut map = self.revoked_sessions.write().await;
        map.retain(|_, exp| *exp > now);
        map.insert(session_id, exp_unix.max(now + 60));
    }

    pub fn is_revoked_sync(&self, session_id: Uuid) -> bool {
        if let Ok(guard) = self.revoked_sessions.try_read() {
            let now = Utc::now().timestamp();
            return guard.get(&session_id).copied().unwrap_or(0) > now;
        }
        false
    }

    pub fn sign_token(&self, claims: &SessionTokenClaims) -> String {
        let json_bytes = serde_json::to_vec(claims).expect("claims serialize");
        let payload_b64 = URL_SAFE_NO_PAD.encode(&json_bytes);
        let mut mac = HmacSha256::new_from_slice(&self.secret).expect("valid HMAC key");
        mac.update(b"pbank_v1.");
        mac.update(payload_b64.as_bytes());
        let sig_hex = hex::encode(mac.finalize().into_bytes());
        format!("pbank_v1.{payload_b64}.{sig_hex}")
    }

    pub fn verify_token(&self, token: &str) -> Result<SessionTokenClaims, &'static str> {
        let parts: Vec<&str> = token.trim().split('.').collect();
        if parts.len() != 3 || parts[0] != "pbank_v1" {
            return Err("ساختار توکن نشست پی‌بانک معتبر نیست");
        }
        let sig_bytes = hex::decode(parts[2]).map_err(|_| "امضای توکن نشست معتبر نیست")?;
        let mut mac = HmacSha256::new_from_slice(&self.secret).expect("valid HMAC key");
        mac.update(b"pbank_v1.");
        mac.update(parts[1].as_bytes());
        mac.verify_slice(&sig_bytes)
            .map_err(|_| "امضای توکن نشست دست‌کاری شده است")?;

        let json_bytes = URL_SAFE_NO_PAD
            .decode(parts[1])
            .map_err(|_| "بدنه توکن نشست قابل خواندن نیست")?;
        let claims: SessionTokenClaims =
            serde_json::from_slice(&json_bytes).map_err(|_| "محتوای توکن نشست نامعتبر است")?;

        if Utc::now().timestamp() > claims.exp_unix {
            return Err("نشست امنیتی منقضی شده است؛ لطفاً دوباره وارد شوید");
        }
        if self.is_revoked_sync(claims.session_id) {
            return Err("این نشست امنیتی لغو شده است؛ لطفاً دوباره وارد شوید");
        }
        Ok(claims)
    }

    pub fn extract_from_headers(
        &self,
        headers: &HeaderMap,
    ) -> Result<SessionTokenClaims, (StatusCode, &'static str)> {
        let auth_raw = headers
            .get(axum::http::header::AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .ok_or((
                StatusCode::UNAUTHORIZED,
                "توکن احراز هویت (Authorization Bearer) ارسال نشده است",
            ))?;
        let token = auth_raw
            .strip_prefix("Bearer ")
            .or_else(|| auth_raw.strip_prefix("bearer "))
            .ok_or((StatusCode::UNAUTHORIZED, "قالب هدر Authorization معتبر نیست"))?;
        self.verify_token(token)
            .map_err(|msg| (StatusCode::UNAUTHORIZED, msg))
    }
}

/// Validates the ±30s anti-replay timestamp header (`X-PBank-Timestamp` in Unix seconds).
pub fn verify_anti_replay_timestamp(headers: &HeaderMap) -> Result<i64, (StatusCode, &'static str)> {
    let raw = headers
        .get("X-PBank-Timestamp")
        .and_then(|v| v.to_str().ok())
        .ok_or((StatusCode::UNAUTHORIZED, "زمان امضای درخواست ارسال نشده است"))?;

    let client_ts: i64 = raw
        .parse()
        .map_err(|_| (StatusCode::BAD_REQUEST, "قالب زمان درخواست معتبر نیست"))?;

    let server_ts = Utc::now().timestamp();
    if (server_ts - client_ts).abs() > MAX_REPLAY_WINDOW_SECS {
        return Err((
            StatusCode::UNAUTHORIZED,
            "ساعت دستگاه با سرور هم‌زمان نیست یا درخواست منقضی شده است",
        ));
    }
    Ok(client_ts)
}

/// Verifies constant-time HMAC-SHA256 device request signature (`X-PBank-Device-Sig`).
pub fn verify_device_request_hmac(
    session_secret: &[u8],
    timestamp_secs: i64,
    idempotency_key: &str,
    body_bytes: &[u8],
    provided_hex_sig: &str,
) -> bool {
    let Ok(provided_bytes) = hex::decode(provided_hex_sig) else {
        return false;
    };
    let Ok(mut mac) = HmacSha256::new_from_slice(session_secret) else {
        return false;
    };
    mac.update(timestamp_secs.to_string().as_bytes());
    mac.update(b":");
    mac.update(idempotency_key.as_bytes());
    mac.update(b":");
    mac.update(body_bytes);
    mac.verify_slice(&provided_bytes).is_ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn attestation_nonce_is_single_use() {
        let reg = AttestationNonceRegistry::new();
        let rec = reg.issue_nonce().await;
        assert!(reg.consume_nonce(&rec.nonce).await.is_ok());
        assert!(reg.consume_nonce(&rec.nonce).await.is_err());
    }

    #[test]
    fn signs_and_verifies_bearer_session_tokens() {
        let signer = SessionTokenSigner::new(b"test-session-secret-32b-kabul-af".to_vec());
        let claims = SessionTokenClaims {
            session_id: Uuid::now_v7(),
            user_id: Uuid::now_v7(),
            tb_account_id: 10_001,
            exp_unix: Utc::now().timestamp() + 3600,
        };
        let token = signer.sign_token(&claims);
        assert_eq!(signer.verify_token(&token).unwrap(), claims);

        let tampered = format!("{token}00");
        assert!(signer.verify_token(&tampered).is_err());
    }

    #[test]
    fn device_hmac_rejects_tampered_payload() {
        let secret = b"pbank-device-session-secret-key-256b";
        let ts = 1_795_850_000_i64;
        let idem = "0195f1b2-7b4c-7000-8000-000000000001";
        let body = br#"{"amount_afn":2500}"#;

        let mut mac = HmacSha256::new_from_slice(secret).unwrap();
        mac.update(ts.to_string().as_bytes());
        mac.update(b":");
        mac.update(idem.as_bytes());
        mac.update(b":");
        mac.update(body);
        let sig_hex = hex::encode(mac.finalize().into_bytes());

        assert!(verify_device_request_hmac(secret, ts, idem, body, &sig_hex));
        assert!(!verify_device_request_hmac(
            secret,
            ts,
            idem,
            br#"{"amount_afn":9999}"#,
            &sig_hex
        ));
    }
}
