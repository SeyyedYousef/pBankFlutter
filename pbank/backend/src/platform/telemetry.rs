//! Prometheus / OpenMetrics Telemetry Exporter (`/metrics`) for PBank Core Banking SLOs.
//!
//! Exposes lock-free atomic counters matching `infra/observability/pbank_alerts.yaml`:
//! - `pbank_transfers_initiated_total`
//! - `pbank_transfer_undo_attempts_total`
//! - `pbank_transfer_undo_failed_total`
//! - `pbank_fintraca_str_alerts_total`
//! - `pbank_outbox_unpublished_events`

use std::sync::atomic::{AtomicU64, Ordering};

#[derive(Default)]
pub struct PBankMetricsRegistry {
    pub transfers_initiated_total: AtomicU64,
    pub transfer_undo_attempts_total: AtomicU64,
    pub transfer_undo_failed_total: AtomicU64,
    pub fintraca_str_alerts_total: AtomicU64,
    pub outbox_unpublished_events: AtomicU64,
}

impl PBankMetricsRegistry {
    pub const fn new() -> Self {
        Self {
            transfers_initiated_total: AtomicU64::new(0),
            transfer_undo_attempts_total: AtomicU64::new(0),
            transfer_undo_failed_total: AtomicU64::new(0),
            fintraca_str_alerts_total: AtomicU64::new(0),
            outbox_unpublished_events: AtomicU64::new(0),
        }
    }

    pub fn render_openmetrics(&self) -> String {
        let initiated = self.transfers_initiated_total.load(Ordering::Relaxed);
        let undo_attempts = self.transfer_undo_attempts_total.load(Ordering::Relaxed);
        let undo_failed = self.transfer_undo_failed_total.load(Ordering::Relaxed);
        let str_alerts = self.fintraca_str_alerts_total.load(Ordering::Relaxed);
        let outbox_lag = self.outbox_unpublished_events.load(Ordering::Relaxed);

        format!(
            "# HELP pbank_transfers_initiated_total Total P2P AFN transfers initiated on TigerBeetle 2PC\n\
             # TYPE pbank_transfers_initiated_total counter\n\
             pbank_transfers_initiated_total {initiated}\n\
             # HELP pbank_transfer_undo_attempts_total Total 10-second Universal Undo attempts\n\
             # TYPE pbank_transfer_undo_attempts_total counter\n\
             pbank_transfer_undo_attempts_total {undo_attempts}\n\
             # HELP pbank_transfer_undo_failed_total Total failed 10-second Universal Undo calls\n\
             # TYPE pbank_transfer_undo_failed_total counter\n\
             pbank_transfer_undo_failed_total {undo_failed}\n\
             # HELP pbank_fintraca_str_alerts_total Total DAB FinTRACA AML/CFT alerts raised\n\
             # TYPE pbank_fintraca_str_alerts_total counter\n\
             pbank_fintraca_str_alerts_total {str_alerts}\n\
             # HELP pbank_outbox_unpublished_events Current unpublished NATS JetStream outbox backlog\n\
             # TYPE pbank_outbox_unpublished_events gauge\n\
             pbank_outbox_unpublished_events {outbox_lag}\n"
        )
    }
}
