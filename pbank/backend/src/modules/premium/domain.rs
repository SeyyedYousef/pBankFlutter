//! Pure Hexagonal Domain: PBank Premium (9 Native Capabilities + 2026 Behavioral Decoy Pricing).
//!
//! ZERO infrastructure imports.

use serde::{Deserialize, Serialize};

/// 2026 Behavioral Decoy Pricing — 6-Month `590 AFN` (`98 AFN/mo`, 55% off) is the Hero Recommended Anchor.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum PremiumPlan {
    Monthly,        // 220 AFN / 30 days
    QuarterlyDecoy, // 490 AFN / 90 days (Decoy anchor)
    SixMonth,       // 590 AFN / 180 days (Hero Recommended Anchor)
    Annual,         // 990 AFN / 365 days
}

impl PremiumPlan {
    pub const fn price_afn(self) -> u64 {
        match self {
            Self::Monthly => 220,
            Self::QuarterlyDecoy => 490,
            Self::SixMonth => 590,
            Self::Annual => 990,
        }
    }

    pub const fn duration_days(self) -> u32 {
        match self {
            Self::Monthly => 30,
            Self::QuarterlyDecoy => 90,
            Self::SixMonth => 180,
            Self::Annual => 365,
        }
    }

    pub const fn is_recommended_anchor(self) -> bool {
        matches!(self, Self::SixMonth)
    }
}

/// All 9 official PBank Premium entitlements unlocked simultaneously in PostgreSQL & Flutter.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PremiumEntitlements {
    pub verified_pioneer_badge: bool,       // 1. تیک رسمی پیشگام
    pub avatar_aura_glow: String,           // 2. هاله درخشان دور عکس پروفایل
    pub stealth_ghost_mode: bool,           // 3. مشاهده آنلاین بودن در حالت مخفی
    pub p2p_seen_receipts: bool,            // 4. دو تیک مشاهده رسید توسط گیرنده
    pub golden_royal_receipt: bool,         // 5. رسید تراکنش سلطنتی و طلایی
    pub hide_phone_in_receipts: bool,       // 6. مخفی‌سازی شماره موبایل در رسید غریبه‌ها
    pub dari_voice_announcer: bool,         // 7. سخنگوی صوتی دری ویژه دکان‌داران
    pub business_qr_profile: bool,          // 8. پروفایل کسب‌وکار و آدرس دکان روی کارت QR
    pub custom_pbank_alias: Option<String>, // 9. شناسه کوتاه اختصاصی و هدیه اشتراک به دوستان
}

impl PremiumEntitlements {
    pub fn full_platinum(alias: Option<String>) -> Self {
        Self {
            verified_pioneer_badge: true,
            avatar_aura_glow: "pistachio_gold".to_string(),
            stealth_ghost_mode: false,
            p2p_seen_receipts: true,
            golden_royal_receipt: true,
            hide_phone_in_receipts: true,
            dari_voice_announcer: true,
            business_qr_profile: true,
            custom_pbank_alias: alias,
        }
    }
}
