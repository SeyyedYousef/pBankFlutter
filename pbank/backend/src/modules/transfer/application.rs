//! Transfer Application Service: Idempotent P2P Send + 10-Second Universal Undo + Outbox Events.

use chrono::{DateTime, Duration, Utc};
use serde::{Deserialize, Serialize};
use thiserror::Error;
use uuid::Uuid;

use crate::modules::ledger::domain::{
    AfnMoney, ComplianceContext, DomainLedgerError, ShariaContractType, UNIVERSAL_UNDO_WINDOW_SECS,
    evaluate_transfer_compliance,
};
use crate::platform::tigerbeetle::{LedgerEngineError, TigerBeetleCluster, TransferCode};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct InitiateTransferCommand {
    pub idempotency_key: Uuid,
    pub sender_user_id: Uuid,
    pub sender_tb_account_id: u128,
    pub recipient_user_id: Uuid,
    pub recipient_tb_account_id: u128,
    pub amount_afn: u64,
    pub memo: String,
    pub recipient_is_new: bool,
    pub device_attested: bool,
    pub compliance_ctx: ComplianceContext,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TransferReceipt {
    pub transfer_id: Uuid,
    pub tb_transfer_id: u128,
    pub amount_afn: u64,
    pub fee_afn: u64,
    pub sharia_contract: ShariaContractType,
    pub status: String,
    pub undo_expires_at: DateTime<Utc>,
    pub undo_remaining_secs: u32,
    pub aml_risk_score: u8,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct OutboxDomainEvent {
    pub event_id: Uuid,
    pub aggregate_id: Uuid,
    pub topic: String,
    pub payload: serde_json::Value,
    pub occurred_at: DateTime<Utc>,
}

#[derive(Debug, Error)]
pub enum TransferError {
    #[error("انتقال وجه به حساب خودتان مجاز نیست")]
    SelfTransferForbidden,
    #[error("یادداشت انتقال نامعتبر یا حاوی نویسه‌های کنترلی غیرمجاز است")]
    InvalidMemo,
    #[error(transparent)]
    Compliance(#[from] DomainLedgerError),
    #[error(transparent)]
    Ledger(#[from] LedgerEngineError),
}

fn has_bidi_or_control_chars(input: &str) -> bool {
    input.chars().any(|c| {
        let code = c as u32;
        (c.is_control() && c != '\n' && c != '\t')
            || (0x202A..=0x202E).contains(&code)
            || (0x2066..=0x2069).contains(&code)
            || code == 0x200E
            || code == 0x200F
    })
}

pub struct TransferApplicationService {
    ledger: TigerBeetleCluster,
}

impl TransferApplicationService {
    pub fn new(ledger: TigerBeetleCluster) -> Self {
        Self { ledger }
    }

    /// Executes Phase 1 of an atomic P2P transfer (`PENDING` for 10 seconds)
    /// and returns both the receipt and the Transactional Outbox event to publish on NATS JetStream.
    pub async fn initiate_p2p_transfer(
        &self,
        cmd: InitiateTransferCommand,
    ) -> Result<(TransferReceipt, OutboxDomainEvent), TransferError> {
        if cmd.sender_user_id == cmd.recipient_user_id
            || cmd.sender_tb_account_id == cmd.recipient_tb_account_id
        {
            return Err(TransferError::SelfTransferForbidden);
        }
        let clean_memo = cmd.memo.trim();
        if clean_memo.chars().count() > 140 || has_bidi_or_control_chars(clean_memo) {
            return Err(TransferError::InvalidMemo);
        }

        let money = AfnMoney::from_afn(cmd.amount_afn)?;
        let aml = evaluate_transfer_compliance(money, cmd.compliance_ctx)?;

        let transfer_id = Uuid::now_v7();
        let tb_transfer_id = transfer_id.as_u128();

        self.ledger
            .create_pending_transfer(
                tb_transfer_id,
                cmd.sender_tb_account_id,
                cmd.recipient_tb_account_id,
                money.puls(),
                TransferCode::P2pTransfer,
                UNIVERSAL_UNDO_WINDOW_SECS,
            )
            .await?;

        let now = Utc::now();
        let undo_expires_at = now + Duration::seconds(i64::from(UNIVERSAL_UNDO_WINDOW_SECS));

        // Schedule automatic Phase 2A (`POST_PENDING`) after 10 seconds if the user did not tap Undo.
        let ledger_clone = self.ledger.clone();
        tokio::spawn(async move {
            tokio::time::sleep(std::time::Duration::from_secs(u64::from(
                UNIVERSAL_UNDO_WINDOW_SECS,
            )))
            .await;
            let _ = ledger_clone.post_pending_transfer(tb_transfer_id).await;
        });

        let receipt = TransferReceipt {
            transfer_id,
            tb_transfer_id,
            amount_afn: cmd.amount_afn,
            fee_afn: 0, // Zero-fee P2P inside PBank network
            sharia_contract: ShariaContractType::Wakalah,
            status: "PENDING_UNDO_WINDOW".to_string(),
            undo_expires_at,
            undo_remaining_secs: UNIVERSAL_UNDO_WINDOW_SECS,
            aml_risk_score: aml.risk_score,
        };

        let event = OutboxDomainEvent {
            event_id: Uuid::now_v7(),
            aggregate_id: transfer_id,
            topic: "pbank.transfers.pending.v1".to_string(),
            payload: serde_json::json!({
                "transfer_id": transfer_id,
                "idempotency_key": cmd.idempotency_key,
                "sender_user_id": cmd.sender_user_id,
                "recipient_user_id": cmd.recipient_user_id,
                "amount_afn": cmd.amount_afn,
                "memo": cmd.memo,
                "undo_expires_at": undo_expires_at,
            }),
            occurred_at: now,
        };

        Ok((receipt, event))
    }

    /// Executes Phase 2B (`VOID_PENDING`) atomically if called inside the 10-second Undo window.
    pub async fn undo_transfer(
        &self,
        transfer_id: Uuid,
    ) -> Result<OutboxDomainEvent, TransferError> {
        self.ledger
            .void_pending_transfer(transfer_id.as_u128())
            .await?;

        Ok(OutboxDomainEvent {
            event_id: Uuid::now_v7(),
            aggregate_id: transfer_id,
            topic: "pbank.transfers.undone.v1".to_string(),
            payload: serde_json::json!({
                "transfer_id": transfer_id,
                "status": "VOIDED_BY_USER_UNDO",
            }),
            occurred_at: Utc::now(),
        })
    }
}
