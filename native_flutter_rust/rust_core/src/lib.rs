//! PBank Native Rust Core (`pbank_rust_core`)
//! Compiled to ARM64 (`aarch64-linux-android` & `aarch64-apple-ios`) and WebAssembly (`wasm32-unknown-unknown`)
//! Exposed to Flutter via `flutter_rust_bridge` v2 with zero-copy FFI.

#![forbid(unsafe_code)]

use serde::{Deserialize, Serialize};

/// TigerBeetle-compatible 128-bit Double-Entry Transfer Struct
/// Uses integer-only arithmetic (puls/afghanis) to eliminate IEEE-754 floating-point errors.
#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct TbTransfer128 {
    pub id_high: u64,
    pub id_low: u64,
    pub debit_account_id: u128,
    pub credit_account_id: u128,
    pub amount_afn: u64,
    pub fee_afn: u64,
    pub ledger_id: u32,
    pub code: u16,
    pub flags: u16,
    pub timestamp_ns: u64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum KycTier {
    Level1Light = 1,
    Level2Standard = 2,
    Level3Enhanced = 3,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct TransferValidation {
    pub is_valid: bool,
    pub error_code: Option<String>,
    pub fee_afn: u64,
    pub total_debit_afn: u64,
}

/// Validates P2P & service transfers deterministically inside Rust FFI before network dispatch
pub fn validate_transfer_rust(
    amount_afn: u64,
    balance_afn: u64,
    monthly_spent_afn: u64,
    kyc_tier: KycTier,
    service_code: u16,
) -> TransferValidation {
    let fee_afn = match service_code {
        100 => 0,  // P2P Hawala Transfer (0 AFN)
        200 => 5,  // DABS Utility Bill (5 AFN)
        300 => 50, // Domestic Flight Ticket (50 AFN)
        _ => 0,
    };
    let total_debit_afn = amount_afn.saturating_add(fee_afn);

    if amount_afn < 10 {
        return TransferValidation {
            is_valid: false,
            error_code: Some("MIN_AMOUNT_10_AFN".into()),
            fee_afn,
            total_debit_afn,
        };
    }

    if total_debit_afn > balance_afn {
        return TransferValidation {
            is_valid: false,
            error_code: Some("INSUFFICIENT_FUNDS".into()),
            fee_afn,
            total_debit_afn,
        };
    }

    let (max_per_tx, max_monthly) = match kyc_tier {
        KycTier::Level1Light => (500_u64, 10_000_u64),
        KycTier::Level2Standard => (100_000_u64, 1_000_000_u64),
        KycTier::Level3Enhanced => (u64::MAX, u64::MAX),
    };

    if amount_afn > max_per_tx {
        return TransferValidation {
            is_valid: false,
            error_code: Some("KYC_PER_TX_LIMIT_EXCEEDED".into()),
            fee_afn,
            total_debit_afn,
        };
    }

    if monthly_spent_afn.saturating_add(amount_afn) > max_monthly {
        return TransferValidation {
            is_valid: false,
            error_code: Some("KYC_MONTHLY_LIMIT_EXCEEDED".into()),
            fee_afn,
            total_debit_afn,
        };
    }

    TransferValidation {
        is_valid: true,
        error_code: None,
        fee_afn,
        total_debit_afn,
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AmlVerdict {
    pub score: u8,
    pub decision: String,
    pub triggered_rules: Vec<String>,
}

/// Real-time on-device AML pre-screening (<50 microseconds execution time)
pub fn evaluate_aml_risk_rust(
    amount_afn: u64,
    is_new_recipient: bool,
    recent_tx_5m: u8,
    avg_tx_afn: u64,
) -> AmlVerdict {
    let mut score: u8 = 8;
    let mut rules = Vec::new();

    if recent_tx_5m > 10 {
        score = score.saturating_add(25);
        rules.push("V1_HIGH_VELOCITY_5M".to_string());
    }
    if is_new_recipient && amount_afn > 5_000 {
        score = score.saturating_add(20);
        rules.push("B2_NEW_RECIPIENT_HIGH_VALUE".to_string());
    }
    if avg_tx_afn > 0 && amount_afn > avg_tx_afn.saturating_mul(10) {
        score = score.saturating_add(30);
        rules.push("B1_10X_HISTORICAL_AVERAGE".to_string());
    }
    if (9_000..=10_000).contains(&amount_afn) {
        score = score.saturating_add(15);
        rules.push("V4_STRUCTURING_THRESHOLD".to_string());
    }

    let score = score.min(100);
    let decision = match score {
        0..=30 => "AUTO_APPROVE",
        31..=50 => "ENHANCED_MONITORING",
        51..=70 => "STEP_UP_BIOMETRIC",
        _ => "AUTO_BLOCK",
    }
    .to_string();

    AmlVerdict {
        score,
        decision,
        triggered_rules: rules,
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ZakatOutput {
    pub total_wealth_afn: u64,
    pub nisab_threshold_afn: u64,
    pub is_eligible: bool,
    pub zakat_due_afn: u64,
}

/// Sharia-compliant fixed-point Zakat calculation (85g Gold Nisab, 2.5% = 1/40th)
pub fn calculate_sharia_zakat_rust(
    cash_afn: u64,
    gold_grams: u64,
    silver_grams: u64,
    gold_price_per_gram_afn: u64,
    silver_price_per_gram_afn: u64,
) -> ZakatOutput {
    let total_wealth_afn = cash_afn
        .saturating_add(gold_grams.saturating_mul(gold_price_per_gram_afn))
        .saturating_add(silver_grams.saturating_mul(silver_price_per_gram_afn));

    let nisab_threshold_afn = 85_u64.saturating_mul(gold_price_per_gram_afn);
    let is_eligible = total_wealth_afn >= nisab_threshold_afn;
    // Exact 2.5% is division by 40 in integer arithmetic
    let zakat_due_afn = if is_eligible { total_wealth_afn / 40 } else { 0 };

    ZakatOutput {
        total_wealth_afn,
        nisab_threshold_afn,
        is_eligible,
        zakat_due_afn,
    }
}
