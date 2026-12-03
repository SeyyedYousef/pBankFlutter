//! Pure Hexagonal Domain: Ledger, DAB Tier Limits, Sharia Contract Classification & AML Scoring.
//!
//! ZERO infrastructure imports (no Axum, no SQLx, no Redis, no NATS).

use serde::{Deserialize, Serialize};
use thiserror::Error;

/// 1 AFN = 100 Puls (strict integer minor units, zero floating point).
pub const PULS_PER_AFN: u128 = 100;

/// Universal 10-Second Undo Window enforced across all P2P transfers.
pub const UNIVERSAL_UNDO_WINDOW_SECS: u32 = 10;

/// Da Afghanistan Bank (DAB) 3-tier e-Money & Banking daily/monthly limits (in AFN).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum DabKycTier {
    Tier1Basic,
    Tier2Verified,
    Tier3Platinum,
}

impl DabKycTier {
    pub const fn daily_limit_afn(self) -> u64 {
        match self {
            Self::Tier1Basic => 50_000,
            Self::Tier2Verified => 250_000,
            Self::Tier3Platinum => 1_000_000,
        }
    }

    pub const fn monthly_limit_afn(self) -> u64 {
        match self {
            Self::Tier1Basic => 250_000,
            Self::Tier2Verified => 2_500_000,
            Self::Tier3Platinum => 10_000_000,
        }
    }

    pub const fn single_tx_cap_afn(self) -> u64 {
        match self {
            Self::Tier1Basic => 25_000,
            Self::Tier2Verified => 150_000,
            Self::Tier3Platinum => 500_000,
        }
    }
}

/// Islamic Finance (Sharia) contract tagging per DAB Islamic Banking Regulations.
/// Strictly 0% Riba (interest).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum ShariaContractType {
    /// Current deposit custody (Qard Hasan — 0% interest)
    Qard,
    /// Agency fee-based payment settlement (Wakalah bil-Ujrah)
    Wakalah,
    /// Islamic profit-sharing term box under Partner Islamic Bank pool (Mudarabah)
    Mudarabah,
    /// Voluntary promotional cashback gift from PBank Rewards Pool (Hibah)
    Hibah,
    /// Hand-to-hand spot currency conversion with transparent spread (Sarf)
    SarfSpot,
}

/// Strictly positive AFN money value object stored in minor units (Puls).
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
pub struct AfnMoney {
    puls: u128,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum DomainLedgerError {
    #[error("مبلغ انتقال باید بزرگ‌تر از صفر باشد")]
    NonPositiveAmount,
    #[error("مبلغ از سقف هر تراکنش سطح فعلی ({limit_afn} افغانی) بیشتر است")]
    ExceedsSingleTxCap { limit_afn: u64 },
    #[error("مجموع تراکنش‌های امروز از سقف روزانه ({limit_afn} افغانی) بیشتر می‌شود")]
    ExceedsDailyDabLimit { limit_afn: u64 },
    #[error("مجموع تراکنش‌های این ماه از سقف ماهانه ({limit_afn} افغانی) بیشتر می‌شود")]
    ExceedsMonthlyDabLimit { limit_afn: u64 },
    #[error("این تراکنش به‌دلیل امتیاز ریسک بالا ({score}) نیازمند بررسی امنیتی است")]
    AmlReviewRequired { score: u8 },
}

impl AfnMoney {
    pub fn from_afn(afn: u64) -> Result<Self, DomainLedgerError> {
        if afn == 0 {
            return Err(DomainLedgerError::NonPositiveAmount);
        }
        Ok(Self {
            puls: u128::from(afn) * PULS_PER_AFN,
        })
    }

    pub const fn from_puls_unchecked(puls: u128) -> Self {
        Self { puls }
    }

    pub const fn puls(self) -> u128 {
        self.puls
    }

    pub const fn whole_afn(self) -> u64 {
        (self.puls / PULS_PER_AFN) as u64
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ComplianceContext {
    pub tier: DabKycTier,
    pub spent_today_afn: u64,
    pub spent_month_afn: u64,
    pub recipient_is_new: bool,
    pub device_attested: bool,
    pub velocity_last_hour: u16,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct AmlAssessment {
    pub risk_score: u8,
    pub requires_step_up_biometric: bool,
    pub blocked_for_str_review: bool,
}

/// Validates DAB Tier 1/2/3 limits and computes real-time AML/FinTRACA risk score (0–100).
pub fn evaluate_transfer_compliance(
    amount: AfnMoney,
    ctx: ComplianceContext,
) -> Result<AmlAssessment, DomainLedgerError> {
    let afn = amount.whole_afn();

    if afn > ctx.tier.single_tx_cap_afn() {
        return Err(DomainLedgerError::ExceedsSingleTxCap {
            limit_afn: ctx.tier.single_tx_cap_afn(),
        });
    }
    if ctx.spent_today_afn.saturating_add(afn) > ctx.tier.daily_limit_afn() {
        return Err(DomainLedgerError::ExceedsDailyDabLimit {
            limit_afn: ctx.tier.daily_limit_afn(),
        });
    }
    if ctx.spent_month_afn.saturating_add(afn) > ctx.tier.monthly_limit_afn() {
        return Err(DomainLedgerError::ExceedsMonthlyDabLimit {
            limit_afn: ctx.tier.monthly_limit_afn(),
        });
    }

    let mut score: u8 = 5;
    if afn >= 100_000 {
        score = score.saturating_add(25);
    } else if afn >= 25_000 {
        score = score.saturating_add(12);
    }
    if ctx.recipient_is_new {
        score = score.saturating_add(15);
    }
    if !ctx.device_attested {
        score = score.saturating_add(45);
    }
    if ctx.velocity_last_hour >= 8 {
        score = score.saturating_add(25);
    }

    if score >= 85 {
        return Err(DomainLedgerError::AmlReviewRequired { score });
    }

    Ok(AmlAssessment {
        risk_score: score,
        requires_step_up_biometric: afn >= 10_000 || score >= 40,
        blocked_for_str_review: false,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn enforces_dab_tier_daily_limits() {
        let ctx = ComplianceContext {
            tier: DabKycTier::Tier1Basic,
            spent_today_afn: 40_000,
            spent_month_afn: 40_000,
            recipient_is_new: false,
            device_attested: true,
            velocity_last_hour: 1,
        };
        let amount = AfnMoney::from_afn(15_000).unwrap();
        assert!(matches!(
            evaluate_transfer_compliance(amount, ctx),
            Err(DomainLedgerError::ExceedsDailyDabLimit { limit_afn: 50_000 })
        ));
    }

    #[test]
    fn blocks_unattested_high_velocity_device() {
        let ctx = ComplianceContext {
            tier: DabKycTier::Tier3Platinum,
            spent_today_afn: 0,
            spent_month_afn: 0,
            recipient_is_new: true,
            device_attested: false,
            velocity_last_hour: 10,
        };
        let amount = AfnMoney::from_afn(120_000).unwrap();
        assert!(matches!(
            evaluate_transfer_compliance(amount, ctx),
            Err(DomainLedgerError::AmlReviewRequired { .. })
        ));
    }
}
