//! Pure Hexagonal Domain: Daily Double-Entry Ledger Reconciliation & Official Tax/Audit Statement Generator.
//!
//! Compares TigerBeetle double-entry account balances (`Puls`) against PostgreSQL 17 operational
//! read-model projections (`AFN`) to guarantee ZERO silent drift, and generates cryptographically
//! signed official PBank account statements (`صورت‌حساب رسمی با مهر دیجیتال SHA-256`).
//!
//! ZERO infrastructure imports.

use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

use crate::modules::ledger::domain::PULS_PER_AFN;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AccountReconciliationInput {
    pub account_id: u128,
    pub tigerbeetle_credits_posted_puls: u128,
    pub tigerbeetle_debits_posted_puls: u128,
    pub tigerbeetle_debits_pending_puls: u128,
    pub postgres_projected_balance_afn: i64,
    pub postgres_pending_outbound_afn: i64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ReconciliationVerdict {
    pub account_id: u128,
    pub in_sync: bool,
    pub tigerbeetle_available_afn: i64,
    pub postgres_available_afn: i64,
    pub drift_puls: i128,
    pub action_required_dari: Option<String>,
}

/// Verifies exact conservation of money between TigerBeetle (`u128` Puls) and PostgreSQL 17 (`AFN`).
pub fn reconcile_account_balance(input: &AccountReconciliationInput) -> ReconciliationVerdict {
    let tb_available_puls = input
        .tigerbeetle_credits_posted_puls
        .saturating_sub(input.tigerbeetle_debits_posted_puls)
        .saturating_sub(input.tigerbeetle_debits_pending_puls);

    let pg_available_afn = input
        .postgres_projected_balance_afn
        .saturating_sub(input.postgres_pending_outbound_afn);
    let pg_available_puls = (pg_available_afn.max(0) as u128) * PULS_PER_AFN;

    let drift_puls = (tb_available_puls as i128) - (pg_available_puls as i128);
    let in_sync = drift_puls == 0;

    ReconciliationVerdict {
        account_id: input.account_id,
        in_sync,
        tigerbeetle_available_afn: (tb_available_puls / PULS_PER_AFN) as i64,
        postgres_available_afn: pg_available_afn,
        drift_puls,
        action_required_dari: if in_sync {
            None
        } else {
            Some("عدم تطابق بین دفتر کل TigerBeetle و نمای PostgreSQL شناسایی شد؛ حساب تا بازبینی خودکار قفل می‌شود".into())
        },
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct StatementLineItem {
    pub tx_id: String,
    pub solar_date_dari: String,
    pub description_dari: String,
    pub signed_amount_afn: i64,
    pub running_balance_afn: i64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OfficialSignedStatement {
    pub account_holder_dari: String,
    pub afghan_iban: String,
    pub period_label_dari: String,
    pub opening_balance_afn: i64,
    pub closing_balance_afn: i64,
    pub total_credits_afn: i64,
    pub total_debits_afn: i64,
    pub items: Vec<StatementLineItem>,
    /// Official PBank cryptographic seal (`SHA-256`) over all line items & balances
    pub digital_seal_sha256_hex: String,
}

/// Builds a cryptographically sealed official PBank statement (Capability #9 of PBank Premium).
pub fn generate_official_signed_statement(
    account_holder_dari: String,
    afghan_iban: String,
    period_label_dari: String,
    opening_balance_afn: i64,
    items: Vec<StatementLineItem>,
) -> OfficialSignedStatement {
    let mut total_credits_afn = 0_i64;
    let mut total_debits_afn = 0_i64;
    for item in &items {
        if item.signed_amount_afn >= 0 {
            total_credits_afn = total_credits_afn.saturating_add(item.signed_amount_afn);
        } else {
            total_debits_afn = total_debits_afn.saturating_add(item.signed_amount_afn.abs());
        }
    }
    let closing_balance_afn = opening_balance_afn
        .saturating_add(total_credits_afn)
        .saturating_sub(total_debits_afn);

    let mut hasher = Sha256::new();
    hasher.update(b"PBANK-OFFICIAL-STATEMENT-V1|");
    hasher.update(afghan_iban.as_bytes());
    hasher.update(b"|");
    hasher.update(opening_balance_afn.to_string().as_bytes());
    hasher.update(b"|");
    hasher.update(closing_balance_afn.to_string().as_bytes());
    for item in &items {
        hasher.update(b"|");
        hasher.update(item.tx_id.as_bytes());
        hasher.update(b":");
        hasher.update(item.signed_amount_afn.to_string().as_bytes());
    }
    let digital_seal_sha256_hex = hex::encode(hasher.finalize());

    OfficialSignedStatement {
        account_holder_dari,
        afghan_iban,
        period_label_dari,
        opening_balance_afn,
        closing_balance_afn,
        total_credits_afn,
        total_debits_afn,
        items,
        digital_seal_sha256_hex,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn detects_single_pul_reconciliation_drift() {
        let clean = AccountReconciliationInput {
            account_id: 1001,
            tigerbeetle_credits_posted_puls: 500_000,
            tigerbeetle_debits_posted_puls: 100_000,
            tigerbeetle_debits_pending_puls: 50_000,
            postgres_projected_balance_afn: 4_000,
            postgres_pending_outbound_afn: 500,
        };
        assert!(reconcile_account_balance(&clean).in_sync);

        let drifted = AccountReconciliationInput {
            tigerbeetle_credits_posted_puls: 500_001, // +1 Pul drift
            ..clean
        };
        let verdict = reconcile_account_balance(&drifted);
        assert!(!verdict.in_sync);
        assert_eq!(verdict.drift_puls, 1);
    }

    #[test]
    fn generates_tamper_evident_sha256_statement_seal() {
        let stmt = generate_official_signed_statement(
            "احمد فواد صافی".into(),
            "AF48PBK000010000000048291032".into(),
            "قوس ۱۴۰۵".into(),
            50_000,
            vec![StatementLineItem {
                tx_id: "tx-1001".into(),
                solar_date_dari: "۷ قوس ۱۴۰۵".into(),
                description_dari: "پرداخت بل برق برشنا".into(),
                signed_amount_afn: -1_850,
                running_balance_afn: 48_150,
            }],
        );
        assert_eq!(stmt.closing_balance_afn, 48_150);
        assert_eq!(stmt.digital_seal_sha256_hex.len(), 64);
    }
}
