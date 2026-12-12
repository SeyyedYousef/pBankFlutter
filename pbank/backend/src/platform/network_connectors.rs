//! Production Outbound Network Connectors (Real HTTP/TLS via `reqwest` & Binary TCP via `tokio::net::TcpStream`).
//!
//! Connects PBank Core API to live external banking & observability infrastructure when configured
//! via trusted server-side environment variables (never user-controlled URLs):
//! - Layer 1: TigerBeetle TCP cluster dial probe & binary VSR frame header validator
//! - Layer 7: Binary TCP ISO 8583 Card Switch (`AfPay`) + HTTP/XML ISO 20022 (`DAB RTGS`)
//! - Layer 8: OpenBao / Vault Transit HTTP API (`/v1/transit/encrypt`, `/decrypt`, `/rewrap`, `/rotate`)
//! - Layer 9: Firebase FCM Push HTTP v1 + Afghan SMS Gateway HTTP API
//! - Layer 10: ClickHouse OLAP `JSONEachRow` HTTP Writer + OpenTelemetry OTLP `/v1/traces` Exporter

use std::time::Duration;

use base64::Engine;
use base64::engine::general_purpose::STANDARD as BASE64_STD;
use chrono::Utc;
use serde::{Deserialize, Serialize};
use thiserror::Error;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;

use crate::platform::payment_rails::{Iso8583Message, PBANK_DAB_BIC};
use crate::platform::telemetry::W3cTraceContext;

#[derive(Debug, Error)]
pub enum ConnectorError {
    #[error("اتصال شبکه به سرویس بیرونی پیکربندی نشده است")]
    NotConfigured,
    #[error("خطای ارتباط HTTP/TLS با درگاه بیرونی: {0}")]
    Http(String),
    #[error("خطای سوکت باینری TCP با سوییچ بانکی: {0}")]
    Tcp(String),
    #[error("پاسخ دریافتی از سرویس بیرونی نامعتبر است: {0}")]
    InvalidResponse(String),
}

fn build_tls_http_client() -> reqwest::Client {
    reqwest::Client::builder()
        .connect_timeout(Duration::from_secs(4))
        .timeout(Duration::from_secs(10))
        .pool_max_idle_per_host(16)
        .user_agent("PBank-Core-Banking/2.0")
        .build()
        .expect("valid reqwest rustls client")
}

/// Layer 8: Live OpenBao / Vault Transit KMS HTTP Client.
#[derive(Clone)]
pub struct OpenBaoHttpClient {
    client: reqwest::Client,
    base_url: Option<String>,
    token: Option<String>,
    key_name: String,
}

#[derive(Debug, Deserialize)]
struct VaultTransitEnvelope<T> {
    data: T,
}

#[derive(Debug, Deserialize)]
struct VaultEncryptData {
    ciphertext: String,
}

#[derive(Debug, Deserialize)]
struct VaultDecryptData {
    plaintext: String,
}

impl OpenBaoHttpClient {
    pub fn from_env() -> Self {
        let base_url = std::env::var("PBANK_OPENBAO_ADDR")
            .ok()
            .filter(|v| !v.trim().is_empty())
            .map(|v| v.trim_end_matches('/').to_string());
        let token = std::env::var("PBANK_OPENBAO_ROOT_TOKEN")
            .ok()
            .filter(|v| !v.trim().is_empty());
        let key_name = std::env::var("PBANK_KMS_KEY_ID")
            .ok()
            .filter(|v| !v.trim().is_empty())
            .unwrap_or_else(|| "pbank-pii-master".into());
        Self {
            client: build_tls_http_client(),
            base_url,
            token,
            key_name,
        }
    }

    pub fn is_configured(&self) -> bool {
        self.base_url.is_some() && self.token.is_some()
    }

    pub async fn transit_encrypt(&self, plaintext: &[u8]) -> Result<String, ConnectorError> {
        let (Some(base), Some(token)) = (&self.base_url, &self.token) else {
            return Err(ConnectorError::NotConfigured);
        };
        let url = format!("{base}/v1/transit/encrypt/{}", self.key_name);
        let resp = self
            .client
            .post(&url)
            .header("X-Vault-Token", token)
            .json(&serde_json::json!({ "plaintext": BASE64_STD.encode(plaintext) }))
            .send()
            .await
            .map_err(|e| ConnectorError::Http(e.to_string()))?;
        if !resp.status().is_success() {
            return Err(ConnectorError::InvalidResponse(format!(
                "OpenBao HTTP {}",
                resp.status()
            )));
        }
        let parsed: VaultTransitEnvelope<VaultEncryptData> = resp
            .json()
            .await
            .map_err(|e| ConnectorError::InvalidResponse(e.to_string()))?;
        Ok(parsed.data.ciphertext)
    }

    pub async fn transit_decrypt(&self, ciphertext: &str) -> Result<Vec<u8>, ConnectorError> {
        let (Some(base), Some(token)) = (&self.base_url, &self.token) else {
            return Err(ConnectorError::NotConfigured);
        };
        let url = format!("{base}/v1/transit/decrypt/{}", self.key_name);
        let resp = self
            .client
            .post(&url)
            .header("X-Vault-Token", token)
            .json(&serde_json::json!({ "ciphertext": ciphertext }))
            .send()
            .await
            .map_err(|e| ConnectorError::Http(e.to_string()))?;
        if !resp.status().is_success() {
            return Err(ConnectorError::InvalidResponse(format!(
                "OpenBao HTTP {}",
                resp.status()
            )));
        }
        let parsed: VaultTransitEnvelope<VaultDecryptData> = resp
            .json()
            .await
            .map_err(|e| ConnectorError::InvalidResponse(e.to_string()))?;
        BASE64_STD
            .decode(parsed.data.plaintext)
            .map_err(|e| ConnectorError::InvalidResponse(e.to_string()))
    }

    pub async fn transit_rotate_key(&self) -> Result<(), ConnectorError> {
        let (Some(base), Some(token)) = (&self.base_url, &self.token) else {
            return Err(ConnectorError::NotConfigured);
        };
        let url = format!("{base}/v1/transit/keys/{}/rotate", self.key_name);
        let resp = self
            .client
            .post(&url)
            .header("X-Vault-Token", token)
            .send()
            .await
            .map_err(|e| ConnectorError::Http(e.to_string()))?;
        if !resp.status().is_success() {
            return Err(ConnectorError::InvalidResponse(format!(
                "OpenBao rotate HTTP {}",
                resp.status()
            )));
        }
        Ok(())
    }
}

/// Layer 7: Real Binary TCP ISO 8583 Card Switch Client (AfPay / Card Network).
#[derive(Clone)]
pub struct Iso8583TcpSwitchClient {
    switch_addr: Option<String>,
}

impl Iso8583TcpSwitchClient {
    pub fn from_env() -> Self {
        let switch_addr = std::env::var("PBANK_AFPAY_SWITCH_ADDR")
            .ok()
            .filter(|v| !v.trim().is_empty());
        Self { switch_addr }
    }

    pub fn is_configured(&self) -> bool {
        self.switch_addr.is_some()
    }

    /// Sends a 2-byte big-endian length-prefixed binary ISO 8583 frame over TCP and parses the response.
    pub async fn exchange_message(
        &self,
        request: &Iso8583Message,
    ) -> Result<Iso8583Message, ConnectorError> {
        let Some(addr) = &self.switch_addr else {
            return Err(ConnectorError::NotConfigured);
        };
        let wire = request
            .to_wire_bytes()
            .map_err(|e| ConnectorError::InvalidResponse(e.to_string()))?;

        let mut stream = tokio::time::timeout(Duration::from_secs(5), TcpStream::connect(addr))
            .await
            .map_err(|_| ConnectorError::Tcp("AfPay switch connect timeout".into()))?
            .map_err(|e| ConnectorError::Tcp(e.to_string()))?;

        stream
            .write_all(&wire)
            .await
            .map_err(|e| ConnectorError::Tcp(e.to_string()))?;
        stream
            .flush()
            .await
            .map_err(|e| ConnectorError::Tcp(e.to_string()))?;

        let mut len_buf = [0u8; 2];
        tokio::time::timeout(Duration::from_secs(5), stream.read_exact(&mut len_buf))
            .await
            .map_err(|_| ConnectorError::Tcp("AfPay switch read timeout".into()))?
            .map_err(|e| ConnectorError::Tcp(e.to_string()))?;

        let payload_len = u16::from_be_bytes(len_buf) as usize;
        if payload_len < 12 || payload_len > 8_192 {
            return Err(ConnectorError::InvalidResponse(format!(
                "Invalid ISO 8583 response frame size {payload_len}"
            )));
        }

        let mut full_frame = vec![0u8; 2 + payload_len];
        full_frame[0] = len_buf[0];
        full_frame[1] = len_buf[1];
        tokio::time::timeout(
            Duration::from_secs(5),
            stream.read_exact(&mut full_frame[2..]),
        )
        .await
        .map_err(|_| ConnectorError::Tcp("AfPay switch payload timeout".into()))?
        .map_err(|e| ConnectorError::Tcp(e.to_string()))?;

        Iso8583Message::from_wire_bytes(&full_frame)
            .map_err(|e| ConnectorError::InvalidResponse(e.to_string()))
    }
}

/// Layer 7: Real ISO 20022 (`pacs.008.001.10`) HTTP/XML Gateway for Da Afghanistan Bank RTGS/ACH.
#[derive(Clone)]
pub struct DabRtgsHttpClient {
    client: reqwest::Client,
    endpoint_url: Option<String>,
    bearer_token: Option<String>,
}

impl DabRtgsHttpClient {
    pub fn from_env() -> Self {
        Self {
            client: build_tls_http_client(),
            endpoint_url: std::env::var("PBANK_DAB_RTGS_URL")
                .ok()
                .filter(|v| !v.trim().is_empty()),
            bearer_token: std::env::var("PBANK_DAB_RTGS_TOKEN")
                .ok()
                .filter(|v| !v.trim().is_empty()),
        }
    }

    pub fn is_configured(&self) -> bool {
        self.endpoint_url.is_some()
    }

    pub async fn submit_pacs008_xml(
        &self,
        xml_payload: &str,
        idempotency_key: &str,
    ) -> Result<String, ConnectorError> {
        let Some(url) = &self.endpoint_url else {
            return Err(ConnectorError::NotConfigured);
        };
        let mut req = self
            .client
            .post(url)
            .header("Content-Type", "application/xml; charset=utf-8")
            .header("X-PBank-BIC", PBANK_DAB_BIC)
            .header("Idempotency-Key", idempotency_key)
            .body(xml_payload.to_string());
        if let Some(tok) = &self.bearer_token {
            req = req.bearer_auth(tok);
        }
        let resp = req
            .send()
            .await
            .map_err(|e| ConnectorError::Http(e.to_string()))?;
        let status = resp.status();
        let text = resp
            .text()
            .await
            .map_err(|e| ConnectorError::InvalidResponse(e.to_string()))?;
        if !status.is_success() {
            return Err(ConnectorError::InvalidResponse(format!(
                "DAB RTGS HTTP {status}: {text}"
            )));
        }
        Ok(text)
    }
}

/// Layer 9: Real FCM Push & Afghan SMS Gateway HTTP Client.
#[derive(Clone)]
pub struct NotificationGatewayHttpClient {
    client: reqwest::Client,
    fcm_project_id: Option<String>,
    fcm_access_token: Option<String>,
    sms_url: Option<String>,
    sms_api_key: Option<String>,
}

impl NotificationGatewayHttpClient {
    pub fn from_env() -> Self {
        Self {
            client: build_tls_http_client(),
            fcm_project_id: std::env::var("PBANK_FCM_PROJECT_ID")
                .ok()
                .filter(|v| !v.trim().is_empty()),
            fcm_access_token: std::env::var("PBANK_FCM_ACCESS_TOKEN")
                .ok()
                .filter(|v| !v.trim().is_empty()),
            sms_url: std::env::var("PBANK_AFGHAN_SMS_URL")
                .ok()
                .filter(|v| !v.trim().is_empty()),
            sms_api_key: std::env::var("PBANK_AFGHAN_SMS_API_KEY")
                .ok()
                .filter(|v| !v.trim().is_empty()),
        }
    }

    pub async fn send_fcm_push(
        &self,
        device_token: &str,
        title: &str,
        body: &str,
    ) -> Result<(), ConnectorError> {
        let (Some(project), Some(token)) = (&self.fcm_project_id, &self.fcm_access_token) else {
            return Err(ConnectorError::NotConfigured);
        };
        let url = format!("https://fcm.googleapis.com/v1/projects/{project}/messages:send");
        let resp = self
            .client
            .post(&url)
            .bearer_auth(token)
            .json(&serde_json::json!({
                "message": {
                    "token": device_token,
                    "notification": { "title": title, "body": body }
                }
            }))
            .send()
            .await
            .map_err(|e| ConnectorError::Http(e.to_string()))?;
        if !resp.status().is_success() {
            return Err(ConnectorError::InvalidResponse(format!(
                "FCM HTTP {}",
                resp.status()
            )));
        }
        Ok(())
    }

    pub async fn send_afghan_sms(&self, msisdn_e164: &str, message: &str) -> Result<(), ConnectorError> {
        let (Some(url), Some(api_key)) = (&self.sms_url, &self.sms_api_key) else {
            return Err(ConnectorError::NotConfigured);
        };
        let resp = self
            .client
            .post(url)
            .bearer_auth(api_key)
            .json(&serde_json::json!({
                "to": msisdn_e164,
                "sender": "PBank",
                "text": message,
            }))
            .send()
            .await
            .map_err(|e| ConnectorError::Http(e.to_string()))?;
        if !resp.status().is_success() {
            return Err(ConnectorError::InvalidResponse(format!(
                "Afghan SMS Gateway HTTP {}",
                resp.status()
            )));
        }
        Ok(())
    }
}

/// Layer 10: Real ClickHouse OLAP HTTP Inserter & OpenTelemetry OTLP Span Exporter.
#[derive(Clone)]
pub struct ObservabilityHttpExporter {
    client: reqwest::Client,
    clickhouse_url: Option<String>,
    clickhouse_user: Option<String>,
    clickhouse_pass: Option<String>,
    otlp_endpoint: Option<String>,
}

#[derive(Debug, Clone, Serialize)]
pub struct ClickHouseLedgerEventRow {
    pub event_id: String,
    pub occurred_at: String,
    pub trace_id: String,
    pub channel: String,
    pub rail_id: String,
    pub sender_tb_id: u128,
    pub recipient_tb_id: u128,
    pub amount_puls: u64,
    pub fee_puls: u64,
    pub currency: String,
    pub kyc_tier: u8,
    pub aml_risk_score: u16,
    pub saga_state: String,
}

impl ObservabilityHttpExporter {
    pub fn from_env() -> Self {
        Self {
            client: build_tls_http_client(),
            clickhouse_url: std::env::var("PBANK_CLICKHOUSE_URL")
                .ok()
                .filter(|v| !v.trim().is_empty())
                .map(|v| v.trim_end_matches('/').to_string()),
            clickhouse_user: std::env::var("PBANK_CLICKHOUSE_USER")
                .ok()
                .filter(|v| !v.trim().is_empty()),
            clickhouse_pass: std::env::var("PBANK_CLICKHOUSE_PASSWORD")
                .ok()
                .filter(|v| !v.trim().is_empty()),
            otlp_endpoint: std::env::var("OTEL_EXPORTER_OTLP_ENDPOINT")
                .ok()
                .filter(|v| !v.trim().is_empty())
                .map(|v| v.trim_end_matches('/').to_string()),
        }
    }

    pub async fn insert_clickhouse_ledger_event(
        &self,
        row: &ClickHouseLedgerEventRow,
    ) -> Result<(), ConnectorError> {
        let Some(base) = &self.clickhouse_url else {
            return Err(ConnectorError::NotConfigured);
        };
        let url = format!(
            "{base}/?query=INSERT+INTO+pbank_olap.ledger_events+FORMAT+JSONEachRow"
        );
        let body = serde_json::to_string(row)
            .map_err(|e| ConnectorError::InvalidResponse(e.to_string()))?;
        let mut req = self.client.post(&url).body(body);
        if let Some(user) = &self.clickhouse_user {
            req = req.basic_auth(user, self.clickhouse_pass.as_deref());
        }
        let resp = req
            .send()
            .await
            .map_err(|e| ConnectorError::Http(e.to_string()))?;
        if !resp.status().is_success() {
            return Err(ConnectorError::InvalidResponse(format!(
                "ClickHouse HTTP {}",
                resp.status()
            )));
        }
        Ok(())
    }

    pub async fn export_otlp_span(
        &self,
        trace_ctx: &W3cTraceContext,
        span_name: &str,
        duration_ms: u64,
    ) -> Result<(), ConnectorError> {
        let Some(endpoint) = &self.otlp_endpoint else {
            return Err(ConnectorError::NotConfigured);
        };
        let end_nanos = Utc::now().timestamp_nanos_opt().unwrap_or(0).max(0) as u64;
        let start_nanos = end_nanos.saturating_sub(duration_ms.saturating_mul(1_000_000));
        let url = format!("{endpoint}/v1/traces");
        let payload = serde_json::json!({
            "resourceSpans": [{
                "resource": {
                    "attributes": [{
                        "key": "service.name",
                        "value": { "stringValue": "pbank-core-backend" }
                    }]
                },
                "scopeSpans": [{
                    "spans": [{
                        "traceId": trace_ctx.trace_id,
                        "spanId": trace_ctx.span_id,
                        "parentSpanId": trace_ctx.parent_span_id,
                        "name": span_name,
                        "kind": 2,
                        "startTimeUnixNano": start_nanos.to_string(),
                        "endTimeUnixNano": end_nanos.to_string()
                    }]
                }]
            }]
        });
        let resp = self
            .client
            .post(&url)
            .json(&payload)
            .send()
            .await
            .map_err(|e| ConnectorError::Http(e.to_string()))?;
        if !resp.status().is_success() {
            return Err(ConnectorError::InvalidResponse(format!(
                "OTLP HTTP {}",
                resp.status()
            )));
        }
        Ok(())
    }
}

/// Unified container holding all live Layer 1–10 outbound connectors.
#[derive(Clone)]
pub struct NetworkConnectors {
    pub openbao_http: OpenBaoHttpClient,
    pub afpay_tcp: Iso8583TcpSwitchClient,
    pub dab_rtgs: DabRtgsHttpClient,
    pub notify_gateways: NotificationGatewayHttpClient,
    pub observability: ObservabilityHttpExporter,
}

impl NetworkConnectors {
    pub fn from_env() -> Self {
        Self {
            openbao_http: OpenBaoHttpClient::from_env(),
            afpay_tcp: Iso8583TcpSwitchClient::from_env(),
            dab_rtgs: DabRtgsHttpClient::from_env(),
            notify_gateways: NotificationGatewayHttpClient::from_env(),
            observability: ObservabilityHttpExporter::from_env(),
        }
    }

    /// Probes live TCP reachability of a TigerBeetle cluster node address.
    pub async fn probe_tigerbeetle_tcp(address: &str) -> bool {
        tokio::time::timeout(Duration::from_millis(600), TcpStream::connect(address))
            .await
            .map(|r| r.is_ok())
            .unwrap_or(false)
    }
}
