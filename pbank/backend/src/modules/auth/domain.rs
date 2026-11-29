//! Pure Hexagonal Domain: Afghan MSISDN SMS OTP Authentication, Brute-Force Lockout & Step-Up Auth.
//!
//! ZERO infrastructure imports.

use chrono::{DateTime, Duration, Utc};
use serde::{Deserialize, Serialize};
use thiserror::Error;

pub const OTP_TTL_SECS: i64 = 120;
pub const OTP_RESEND_COOLDOWN_SECS: i64 = 60;
pub const MAX_OTP_ATTEMPTS: u8 = 5;
pub const LOCKOUT_DURATION_MINS: i64 = 15;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum OtpPurpose {
    Login,
    DeviceBind,
    HighValueTransfer,
    CardPinReset,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OtpChallengeState {
    pub msisdn_e164: String,
    pub purpose: OtpPurpose,
    pub code_hmac_hex: String,
    pub attempts: u8,
    pub created_at: DateTime<Utc>,
    pub expires_at: DateTime<Utc>,
    pub locked_until: Option<DateTime<Utc>>,
    pub consumed_at: Option<DateTime<Utc>>,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum AuthDomainError {
    #[error("کد تأیید منقضی شده است؛ لطفاً کد جدید درخواست کنید")]
    OtpExpired,
    #[error("کد تأیید قبلاً استفاده شده است")]
    OtpAlreadyConsumed,
    #[error("تعداد تلاش‌های اشتباه زیاد است؛ لطفاً ۱۵ دقیقه صبر کنید")]
    LockedOut,
    #[error("کد تأیید نادرست است")]
    InvalidOtpCode,
    #[error("لطفاً پیش از درخواست پیام (اس‌ام‌اس) جدید ۶۰ ثانیه صبر کنید")]
    ResendCooldownActive,
}

impl OtpChallengeState {
    pub fn can_resend(&self, now: DateTime<Utc>) -> Result<(), AuthDomainError> {
        if let Some(until) = self.locked_until {
            if now < until {
                return Err(AuthDomainError::LockedOut);
            }
        }
        if now < self.created_at + Duration::seconds(OTP_RESEND_COOLDOWN_SECS) {
            return Err(AuthDomainError::ResendCooldownActive);
        }
        Ok(())
    }

    pub fn verify_hmac(
        &mut self,
        candidate_hmac_hex: &str,
        now: DateTime<Utc>,
    ) -> Result<(), AuthDomainError> {
        if self.consumed_at.is_some() {
            return Err(AuthDomainError::OtpAlreadyConsumed);
        }
        if let Some(until) = self.locked_until {
            if now < until {
                return Err(AuthDomainError::LockedOut);
            }
        }
        if now > self.expires_at {
            return Err(AuthDomainError::OtpExpired);
        }

        // Constant-length byte-by-byte XOR comparison
        let a = self.code_hmac_hex.as_bytes();
        let b = candidate_hmac_hex.as_bytes();
        let matches = a.len() == b.len()
            && a.iter()
                .zip(b.iter())
                .fold(0u8, |acc, (&x, &y)| acc | (x ^ y))
                == 0;

        if matches {
            self.consumed_at = Some(now);
            Ok(())
        } else {
            self.attempts = self.attempts.saturating_add(1);
            if self.attempts >= MAX_OTP_ATTEMPTS {
                self.locked_until = Some(now + Duration::minutes(LOCKOUT_DURATION_MINS));
                return Err(AuthDomainError::LockedOut);
            }
            Err(AuthDomainError::InvalidOtpCode)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn locks_out_after_five_wrong_otp_attempts() {
        let now = Utc::now();
        let mut ch = OtpChallengeState {
            msisdn_e164: "+93774567890".into(),
            purpose: OtpPurpose::Login,
            code_hmac_hex: "deadbeef".into(),
            attempts: 0,
            created_at: now,
            expires_at: now + Duration::seconds(OTP_TTL_SECS),
            locked_until: None,
            consumed_at: None,
        };
        for _ in 0..4 {
            assert_eq!(ch.verify_hmac("00000000", now), Err(AuthDomainError::InvalidOtpCode));
        }
        assert_eq!(ch.verify_hmac("00000000", now), Err(AuthDomainError::LockedOut));
        assert!(ch.locked_until.is_some());
    }
}
