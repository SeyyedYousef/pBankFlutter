//! Utilities Application Service: Executes 5-Carrier Afghan Top-Up & DABS Breshna Payments on TigerBeetle.

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use thiserror::Error;
use uuid::Uuid;

use crate::modules::ledger::domain::{AfnMoney, DomainLedgerError, ShariaContractType};
use crate::modules::utilities::domain::{
    BreshnaBillQuote, TopUpQuote, UtilitiesDomainError, quote_breshna_payment, quote_mobile_topup,
};
use crate::platform::tigerbeetle::{
    ACCOUNT_BRESHNA_CLEARING, ACCOUNT_TELECOM_CLEARING, LedgerEngineError, TigerBeetleCluster,
    TransferCode,
};

#[derive(Debug, Error)]
pub enum UtilitiesAppError {
    #[error(transparent)]
    Domain(#[from] UtilitiesDomainError),
    #[error(transparent)]
    Money(#[from] DomainLedgerError),
    #[error(transparent)]
    Ledger(#[from] LedgerEngineError),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TopUpReceipt {
    pub transaction_id: Uuid,
    pub normalized_phone: String,
    pub carrier_dari: String,
    pub quote: TopUpQuote,
    pub sharia_contract: ShariaContractType,
    pub settled_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BreshnaReceipt {
    pub transaction_id: Uuid,
    pub dabs_reference: String,
    pub quote: BreshnaBillQuote,
    pub sharia_contract: ShariaContractType,
    pub settled_at: DateTime<Utc>,
}

pub struct UtilitiesApplicationService {
    ledger: TigerBeetleCluster,
}

impl UtilitiesApplicationService {
    pub fn new(ledger: TigerBeetleCluster) -> Self {
        Self { ledger }
    }

    pub async fn execute_mobile_topup(
        &self,
        user_tb_account_id: u128,
        phone_raw: &str,
        amount_afn: u64,
        is_platinum: bool,
    ) -> Result<TopUpReceipt, UtilitiesAppError> {
        let (normalized_phone, quote) = quote_mobile_topup(phone_raw, amount_afn, is_platinum)?;
        let money = AfnMoney::from_afn(quote.face_value_afn)?;
        let tx_id = Uuid::now_v7();

        self.ledger
            .create_pending_transfer(
                tx_id.as_u128(),
                user_tb_account_id,
                ACCOUNT_TELECOM_CLEARING,
                money.puls(),
                TransferCode::TelecomTopUp,
                30,
            )
            .await?;
        self.ledger.post_pending_transfer(tx_id.as_u128()).await?;

        Ok(TopUpReceipt {
            transaction_id: tx_id,
            normalized_phone,
            carrier_dari: quote.carrier.dari_name().to_string(),
            quote,
            sharia_contract: ShariaContractType::Wakalah,
            settled_at: Utc::now(),
        })
    }

    pub async fn execute_breshna_payment(
        &self,
        user_tb_account_id: u128,
        meter_raw: &str,
        bill_amount_afn: u64,
        is_premium_or_platinum: bool,
    ) -> Result<BreshnaReceipt, UtilitiesAppError> {
        let quote = quote_breshna_payment(meter_raw, bill_amount_afn, is_premium_or_platinum)?;
        let money = AfnMoney::from_afn(quote.total_payable_afn)?;
        let tx_id = Uuid::now_v7();

        self.ledger
            .create_pending_transfer(
                tx_id.as_u128(),
                user_tb_account_id,
                ACCOUNT_BRESHNA_CLEARING,
                money.puls(),
                TransferCode::BreshnaBillPayment,
                30,
            )
            .await?;
        self.ledger.post_pending_transfer(tx_id.as_u128()).await?;

        Ok(BreshnaReceipt {
            transaction_id: tx_id,
            dabs_reference: format!("DABS-{}", &tx_id.simple().to_string()[..12].to_uppercase()),
            quote,
            sharia_contract: ShariaContractType::Wakalah,
            settled_at: Utc::now(),
        })
    }
}
