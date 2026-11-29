//! Rewards Application Service: 1-Tap Instant Claim Vault settling Sharia Hibah from TigerBeetle Season 1 Pool.

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use thiserror::Error;
use uuid::Uuid;

use crate::modules::ledger::domain::{AfnMoney, DomainLedgerError, ShariaContractType};
use crate::modules::rewards::domain::{RewardsDomainError, RewardsProfile};
use crate::platform::tigerbeetle::{
    ACCOUNT_REWARDS_SEASON1_POOL, LedgerEngineError, TigerBeetleCluster, TransferCode,
};

#[derive(Debug, Error)]
pub enum RewardsAppError {
    #[error(transparent)]
    Domain(#[from] RewardsDomainError),
    #[error(transparent)]
    Money(#[from] DomainLedgerError),
    #[error(transparent)]
    Ledger(#[from] LedgerEngineError),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct InstantClaimReceipt {
    pub transfer_id: Uuid,
    pub credited_afn: u64,
    pub season1_claimed_total_afn: u64,
    pub remaining_season_cap_afn: u64,
    pub sharia_contract: ShariaContractType,
    pub claimed_at: DateTime<Utc>,
}

pub struct RewardsApplicationService {
    ledger: TigerBeetleCluster,
}

impl RewardsApplicationService {
    pub fn new(ledger: TigerBeetleCluster) -> Self {
        Self { ledger }
    }

    /// Atomically settles the user's Instant Claim Vault from `ACCOUNT_REWARDS_SEASON1_POOL`
    /// into their personal TigerBeetle wallet under Sharia `Hibah` (promotional gift, 0% Riba).
    pub async fn execute_instant_claim(
        &self,
        user_tb_account_id: u128,
        profile: &mut RewardsProfile,
    ) -> Result<InstantClaimReceipt, RewardsAppError> {
        let claim_afn = profile.claim_vault()?;
        let money = AfnMoney::from_afn(claim_afn)?;
        let tx_id = Uuid::now_v7();

        self.ledger
            .create_pending_transfer(
                tx_id.as_u128(),
                ACCOUNT_REWARDS_SEASON1_POOL,
                user_tb_account_id,
                money.puls(),
                TransferCode::RewardCashbackClaim,
                15,
            )
            .await?;
        self.ledger.post_pending_transfer(tx_id.as_u128()).await?;

        Ok(InstantClaimReceipt {
            transfer_id: tx_id,
            credited_afn: claim_afn,
            season1_claimed_total_afn: profile.season1_claimed_afn,
            remaining_season_cap_afn: profile.remaining_season_cap_afn(),
            sharia_contract: ShariaContractType::Hibah,
            claimed_at: Utc::now(),
        })
    }
}
