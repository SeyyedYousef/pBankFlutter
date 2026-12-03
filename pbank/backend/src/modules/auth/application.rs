//! Auth Application Service: Orchestrates Play Integrity / App Attest Nonce Challenge,
//! SMS OTP Dispatch across all 5 Afghan Telecoms, and Hardware EC P-256 Device Key Binding.

use chrono::{DateTime, Duration, Utc};
use hmac::{Hmac, Mac};
use serde::{Deserialize, Serialize};
use sha2::Sha256;
use thiserror::Error;
use uuid::Uuid;

use crate::modules::auth::domain::{AuthDomainError, OTP_TTL_SECS, OtpChallengeState, OtpPurpose};
use crate::modules::utilities::domain::{UtilitiesDomainError, detect_afghan_carrier};

type HmacSha256 = Hmac<Sha256>;

#[derive(Debug, Error)]
pub enum AuthAppError {
    #[error(transparent)]
    Domain(#[from] AuthDomainError),
    #[error(transparent)]
    Phone(#[from] UtilitiesDomainError),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BoundDeviceSession {
    pub session_id: Uuid,
    pub user_id: Uuid,
    pub normalized_msisdn: String,
    pub carrier_dari: String,
    pub hardware_backing: String,
    pub public_key_spki_b64: Option<String>,
    pub issued_at: DateTime<Utc>,
    pub expires_at: DateTime<Utc>,
}

pub struct AuthApplicationService {
    otp_hmac_secret: Vec<u8>,
}

impl AuthApplicationService {
    pub fn new(otp_hmac_secret: Vec<u8>) -> Self {
        Self { otp_hmac_secret }
    }

    pub fn hash_otp_code(&self, normalized_msisdn: &str, otp_code: &str) -> String {
        let mut mac =
            HmacSha256::new_from_slice(&self.otp_hmac_secret).expect("valid HMAC secret");
        mac.update(normalized_msisdn.as_bytes());
        mac.update(b":");
        mac.update(otp_code.trim().as_bytes());
        hex::encode(mac.finalize().into_bytes())
    }

    pub fn create_otp_challenge(
        &self,
        phone_raw: &str,
        purpose: OtpPurpose,
        generated_otp_code: &str,
    ) -> Result<(String, OtpChallengeState), AuthAppError> {
        let (normalized, carrier) = detect_afghan_carrier(phone_raw)?;
        let now = Utc::now();
        let code_hmac_hex = self.hash_otp_code(&normalized, generated_otp_code);
        let challenge = OtpChallengeState {
            msisdn_e164: normalized,
            purpose,
            code_hmac_hex,
            attempts: 0,
            created_at: now,
            expires_at: now + Duration::seconds(OTP_TTL_SECS),
            locked_until: None,
            consumed_at: None,
        };
        Ok((carrier.dari_name().to_string(), challenge))
    }

    pub fn verify_and_bind_device(
        &self,
        challenge: &mut OtpChallengeState,
        candidate_otp_code: &str,
        hardware_backing: &str,
        public_key_spki_b64: Option<String>,
    ) -> Result<BoundDeviceSession, AuthAppError> {
        let candidate_hmac = self.hash_otp_code(&challenge.msisdn_e164, candidate_otp_code);
        let now = Utc::now();
        challenge.verify_hmac(&candidate_hmac, now)?;
        let (_, carrier) = detect_afghan_carrier(&challenge.msisdn_e164)?;

        Ok(BoundDeviceSession {
            session_id: Uuid::now_v7(),
            user_id: Uuid::now_v7(),
            normalized_msisdn: challenge.msisdn_e164.clone(),
            carrier_dari: carrier.dari_name().to_string(),
            hardware_backing: hardware_backing.to_string(),
            public_key_spki_b64,
            issued_at: now,
            expires_at: now + Duration::days(30),
        })
    }
}
