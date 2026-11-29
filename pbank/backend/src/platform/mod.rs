//! Infrastructure platform adapters (TigerBeetle, PostgreSQL 17, Valkey 8, NATS JetStream, MinIO KMS Vault, Hardware Auth, Device Crypto/KMS, OpenMetrics Telemetry).

pub mod auth_middleware;
pub mod device_crypto;
pub mod minio_storage;
pub mod nats_outbox;
pub mod postgres;
pub mod telemetry;
pub mod tigerbeetle;
pub mod valkey;
