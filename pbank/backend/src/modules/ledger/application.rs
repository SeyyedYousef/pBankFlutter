//! Ledger Application Service: Wallet Balance Query, DAB Remaining Limits & Official Signed Statement.

use serde::{Deserialize, Serialize};
use thiserror::Error;

use crate::modules::ledger::domain::{DabKycTier, PULS_PER_AFN};
use crate::modules::ledger::reconciliation::{
    AccountReconciliationInput, OfficialSignedStatement, ReconciliationVerdict, StatementLineItem,
    generate_official_signed_statement, reconcile_account_balance,
};
use crate::platform::tigerbeetle::{LedgerEngineError, TigerBeetleCluster};

#[derive(Debug, Error)]
pub enum LedgerAppError {
    #[error(transparent)]
    Engine(#[from] LedgerEngineError),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WalletOverviewDto {
    pub tb_account_id: u128,
    pub available_balance_afn: u64,
    pub pending_outbound_afn: u64,
    pub kyc_tier: DabKycTier,
    pub daily_remaining_afn: u64,
    pub monthly_remaining_afn: u64,
}

pub struct LedgerApplicationService {
    ledger: TigerBeetleCluster,
}

impl LedgerApplicationService {
    pub fn new(ledger: TigerBeetleCluster) -> Self {
        Self { ledger }
    }

    pub async fn get_wallet_overview(
        &self,
        tb_account_id: u128,
        tier: DabKycTier,
        spent_today_afn: u64,
        spent_month_afn: u64,
    ) -> Result<WalletOverviewDto, LedgerAppError> {
        let acc = self.ledger.get_account(tb_account_id).await?;
        let available_balance_afn = (acc.available_balance_puls() / PULS_PER_AFN) as u64;
        let pending_outbound_afn = (acc.debits_pending / PULS_PER_AFN) as u64;

        Ok(WalletOverviewDto {
            tb_account_id,
            available_balance_afn,
            pending_outbound_afn,
            kyc_tier: tier,
            daily_remaining_afn: tier.daily_limit_afn().saturating_sub(spent_today_afn),
            monthly_remaining_afn: tier.monthly_limit_afn().saturating_sub(spent_month_afn),
        })
    }

    pub async fn verify_account_reconciliation(
        &self,
        tb_account_id: u128,
        postgres_projected_balance_afn: i64,
        postgres_pending_outbound_afn: i64,
    ) -> Result<ReconciliationVerdict, LedgerAppError> {
        let acc = self.ledger.get_account(tb_account_id).await?;
        Ok(reconcile_account_balance(&AccountReconciliationInput {
            account_id: tb_account_id,
            tigerbeetle_credits_posted_puls: acc.credits_posted,
            tigerbeetle_debits_posted_puls: acc.debits_posted,
            tigerbeetle_debits_pending_puls: acc.debits_pending,
            postgres_projected_balance_afn,
            postgres_pending_outbound_afn,
        }))
    }

    pub fn export_official_statement(
        &self,
        account_holder_dari: String,
        afghan_iban: String,
        period_label_dari: String,
        opening_balance_afn: i64,
        items: Vec<StatementLineItem>,
    ) -> OfficialSignedStatement {
        generate_official_signed_statement(
            account_holder_dari,
            afghan_iban,
            period_label_dari,
            opening_balance_afn,
            items,
        )
    }
}
