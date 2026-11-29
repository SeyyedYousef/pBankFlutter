//! Pure Hexagonal Domain: PBank Premium (9 Native Capabilities + 2026 Behavioral Decoy Pricing).
//!
//! ZERO infrastructure imports.

use serde::{Deserialize, Serialize};

/// 2026 Behavioral Decoy Pricing — 6-Month `590 AFN` is the Hero Recommended Anchor.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum PremiumPlan {
    Monthly,     // 149 AFN / month
    SixMonth,    // 590 AFN / 6 months (98 AFN/mo — Hero Recommended Anchor)
    Annual,      // 990 AFN / 12 months (82.5 AFN/mo)
}

impl PremiumPlan {
    pub const fn price_afn(self) -> u64 {
        match self {
            Self::Monthly => 149,
            Self::SixMonth => 590,
            Self::Annual => 990,
        }
    }

    pub const fn duration_days(self) -> u32 {
        match self {
            Self::Monthly => 30,
            Self::SixMonth => 180,
            Self::Annual => 365,
        }
    }

    pub const fn is_recommended_anchor(self) -> bool {
        matches!(self, Self::SixMonth)
    }
}

/// All 9 real PBank Premium entitlements unlocked simultaneously in PostgreSQL & Flutter.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PremiumEntitlements {
    pub verified_pioneer_badge: bool,          // 1. تیک تأیید پیشگام
    pub custom_card_skin: String,              // 2. اسکین اختصاصی کارت پلاتینیوم
    pub p2p_seen_receipts: bool,               // 3. وضعیت دیده شدن تراکنش
    pub custom_pbank_alias: Option<String>,    // 4. شناسه کوتاه اختصاصی (@name)
    pub zero_fee_breshna_bills: bool,          // 5. کارمزد صفر بل برق برشنا
    pub platinum_cashback_314_bps: bool,       // 6. بازگشت نقدی ۳.۱۴٪ پلاتینیوم
    pub monthly_streak_shields: u8,            // 7. ۲ سپر محافظت زنجیره در ماه
    pub priority_kabul_support: bool,          // 8. پشتیبانی اولویت‌دار کابل
    pub pdf_tax_statement_export: bool,        // 9. خروجی PDF صورت‌حساب رسمی
}

impl PremiumEntitlements {
    pub fn full_platinum(alias: Option<String>) -> Self {
        Self {
            verified_pioneer_badge: true,
            custom_card_skin: "platinum_brushed_obsidian".to_string(),
            p2p_seen_receipts: true,
            custom_pbank_alias: alias,
            zero_fee_breshna_bills: true,
            platinum_cashback_314_bps: true,
            monthly_streak_shields: 2,
            priority_kabul_support: true,
            pdf_tax_statement_export: true,
        }
    }
}
