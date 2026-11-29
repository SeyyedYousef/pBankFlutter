//! Hardware-Bound Request Authentication, Anti-Replay Window & Device Attestation Middleware.
//!
//! Enforces on every sensitive banking endpoint:
//! 1. `X-PBank-Timestamp` within ±30 seconds of server UTC (prevents replay attacks)
//! 2. `X-PBank-Device-Sig` HMAC-SHA256 / hardware signature verification
//! 3. Server-issued single-use attestation nonces for Google Play Integrity & Apple App Attest

use std::collections::HashMap;
use std::sync::Arc;

use axum::http::{HeaderMap, StatusCode};
use chrono::{DateTime, Duration, Utc};
use hmac::{Hmac, Mac};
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
        self.nonces.write().await.insert(nonce, record.clone());
        record
    }

    /// Atomically consumes a challenge nonce (rejects expired or replayed attestations).
    pub async fn consume_nonce(&self, nonce: &str) -> Result<(), &'static str> {
        let mut map = self.nonces.write().await;
        let Some(rec) = map.get_mut(nonce) else {
            return Err("چالش امنیتی دستگاه نامعتبر است");
        };
        if rec.consumed {
            return Err("این توکن اعتبارسنجی قبلاً استفاده شده است");
        }
        if Utc::now() > rec.expires_at {
            return Err("مهلت اعتبارسنجی دستگاه به پایان رسیده است");
        }
        rec.consumed = true;
        Ok(())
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
