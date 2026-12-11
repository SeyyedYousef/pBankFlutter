//! Pure Hexagonal Domain: PBank Rewards Engine (π-Cycle 3.14%, 3-1-4 Pulse Rings,
//! 164 AFN Season 1 Cap, 1-Tap Instant Claim Vault, White-Hat 7-Day Streak Shield).
//!
//! ZERO infrastructure imports. Zero dark patterns, zero lotteries, 100% Sharia Hibah compliant.

use serde::{Deserialize, Serialize};
use thiserror::Error;

/// Season 1 guaranteed deterministic reward pool per pioneer (`164 AFN`).
pub const SEASON1_CAP_AFN: u64 = 164;

/// Pioneer tier thresholds & cashback basis points (100 bps = 1.00%, 314 bps = 3.14% π-Rate).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum PioneerTier {
    Pioneer,   // 0..=499 XP -> 1.00%
    Vanguard,  // 500..=1499 XP -> 2.00%
    Platinum,  // 1500+ XP -> 3.14% (π-Cycle Platinum)
}

impl PioneerTier {
    pub const fn from_xp(xp: u32) -> Self {
        if xp >= 1_500 {
            Self::Platinum
        } else if xp >= 500 {
            Self::Vanguard
        } else {
            Self::Pioneer
        }
    }

    pub const fn cashback_bps(self) -> u32 {
        match self {
            Self::Pioneer => 100,
            Self::Vanguard => 200,
            Self::Platinum => 314,
        }
    }
}

/// 3-1-4 Weekly Pulse Ring progress (3 P2P transfers, 1 utility bill/top-up, 4 active days).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct PulseRings314 {
    pub p2p_transfers_done: u8, // target 3
    pub utility_bills_done: u8, // target 1
    pub active_days_done: u8,   // target 4
}

impl PulseRings314 {
    pub const fn is_complete(self) -> bool {
        self.p2p_transfers_done >= 3 && self.utility_bills_done >= 1 && self.active_days_done >= 4
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RewardsProfile {
    pub xp: u32,
    pub streak_days: u16,
    /// White-Hat Streak Shield protects a 7-day streak automatically when a user misses 1 day.
    pub streak_shields_available: u8,
    pub season1_claimed_afn: u64,
    pub claimable_vault_afn: u64,
    pub pulse: PulseRings314,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum RewardsDomainError {
    #[error("مبلغی برای انتقال فوری در گاوصندوق پاداش وجود ندارد")]
    EmptyClaimVault,
    #[error("سقف پاداش فصل اول (۱۶۴ افغانی) تکمیل شده است")]
    SeasonCapReached,
}

impl RewardsProfile {
    pub const fn tier(&self) -> PioneerTier {
        PioneerTier::from_xp(self.xp)
    }

    pub const fn remaining_season_cap_afn(&self) -> u64 {
        SEASON1_CAP_AFN.saturating_sub(self.season1_claimed_afn + self.claimable_vault_afn)
    }

    /// Credits deterministic cashback into the Instant Claim Vault, respecting the 164 AFN Season 1 cap.
    pub fn accrue_reward(&mut self, reward_afn: u64, xp_gain: u32) -> u64 {
        self.xp = self.xp.saturating_add(xp_gain);
        let room = self.remaining_season_cap_afn();
        let granted = reward_afn.min(room);
        self.claimable_vault_afn = self.claimable_vault_afn.saturating_add(granted);
        granted
    }

    /// Processes a missed day using the White-Hat Streak Shield (never punishes unfairly if shield > 0).
    pub fn record_missed_day(&mut self) -> bool {
        if self.streak_shields_available > 0 && self.streak_days > 0 {
            self.streak_shields_available -= 1;
            true // Streak preserved by shield
        } else {
            self.streak_days = 0;
            false
        }
    }

    /// Executes 1-tap Instant Claim from Rewards Vault to main AFN Wallet (returns AFN to credit).
    pub fn claim_vault(&mut self) -> Result<u64, RewardsDomainError> {
        if self.claimable_vault_afn == 0 {
            return Err(RewardsDomainError::EmptyClaimVault);
        }
        let remaining_cap = SEASON1_CAP_AFN.saturating_sub(self.season1_claimed_afn);
        if remaining_cap == 0 {
            self.claimable_vault_afn = 0;
            return Err(RewardsDomainError::SeasonCapReached);
        }
        let amount = self.claimable_vault_afn.min(remaining_cap);
        self.claimable_vault_afn = 0;
        self.season1_claimed_afn = self.season1_claimed_afn.saturating_add(amount);
        Ok(amount)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn enforces_164_afn_season1_cap_and_white_hat_shield() {
        let mut profile = RewardsProfile {
            xp: 1600,
            streak_days: 7,
            streak_shields_available: 1,
            season1_claimed_afn: 140,
            claimable_vault_afn: 10,
            pulse: PulseRings314 {
                p2p_transfers_done: 3,
                utility_bills_done: 1,
                active_days_done: 4,
            },
        };
        assert_eq!(profile.tier(), PioneerTier::Platinum);
        assert_eq!(profile.tier().cashback_bps(), 314);
        assert!(profile.pulse.is_complete());

        // Only 14 AFN remaining under 164 AFN cap
        let granted = profile.accrue_reward(50, 100);
        assert_eq!(granted, 14);
        assert_eq!(profile.claim_vault().unwrap(), 24);
        assert_eq!(profile.season1_claimed_afn, 164);

        // Shield preserves 7-day streak
        assert!(profile.record_missed_day());
        assert_eq!(profile.streak_days, 7);
        assert_eq!(profile.streak_shields_available, 0);
    }
}
