//! Layer 10: OpenTelemetry W3C `traceparent` Distributed Tracing + Prometheus / OpenMetrics Exporter.
//!
//! Exposes lock-free atomic counters matching `infra/observability/pbank_alerts.yaml` and
//! propagates W3C Trace Context (`00-<32-hex-trace-id>-<16-hex-span-id>-01`) across all API hops.

use std::sync::atomic::{AtomicU64, Ordering};

use axum::http::HeaderMap;
use uuid::Uuid;

/// Parsed or newly minted W3C Trace Context (`traceparent` header).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct W3cTraceContext {
    pub trace_id: String,
    pub parent_span_id: String,
    pub span_id: String,
    pub sampled: bool,
}

impl W3cTraceContext {
    /// Extracts an incoming W3C `traceparent` header or mints a fresh trace/span pair.
    pub fn from_headers_or_new(headers: &HeaderMap) -> Self {
        let new_span = Self::mint_span_id();
        if let Some(raw) = headers.get("traceparent").and_then(|v| v.to_str().ok()) {
            let parts: Vec<&str> = raw.trim().split('-').collect();
            if parts.len() == 4
                && parts[0] == "00"
                && parts[1].len() == 32
                && parts[2].len() == 16
                && parts[1].bytes().all(|b| b.is_ascii_hexdigit())
                && parts[2].bytes().all(|b| b.is_ascii_hexdigit())
                && parts[1] != "00000000000000000000000000000000"
            {
                let sampled = parts[3].ends_with('1');
                return Self {
                    trace_id: parts[1].to_ascii_lowercase(),
                    parent_span_id: parts[2].to_ascii_lowercase(),
                    span_id: new_span,
                    sampled,
                };
            }
        }
        let trace_id = Uuid::now_v7().simple().to_string();
        Self {
            trace_id,
            parent_span_id: "0000000000000000".into(),
            span_id: new_span,
            sampled: true,
        }
    }

    fn mint_span_id() -> String {
        let full = Uuid::now_v7().simple().to_string();
        full[16..32].to_string()
    }

    pub fn to_traceparent_header(&self) -> String {
        let flags = if self.sampled { "01" } else { "00" };
        format!("00-{}-{}-{flags}", self.trace_id, self.span_id)
    }
}

#[derive(Default)]
pub struct PBankMetricsRegistry {
    pub transfers_initiated_total: AtomicU64,
    pub transfer_undo_attempts_total: AtomicU64,
    pub transfer_undo_failed_total: AtomicU64,
    pub fintraca_str_alerts_total: AtomicU64,
    pub outbox_unpublished_events: AtomicU64,
    pub saga_compensated_total: AtomicU64,
    pub waf_blocked_requests_total: AtomicU64,
    pub rail_failovers_total: AtomicU64,
    pub admin_actions_total: AtomicU64,
    pub notifications_dispatched_total: AtomicU64,
}

impl PBankMetricsRegistry {
    pub const fn new() -> Self {
        Self {
            transfers_initiated_total: AtomicU64::new(0),
            transfer_undo_attempts_total: AtomicU64::new(0),
            transfer_undo_failed_total: AtomicU64::new(0),
            fintraca_str_alerts_total: AtomicU64::new(0),
            outbox_unpublished_events: AtomicU64::new(0),
            saga_compensated_total: AtomicU64::new(0),
            waf_blocked_requests_total: AtomicU64::new(0),
            rail_failovers_total: AtomicU64::new(0),
            admin_actions_total: AtomicU64::new(0),
            notifications_dispatched_total: AtomicU64::new(0),
        }
    }

    pub fn render_openmetrics(&self) -> String {
        let initiated = self.transfers_initiated_total.load(Ordering::Relaxed);
        let undo_attempts = self.transfer_undo_attempts_total.load(Ordering::Relaxed);
        let undo_failed = self.transfer_undo_failed_total.load(Ordering::Relaxed);
        let str_alerts = self.fintraca_str_alerts_total.load(Ordering::Relaxed);
        let outbox_lag = self.outbox_unpublished_events.load(Ordering::Relaxed);
        let saga_comp = self.saga_compensated_total.load(Ordering::Relaxed);
        let waf_blocks = self.waf_blocked_requests_total.load(Ordering::Relaxed);
        let rail_failovers = self.rail_failovers_total.load(Ordering::Relaxed);
        let admin_actions = self.admin_actions_total.load(Ordering::Relaxed);
        let notif_sent = self.notifications_dispatched_total.load(Ordering::Relaxed);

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
             pbank_outbox_unpublished_events {outbox_lag}\n\
             # HELP pbank_saga_compensated_total Total durable sagas automatically compensated after rail failure\n\
             # TYPE pbank_saga_compensated_total counter\n\
             pbank_saga_compensated_total {saga_comp}\n\
             # HELP pbank_waf_blocked_requests_total Total malicious requests blocked by Coraza/CrowdSec WAF guard\n\
             # TYPE pbank_waf_blocked_requests_total counter\n\
             pbank_waf_blocked_requests_total {waf_blocks}\n\
             # HELP pbank_rail_failovers_total Total automatic payment rail circuit-breaker failovers\n\
             # TYPE pbank_rail_failovers_total counter\n\
             pbank_rail_failovers_total {rail_failovers}\n\
             # HELP pbank_admin_actions_total Total RBAC-verified Back-Office administrative operations\n\
             # TYPE pbank_admin_actions_total counter\n\
             pbank_admin_actions_total {admin_actions}\n\
             # HELP pbank_notifications_dispatched_total Total multi-channel notifications dispatched\n\
             # TYPE pbank_notifications_dispatched_total counter\n\
             pbank_notifications_dispatched_total {notif_sent}\n"
        )
    }
}

#[cfg(test)]
mod tests {
    use axum::http::HeaderValue;

    use super::*;

    #[test]
    fn propagates_w3c_traceparent_and_mints_child_span() {
        let mut headers = HeaderMap::new();
        headers.insert(
            "traceparent",
            HeaderValue::from_static("00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01"),
        );
        let ctx = W3cTraceContext::from_headers_or_new(&headers);
        assert_eq!(ctx.trace_id, "4bf92f3577b34da6a3ce929d0e0e4736");
        assert_eq!(ctx.parent_span_id, "00f067aa0ba902b7");
        assert_ne!(ctx.span_id, ctx.parent_span_id);
        assert!(ctx.to_traceparent_header().starts_with("00-4bf92f3577b34da6a3ce929d0e0e4736-"));
    }
}
