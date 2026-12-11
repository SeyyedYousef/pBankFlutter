//! Pure Hexagonal Domain: Afghan Telecoms (5 Operators + ATRA 10% Tax) & DABS Breshna Electricity.
//!
//! ZERO infrastructure imports.

use serde::{Deserialize, Serialize};
use thiserror::Error;

/// All 5 Afghanistan Mobile Network Operators (MNOs), including ATOMA (rebranded from MTN).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum AfghanCarrier {
    Roshan,  // 079, 072
    Etisalat, // 078, 073
    Atoma,   // 077, 076 (formerly MTN Afghanistan)
    Awcc,    // 070, 071
    Salaam,  // 074
}

impl AfghanCarrier {
    pub const fn dari_name(self) -> &'static str {
        match self {
            Self::Roshan => "روشن",
            Self::Etisalat => "اتصالات",
            Self::Atoma => "اتوما",
            Self::Awcc => "افغان بیسیم",
            Self::Salaam => "سلام",
        }
    }
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum UtilitiesDomainError {
    #[error("شماره موبایل افغانی معتبر نیست")]
    InvalidAfghanPhone,
    #[error("مبلغ کریدت باید بین ۵۰ تا ۱۰٬۰۰۰ افغانی باشد")]
    InvalidTopUpAmount,
    #[error("شماره میتر برشنا باید بین ۶ تا ۱۴ رقم باشد")]
    InvalidBreshnaMeter,
    #[error("مبلغ بل برق باید بین ۱ تا ۱٬۰۰۰٬۰۰۰ افغانی باشد")]
    InvalidBreshnaAmount,
}

/// Auto-detects the Afghan Telecom operator from any local (`07X...`) or E.164 (`+937X...`) number.
pub fn detect_afghan_carrier(phone_raw: &str) -> Result<(String, AfghanCarrier), UtilitiesDomainError> {
    let digits: String = phone_raw.chars().filter(|c| c.is_ascii_digit()).collect();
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
        return Err(UtilitiesDomainError::InvalidAfghanPhone);
    }

    let carrier = match &local[0..2] {
        "79" | "72" => AfghanCarrier::Roshan,
        "78" | "73" => AfghanCarrier::Etisalat,
        "77" | "76" => AfghanCarrier::Atoma,
        "70" | "71" => AfghanCarrier::Awcc,
        "74" => AfghanCarrier::Salaam,
        _ => return Err(UtilitiesDomainError::InvalidAfghanPhone),
    };

    Ok((format!("+93{local}"), carrier))
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct TopUpQuote {
    pub carrier: AfghanCarrier,
    pub face_value_afn: u64,
    /// Mandatory 10% Afghanistan Telecom Regulatory Authority (ATRA) credit tax
    pub atra_tax_afn: u64,
    /// Net airtime credit delivered to subscriber after 10% ATRA tax
    pub net_airtime_afn: u64,
    pub cashback_afn: u64,
}

/// Computes exact AFN top-up quote with 10% ATRA tax breakdown and Platinum `3.14%` cashback.
pub fn quote_mobile_topup(
    phone_raw: &str,
    face_value_afn: u64,
    is_platinum: bool,
) -> Result<(String, TopUpQuote), UtilitiesDomainError> {
    if !(50..=10_000).contains(&face_value_afn) {
        return Err(UtilitiesDomainError::InvalidTopUpAmount);
    }
    let (normalized_phone, carrier) = detect_afghan_carrier(phone_raw)?;
    let atra_tax_afn = face_value_afn / 10;
    let net_airtime_afn = face_value_afn - atra_tax_afn;
    // Standard 1% vs Platinum 3.14% (314 bps)
    let cashback_bps: u64 = if is_platinum { 314 } else { 100 };
    let cashback_afn = (face_value_afn * cashback_bps) / 10_000;

    Ok((
        normalized_phone,
        TopUpQuote {
            carrier,
            face_value_afn,
            atra_tax_afn,
            net_airtime_afn,
            cashback_afn,
        },
    ))
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BreshnaBillQuote {
    pub meter_number: String,
    pub bill_amount_afn: u64,
    /// Standard utility fee is 15 AFN; PBank Premium/Platinum members pay 0 AFN.
    pub service_fee_afn: u64,
    pub total_payable_afn: u64,
}

/// Validates a DABS Breshna electricity meter ID and computes Platinum zero-fee settlement.
pub fn quote_breshna_payment(
    meter_raw: &str,
    bill_amount_afn: u64,
    is_premium_or_platinum: bool,
) -> Result<BreshnaBillQuote, UtilitiesDomainError> {
    let meter: String = meter_raw.chars().filter(|c| c.is_ascii_digit()).collect();
    if !(6..=14).contains(&meter.len()) {
        return Err(UtilitiesDomainError::InvalidBreshnaMeter);
    }
    if bill_amount_afn == 0 || bill_amount_afn > 1_000_000 {
        return Err(UtilitiesDomainError::InvalidBreshnaAmount);
    }
    let service_fee_afn = if is_premium_or_platinum { 0 } else { 15 };
    Ok(BreshnaBillQuote {
        meter_number: meter,
        bill_amount_afn,
        service_fee_afn,
        total_payable_afn: bill_amount_afn.saturating_add(service_fee_afn),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn detects_atoma_and_computes_atra_tax() {
        let (phone, quote) = quote_mobile_topup("0774567890", 500, true).unwrap();
        assert_eq!(phone, "+93774567890");
        assert_eq!(quote.carrier, AfghanCarrier::Atoma);
        assert_eq!(quote.atra_tax_afn, 50);
        assert_eq!(quote.net_airtime_afn, 450);
        assert_eq!(quote.cashback_afn, 15); // floor(500 * 3.14%) = 15 AFN
    }

    #[test]
    fn waives_breshna_fee_for_platinum_members() {
        let std_q = quote_breshna_payment("44890211", 2450, false).unwrap();
        let plat_q = quote_breshna_payment("44890211", 2450, true).unwrap();
        assert_eq!(std_q.service_fee_afn, 15);
        assert_eq!(plat_q.service_fee_afn, 0);
    }
}
