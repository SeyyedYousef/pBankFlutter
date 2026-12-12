//! Infrastructure platform adapters across all 11 Neobank Production Layers:
//! - Layer 1: TigerBeetle 2PC Ledger & PostgreSQL 17
//! - Layer 2: Hardware Auth Middleware, FAPI 2.0 DPoP (RFC 9449) & Back-Office RBAC (`fapi_iam`)
//! - Layer 3: OpenSanctions / Watchman Fuzzy Screening & Ballerine Case Management (`aml_watchman`)
//! - Layer 4: GoRules/ZEN Decision Tables, Marble Velocity & OPA Policy Engine (`rules_engine`)
//! - Layer 5: Temporal/Restate-Grade Durable Saga Orchestrator (`saga_orchestrator`)
//! - Layer 6: Valkey 8 & NATS JetStream Transactional Outbox CDC (`valkey`, `nats_outbox`)
//! - Layer 7: Binary ISO 8583, ISO 20022 (`pacs.008`/`camt.054`) & Hyperswitch Router (`payment_rails`)
//! - Layer 8: OpenBao Transit KMS Rotation, Device ECDSA P-256 & Edge WAF (`kms_openbao`, `device_crypto`)
//! - Layer 9: Novu Multi-Channel Notifications & Chatwoot Support Desk (`notifications_support`)
//! - Layer 10: OpenTelemetry W3C `traceparent` & Prometheus OpenMetrics (`telemetry`)

pub mod aml_watchman;
pub mod auth_middleware;
pub mod device_crypto;
pub mod fapi_iam;
pub mod kms_openbao;
pub mod minio_storage;
pub mod nats_outbox;
pub mod network_connectors;
pub mod notifications_support;
pub mod otp_valkey_store;
pub mod payment_rails;
pub mod pii_redactor;
pub mod postgres;
pub mod rules_engine;
pub mod saga_orchestrator;
pub mod telemetry;
pub mod tigerbeetle;
pub mod valkey;
