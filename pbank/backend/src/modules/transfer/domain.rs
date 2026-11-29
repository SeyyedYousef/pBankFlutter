//! Pure Hexagonal Domain: P2P Transfer State Machine, 10-Second Universal Undo Window & Seen Receipt Invariants.
//!
//! ZERO infrastructure imports.

use serde::{Deserialize, Serialize};
use thiserror::Error;

/// Exact 10-second Universal Undo window before a P2P transfer is irrevocably posted to TigerBeetle.
pub const UNDO_WINDOW_DURATION_SECS: u32 = 10;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum TransferLifecycleState {
    PendingUndoWindow,
    PostedIrrevocable,
    VoidedByUserUndo,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum TransferDomainError {
    #[error("فرستنده و گیرنده نمی‌توانند یک حساب یکسان باشند")]
    SelfTransferForbidden,
    #[error("یادداشت تراکنش نمی‌تواند بیش از ۱۴۰ نویسه باشد")]
    MemoTooLong,
    #[error("مهلت ۱۰ ثانیه‌ای لغو انتقال به پایان رسیده است")]
    UndoWindowElapsed,
    #[error("این انتقال قبلاً نهایی یا لغو شده است")]
    InvalidStateTransition,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct TransferAggregate {
    pub sender_tb_id: u128,
    pub recipient_tb_id: u128,
    pub amount_afn: u64,
    pub memo_dari: String,
    pub state: TransferLifecycleState,
    pub created_at_unix_ms: u64,
    pub seen_by_recipient: bool,
}

impl TransferAggregate {
    pub fn new(
        sender_tb_id: u128,
        recipient_tb_id: u128,
        amount_afn: u64,
        memo_dari: String,
        created_at_unix_ms: u64,
    ) -> Result<Self, TransferDomainError> {
        if sender_tb_id == recipient_tb_id {
            return Err(TransferDomainError::SelfTransferForbidden);
        }
        if memo_dari.chars().count() > 140 {
            return Err(TransferDomainError::MemoTooLong);
        }
        Ok(Self {
            sender_tb_id,
            recipient_tb_id,
            amount_afn,
            memo_dari,
            state: TransferLifecycleState::PendingUndoWindow,
            created_at_unix_ms,
            seen_by_recipient: false,
        })
    }

    pub fn undo(&mut self, now_unix_ms: u64) -> Result<(), TransferDomainError> {
        if self.state != TransferLifecycleState::PendingUndoWindow {
            return Err(TransferDomainError::InvalidStateTransition);
        }
        let elapsed_ms = now_unix_ms.saturating_sub(self.created_at_unix_ms);
        if elapsed_ms > u64::from(UNDO_WINDOW_DURATION_SECS) * 1_000 {
            return Err(TransferDomainError::UndoWindowElapsed);
        }
        self.state = TransferLifecycleState::VoidedByUserUndo;
        Ok(())
    }

    pub fn settle_after_window(&mut self) -> Result<(), TransferDomainError> {
        if self.state != TransferLifecycleState::PendingUndoWindow {
            return Err(TransferDomainError::InvalidStateTransition);
        }
        self.state = TransferLifecycleState::PostedIrrevocable;
        Ok(())
    }

    pub fn mark_seen_by_recipient(&mut self) {
        if self.state == TransferLifecycleState::PostedIrrevocable {
            self.seen_by_recipient = true;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn enforces_10_second_undo_deadline_and_prevents_self_transfer() {
        assert_eq!(
            TransferAggregate::new(100, 100, 500, String::new(), 1_000),
            Err(TransferDomainError::SelfTransferForbidden)
        );

        let mut tx = TransferAggregate::new(100, 200, 1_500, "بابت قرض الحسنه".into(), 10_000).unwrap();
        // At +10,001 ms (10.001s), undo must be rejected
        assert_eq!(tx.undo(20_001), Err(TransferDomainError::UndoWindowElapsed));
        // At +9,999 ms (9.999s), undo succeeds
        assert_eq!(tx.undo(19_999), Ok(()));
        assert_eq!(tx.state, TransferLifecycleState::VoidedByUserUndo);
    }
}
