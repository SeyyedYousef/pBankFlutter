//! Layer 9: Novu-Style Multi-Channel Notification Orchestrator & Chatwoot-Style Support Desk.
//!
//! Guarantees customer delivery and live banking support across Afghanistan's intermittent networks:
//! - Priority channel routing: Push (FCM/APNs) -> Afghan SMS Gateway Fallback -> Email -> In-App.
//! - Idempotent delivery deduplication (`dedupe_key`) preventing duplicate debit alerts on retries.
//! - Localized Afghan Dari notification templates (zero non-Afghan terminology).
//! - Live Support Ticketing & Case Escalation store (`Chatwoot`-compatible conversation model)
//!   linking customer disputes directly to Back-Office agents (`SupportAgent`, `OpsAdmin`).

use std::collections::{HashMap, HashSet};
use std::sync::Arc;

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use tokio::sync::RwLock;
use uuid::Uuid;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum NotificationChannel {
    PushFcmApns,
    AfghanSms,
    TransactionalEmail,
    InAppInbox,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum NotificationPriority {
    CriticalSecurity,
    TransactionalReceipt,
    MarketingDigest,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum NotificationTemplate {
    TransferSent,
    TransferReceived,
    TransferUndone,
    SecurityFreezeAlert,
    KycCaseUpdated,
    SupportReplyReceived,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NotificationDispatchRecord {
    pub notification_id: Uuid,
    pub dedupe_key: String,
    pub user_id: Uuid,
    pub template: NotificationTemplate,
    pub priority: NotificationPriority,
    pub delivered_channel: NotificationChannel,
    pub attempted_channels: Vec<NotificationChannel>,
    pub title_dari: String,
    pub body_dari: String,
    pub created_at: DateTime<Utc>,
}

/// Renders standard Afghan Dari notification copy for banking events.
pub fn render_dari_template(
    template: NotificationTemplate,
    amount_afn: Option<u64>,
    counterparty: Option<&str>,
) -> (String, String) {
    let amt = amount_afn.unwrap_or(0);
    let peer = counterparty.unwrap_or("پی‌بانک");
    match template {
        NotificationTemplate::TransferSent => (
            "انتقال وجه موفق".into(),
            format!("مبلغ {amt} افغانی به {peer} ارسال شد. تا ۱۰ ثانیه امکان لغو دارید."),
        ),
        NotificationTemplate::TransferReceived => (
            "دریافت وجه در پی‌بانک".into(),
            format!("مبلغ {amt} افغانی از {peer} به حساب پی‌بانک شما واریز شد."),
        ),
        NotificationTemplate::TransferUndone => (
            "لغو انتقال و برگشت وجه".into(),
            format!("انتقال {amt} افغانی لغو شد و موجودی شما فوراً برگشت داده شد."),
        ),
        NotificationTemplate::SecurityFreezeAlert => (
            "هشدار امنیتی حساب پی‌بانک".into(),
            format!("وضعیت حفاظتی حساب شما تغییر کرد ({peer}). در صورت عدم اطلاع با پشتیبانی تماس بگیرید."),
        ),
        NotificationTemplate::KycCaseUpdated => (
            "به‌روزرسانی احراز هویت (KYC)".into(),
            format!("پرونده احراز هویت شما بررسی شد: {peer}."),
        ),
        NotificationTemplate::SupportReplyReceived => (
            "پاسخ تیم پشتیبانی پی‌بانک".into(),
            format!("پاسخ جدیدی برای تکت پشتیبانی شما ثبت شد: {peer}."),
        ),
    }
}

/// Novu-style multi-channel orchestrator with automatic fallback and idempotent dedupe.
#[derive(Clone, Default)]
pub struct NotificationOrchestrator {
    deliveries: Arc<RwLock<Vec<NotificationDispatchRecord>>>,
    seen_dedupe_keys: Arc<RwLock<HashSet<String>>>,
}

impl NotificationOrchestrator {
    pub fn new() -> Self {
        Self::default()
    }

    /// Routes a notification across available channels with automatic failover:
    /// Critical/Transactional events fall back `Push -> AfghanSms -> Email -> InAppInbox`.
    pub async fn dispatch_with_failover(
        &self,
        dedupe_key: String,
        user_id: Uuid,
        template: NotificationTemplate,
        priority: NotificationPriority,
        amount_afn: Option<u64>,
        counterparty: Option<&str>,
        push_reachable: bool,
        sms_reachable: bool,
        email_reachable: bool,
    ) -> Option<NotificationDispatchRecord> {
        {
            let mut seen = self.seen_dedupe_keys.write().await;
            if seen.contains(&dedupe_key) {
                return None;
            }
            if seen.len() > 32_768 {
                seen.clear();
            }
            seen.insert(dedupe_key.clone());
        }

        let plan: &[NotificationChannel] = match priority {
            NotificationPriority::CriticalSecurity => &[
                NotificationChannel::PushFcmApns,
                NotificationChannel::AfghanSms,
                NotificationChannel::TransactionalEmail,
                NotificationChannel::InAppInbox,
            ],
            NotificationPriority::TransactionalReceipt => &[
                NotificationChannel::PushFcmApns,
                NotificationChannel::AfghanSms,
                NotificationChannel::InAppInbox,
            ],
            NotificationPriority::MarketingDigest => &[
                NotificationChannel::InAppInbox,
                NotificationChannel::TransactionalEmail,
            ],
        };

        let mut attempted = Vec::new();
        let mut delivered = NotificationChannel::InAppInbox;
        for &ch in plan {
            attempted.push(ch);
            let ok = match ch {
                NotificationChannel::PushFcmApns => push_reachable,
                NotificationChannel::AfghanSms => sms_reachable,
                NotificationChannel::TransactionalEmail => email_reachable,
                NotificationChannel::InAppInbox => true,
            };
            if ok {
                delivered = ch;
                break;
            }
        }

        let (title_dari, body_dari) = render_dari_template(template, amount_afn, counterparty);
        let rec = NotificationDispatchRecord {
            notification_id: Uuid::now_v7(),
            dedupe_key,
            user_id,
            template,
            priority,
            delivered_channel: delivered,
            attempted_channels: attempted,
            title_dari,
            body_dari,
            created_at: Utc::now(),
        };

        let mut list = self.deliveries.write().await;
        if list.len() > 10_000 {
            list.drain(0..1_000);
        }
        list.push(rec.clone());
        Some(rec)
    }

    pub async fn list_for_user(&self, user_id: Uuid) -> Vec<NotificationDispatchRecord> {
        self.deliveries
            .read()
            .await
            .iter()
            .filter(|n| n.user_id == user_id)
            .cloned()
            .collect()
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TicketCategory {
    TransferDispute,
    BreshnaOrTopupIssue,
    KycVerification,
    CardSecurity,
    PremiumBilling,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TicketStatus {
    Open,
    AssignedToAgent,
    WaitingOnCustomer,
    Resolved,
    Closed,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TicketMessage {
    pub message_id: Uuid,
    pub sender_is_staff: bool,
    pub sender_label: String,
    pub body: String,
    pub sent_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SupportTicket {
    pub ticket_id: Uuid,
    pub user_id: Uuid,
    pub tb_account_id: u128,
    pub category: TicketCategory,
    pub subject: String,
    pub linked_transfer_id: Option<Uuid>,
    pub status: TicketStatus,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
    pub messages: Vec<TicketMessage>,
}

/// Chatwoot-style Live Support & Dispute Desk state store.
#[derive(Clone, Default)]
pub struct SupportDeskStore {
    tickets: Arc<RwLock<HashMap<Uuid, SupportTicket>>>,
}

impl SupportDeskStore {
    pub fn new() -> Self {
        Self::default()
    }

    pub async fn open_ticket(
        &self,
        user_id: Uuid,
        tb_account_id: u128,
        category: TicketCategory,
        subject: String,
        initial_message: String,
        linked_transfer_id: Option<Uuid>,
    ) -> Result<SupportTicket, &'static str> {
        let subj = subject.trim();
        let body = initial_message.trim();
        if subj.len() < 3 || subj.len() > 140 {
            return Err("عنوان تکت پشتیبانی باید بین ۳ تا ۱۴۰ حرف باشد");
        }
        if body.len() < 5 || body.len() > 2_000 {
            return Err("متن تکت پشتیبانی باید بین ۵ تا ۲۰۰۰ حرف باشد");
        }

        let now = Utc::now();
        let ticket = SupportTicket {
            ticket_id: Uuid::now_v7(),
            user_id,
            tb_account_id,
            category,
            subject: subj.to_string(),
            linked_transfer_id,
            status: TicketStatus::Open,
            created_at: now,
            updated_at: now,
            messages: vec![TicketMessage {
                message_id: Uuid::now_v7(),
                sender_is_staff: false,
                sender_label: "مشتری پی‌بانک".into(),
                body: body.to_string(),
                sent_at: now,
            }],
        };

        self.tickets
            .write()
            .await
            .insert(ticket.ticket_id, ticket.clone());
        Ok(ticket)
    }

    pub async fn list_for_user(&self, user_id: Uuid) -> Vec<SupportTicket> {
        let guard = self.tickets.read().await;
        let mut out: Vec<SupportTicket> = guard
            .values()
            .filter(|t| t.user_id == user_id)
            .cloned()
            .collect();
        out.sort_by(|a, b| b.updated_at.cmp(&a.updated_at));
        out
    }

    pub async fn reply_as_staff(
        &self,
        ticket_id: Uuid,
        staff_email: &str,
        reply_body: String,
        new_status: TicketStatus,
    ) -> Result<SupportTicket, &'static str> {
        let mut guard = self.tickets.write().await;
        let ticket = guard
            .get_mut(&ticket_id)
            .ok_or("تکت پشتیبانی مورد نظر یافت نشد")?;
        let now = Utc::now();
        ticket.status = new_status;
        ticket.updated_at = now;
        ticket.messages.push(TicketMessage {
            message_id: Uuid::now_v7(),
            sender_is_staff: true,
            sender_label: staff_email.to_string(),
            body: reply_body,
            sent_at: now,
        });
        Ok(ticket.clone())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn novu_orchestrator_falls_back_to_afghan_sms_and_deduplicates() {
        let orch = NotificationOrchestrator::new();
        let uid = Uuid::now_v7();

        // Push unavailable -> falls back seamlessly to Afghan SMS gateway
        let first = orch
            .dispatch_with_failover(
                "tx-001".into(),
                uid,
                NotificationTemplate::TransferSent,
                NotificationPriority::CriticalSecurity,
                Some(3_500),
                Some("@ahmad"),
                false,
                true,
                true,
            )
            .await
            .unwrap();
        assert_eq!(first.delivered_channel, NotificationChannel::AfghanSms);
        assert_eq!(
            first.attempted_channels,
            vec![NotificationChannel::PushFcmApns, NotificationChannel::AfghanSms]
        );

        // Duplicate dedupe_key is suppressed idempotently
        let dup = orch
            .dispatch_with_failover(
                "tx-001".into(),
                uid,
                NotificationTemplate::TransferSent,
                NotificationPriority::CriticalSecurity,
                Some(3_500),
                Some("@ahmad"),
                true,
                true,
                true,
            )
            .await;
        assert!(dup.is_none());
    }

    #[tokio::test]
    async fn chatwoot_support_desk_opens_and_resolves_dispute_ticket() {
        let desk = SupportDeskStore::new();
        let uid = Uuid::now_v7();
        let t = desk
            .open_ticket(
                uid,
                10_001,
                TicketCategory::BreshnaOrTopupIssue,
                "تأخیر در ثبت بل برق برشنا".into(),
                "مبلغ ۴۲۰۰ افغانی کم شد اما رسید برشنا دیر آمد.".into(),
                Some(Uuid::now_v7()),
            )
            .await
            .unwrap();
        assert_eq!(t.status, TicketStatus::Open);

        let resolved = desk
            .reply_as_staff(
                t.ticket_id,
                "support@pbank.af",
                "تراکنش از طریق Saga به صورت خودکار بررسی و تأیید شد.".into(),
                TicketStatus::Resolved,
            )
            .await
            .unwrap();
        assert_eq!(resolved.status, TicketStatus::Resolved);
        assert_eq!(resolved.messages.len(), 2);
    }
}
