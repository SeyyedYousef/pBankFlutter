//! PBank Premium Application Service: Atomic Subscription Settlement + 9-Entitlement Activation.

use chrono::{DateTime, Duration, Utc};
use serde::{Deserialize, Serialize};
use thiserror::Error;
use uuid::Uuid;

use crate::modules::ledger::domain::{AfnMoney, DomainLedgerError};
use crate::modules::premium::domain::{PremiumEntitlements, PremiumPlan};
use crate::platform::tigerbeetle::{
    ACCOUNT_PREMIUM_REVENUE, LedgerEngineError, TigerBeetleCluster, TransferCode,
};

#[derive(Debug, Error)]
pub enum PremiumAppError {
    #[error("شناسه اختصاصی باید بین ۳ تا ۲۰ حرف انگلیسی، عدد یا نقطه باشد")]
    InvalidCustomAlias,
    #[error(transparent)]
    Money(#[from] DomainLedgerError),
    #[error(transparent)]
    Ledger(#[from] LedgerEngineError),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PremiumActivationReceipt {
    pub subscription_id: Uuid,
    pub plan: PremiumPlan,
    pub charged_afn: u64,
    pub expires_at: DateTime<Utc>,
    pub entitlements: PremiumEntitlements,
}

pub struct PremiumApplicationService {
    ledger: TigerBeetleCluster,
}

impl PremiumApplicationService {
    pub fn new(ledger: TigerBeetleCluster) -> Self {
        Self { ledger }
    }

    pub async fn activate_plan(
        &self,
        user_tb_account_id: u128,
        plan: PremiumPlan,
        requested_alias: Option<String>,
    ) -> Result<PremiumActivationReceipt, PremiumAppError> {
        let normalized_alias = match requested_alias {
            Some(raw) => {
                let trimmed = raw.trim().trim_start_matches('@').to_ascii_lowercase();
                let valid = (3..=20).contains(&trimmed.len())
                    && trimmed
                        .chars()
                        .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '.' || c == '_');
                if !valid {
                    return Err(PremiumAppError::InvalidCustomAlias);
                }
                Some(format!("@{trimmed}"))
            }
            None => None,
        };

        let money = AfnMoney::from_afn(plan.price_afn())?;
        let tx_id = Uuid::now_v7();

        self.ledger
            .create_pending_transfer(
                tx_id.as_u128(),
                user_tb_account_id,
                ACCOUNT_PREMIUM_REVENUE,
                money.puls(),
                TransferCode::PremiumSubscription,
                15,
            )
            .await?;
        self.ledger.post_pending_transfer(tx_id.as_u128()).await?;

        Ok(PremiumActivationReceipt {
            subscription_id: tx_id,
            plan,
            charged_afn: plan.price_afn(),
            expires_at: Utc::now() + Duration::days(i64::from(plan.duration_days())),
            entitlements: PremiumEntitlements::full_platinum(normalized_alias),
        })
    }
}
