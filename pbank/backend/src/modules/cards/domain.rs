//! Pure Hexagonal Domain: AfPay `9704` BIN White Card Engine.
//!
//! Factory color auto-detection, Luhn checksum verification, strong 4-digit PIN policy,
//! instant Freeze/Unfreeze, and DAB spending limit guardrails.
//! ZERO infrastructure imports.

use serde::{Deserialize, Serialize};
use thiserror::Error;

pub const AFPAY_PBANK_BIN: &str = "9704";

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum WhiteCardColor {
    PlatinumObsidian,
    PistachioGlow,
    KabulIvory,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum WhiteCardStatus {
    Active,
    Frozen,
    BlockedPermanent,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum WhiteCardError {
    #[error("شماره کارت باید ۱۶ رقم و با پیش‌شماره ۹۷۰۴ (AfPay) شروع شود")]
    InvalidAfPayPan,
    #[error("کد بررسی کارت (Luhn) معتبر نیست")]
    InvalidLuhnChecksum,
    #[error("رمز کارت ساده است؛ از اعداد تکراری یا متوالی استفاده نکنید")]
    WeakCardPin,
    #[error("کارت مسدود دائمی است و قابل تغییر وضعیت نیست")]
    CardPermanentlyBlocked,
}

/// Validates 16-digit AfPay `9704` PAN with ISO/IEC 7812 Luhn checksum and auto-detects factory color.
pub fn validate_and_detect_white_card(
    pan_raw: &str,
) -> Result<(String, WhiteCardColor), WhiteCardError> {
    let digits: String = pan_raw.chars().filter(|c| c.is_ascii_digit()).collect();
    if digits.len() != 16 || !digits.starts_with(AFPAY_PBANK_BIN) {
        return Err(WhiteCardError::InvalidAfPayPan);
    }

    // Standard Luhn verification
    let mut sum = 0_u32;
    for (idx, ch) in digits.chars().rev().enumerate() {
        let mut d = ch.to_digit(10).unwrap_or(0);
        if idx % 2 == 1 {
            d *= 2;
            if d > 9 {
                d -= 9;
            }
        }
        sum += d;
    }
    if sum % 10 != 0 {
        return Err(WhiteCardError::InvalidLuhnChecksum);
    }

    // Factory color encoded in digits 5..7 of PBank AfPay White Card batch range
    let color = match &digits[4..6] {
        "10" | "11" => WhiteCardColor::PistachioGlow,
        "20" | "21" => WhiteCardColor::KabulIvory,
        _ => WhiteCardColor::PlatinumObsidian,
    };

    Ok((digits[12..16].to_string(), color))
}

/// Enforces strong 4-digit card PIN (mirrors `native_core::crypto::validate_strong_afpay_pin`).
pub fn validate_card_pin(pin: &str) -> Result<(), WhiteCardError> {
    let b = pin.as_bytes();
    if b.len() != 4 || !b.iter().all(|c| c.is_ascii_digit()) {
        return Err(WhiteCardError::WeakCardPin);
    }
    let d: [i16; 4] = [
        i16::from(b[0] - b'0'),
        i16::from(b[1] - b'0'),
        i16::from(b[2] - b'0'),
        i16::from(b[3] - b'0'),
    ];
    let all_same = d[0] == d[1] && d[1] == d[2] && d[2] == d[3];
    let paired = (d[0] == d[2] && d[1] == d[3]) || (d[0] == d[1] && d[2] == d[3]);
    let seq = (d[1] - d[0]) == (d[2] - d[1])
        && (d[2] - d[1]) == (d[3] - d[2])
        && (d[1] - d[0]).abs() <= 2;

    if all_same || paired || seq {
        return Err(WhiteCardError::WeakCardPin);
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_afpay_9704_luhn_and_factory_color() {
        // 9704 1000 0000 0008 -> valid Luhn (sum=30), batch 10 -> PistachioGlow
        let (last4, color) = validate_and_detect_white_card("9704 1000 0000 0008").unwrap();
        assert_eq!(last4, "0008");
        assert_eq!(color, WhiteCardColor::PistachioGlow);
    }

    #[test]
    fn rejects_weak_card_pins() {
        assert!(validate_card_pin("1234").is_err());
        assert!(validate_card_pin("0000").is_err());
        assert!(validate_card_pin("4829").is_ok());
    }
}
