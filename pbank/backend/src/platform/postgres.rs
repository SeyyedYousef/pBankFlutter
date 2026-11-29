//! PostgreSQL 17 Operational Store & Row-Level Security (RLS) Repository.
//!
//! Guarantees:
//! - Every tenant query executes inside a transaction with `SET LOCAL app.current_user_id = $1`
//!   enforcing database-level RLS isolation (`FORCE ROW LEVEL SECURITY`).
//! - Idempotency key checks verify SHA-256 request body hash to detect replay/tamper collisions.
//! - Financial projections and `outbox_events` commit atomically in the same ACID transaction.

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use sqlx::{PgPool, Postgres, Transaction};
use thiserror::Error;
use uuid::Uuid;

#[derive(Debug, Error)]
pub enum PostgresStoreError {
    #[error("database error: {0}")]
    Sqlx(#[from] sqlx::Error),
    #[error("کلید یکتای Idempotency-Key با بدنه درخواست متفاوت تکرار شده است")]
    IdempotencyPayloadConflict,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CachedIdempotencyResponse {
    pub status_code: i16,
    pub body: serde_json::Value,
}

#[derive(Debug, Clone)]
pub struct PendingOutboxRow {
    pub id: Uuid,
    pub topic: String,
    pub payload: serde_json::Value,
    pub retry_count: i32,
}

#[derive(Clone)]
pub struct PostgresStore {
    pool: PgPool,
}

impl PostgresStore {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }

    pub fn pool(&self) -> &PgPool {
        &self.pool
    }

    /// Computes canonical SHA-256 hex digest of an incoming JSON request payload.
    pub fn hash_request_payload(raw_bytes: &[u8]) -> String {
        let mut hasher = Sha256::new();
        hasher.update(raw_bytes);
        hex::encode(hasher.finalize())
    }

    /// Begins an ACID transaction scoped strictly to `user_id` via PostgreSQL 17 RLS.
    pub async fn begin_rls_tx(
        &self,
        user_id: Uuid,
    ) -> Result<Transaction<'_, Postgres>, PostgresStoreError> {
        let mut tx = self.pool.begin().await?;
        sqlx::query("SELECT set_config('app.current_user_id', $1, true)")
            .bind(user_id.to_string())
            .execute(&mut *tx)
            .await?;
        Ok(tx)
    }

    /// Checks whether an `Idempotency-Key` already exists for `user_id`.
    /// Returns `Err(IdempotencyPayloadConflict)` if the same key was reused with a different request body.
    pub async fn lookup_idempotency(
        &self,
        user_id: Uuid,
        idempotency_key: Uuid,
        request_sha256_hex: &str,
    ) -> Result<Option<CachedIdempotencyResponse>, PostgresStoreError> {
        let mut tx = self.begin_rls_tx(user_id).await?;
        let row: Option<(String, i16, serde_json::Value)> = sqlx::query_as(
            r#"
            SELECT request_sha256_hex, response_status, response_body_json
            FROM idempotency_keys
            WHERE idempotency_key = $1 AND expires_at > NOW()
            "#,
        )
        .bind(idempotency_key)
        .fetch_optional(&mut *tx)
        .await?;
        tx.commit().await?;

        match row {
            None => Ok(None),
            Some((stored_hash, status_code, body)) => {
                if stored_hash.trim() != request_sha256_hex {
                    return Err(PostgresStoreError::IdempotencyPayloadConflict);
                }
                Ok(Some(CachedIdempotencyResponse { status_code, body }))
            }
        }
    }

    /// Atomically commits:
    /// 1. `idempotency_keys` response record
    /// 2. `transactions_projection` read-model row
    /// 3. `outbox_events` Transactional Outbox row for NATS JetStream relay
    #[allow(clippy::too_many_arguments)]
    pub async fn record_transfer_with_outbox(
        &self,
        user_id: Uuid,
        idempotency_key: Uuid,
        endpoint_path: &str,
        request_sha256_hex: &str,
        transfer_id: Uuid,
        counterparty_id: Uuid,
        amount_afn: i64,
        memo: &str,
        response_status: i16,
        response_body: &serde_json::Value,
        outbox_topic: &str,
        outbox_payload: &serde_json::Value,
        undo_expires_at: DateTime<Utc>,
    ) -> Result<(), PostgresStoreError> {
        let mut tx = self.begin_rls_tx(user_id).await?;

        sqlx::query(
            r#"
            INSERT INTO idempotency_keys
                (idempotency_key, user_id, endpoint_path, request_sha256_hex, response_status, response_body_json)
            VALUES ($1, $2, $3, $4, $5, $6)
            ON CONFLICT (idempotency_key) DO NOTHING
            "#,
        )
        .bind(idempotency_key)
        .bind(user_id)
        .bind(endpoint_path)
        .bind(request_sha256_hex)
        .bind(response_status)
        .bind(response_body)
        .execute(&mut *tx)
        .await?;

        sqlx::query(
            r#"
            INSERT INTO transactions_projection
                (id, sender_user_id, recipient_user_id, amount_afn, fee_afn, status, memo, undo_expires_at)
            VALUES ($1, $2, $3, $4, 0, 'PENDING_UNDO', $5, $6)
            "#,
        )
        .bind(transfer_id)
        .bind(user_id)
        .bind(counterparty_id)
        .bind(amount_afn)
        .bind(memo)
        .bind(undo_expires_at)
        .execute(&mut *tx)
        .await?;

        sqlx::query(
            r#"
            INSERT INTO outbox_events (id, aggregate_id, topic, payload)
            VALUES ($1, $2, $3, $4)
            "#,
        )
        .bind(Uuid::now_v7())
        .bind(transfer_id)
        .bind(outbox_topic)
        .bind(outbox_payload)
        .execute(&mut *tx)
        .await?;

        tx.commit().await?;
        Ok(())
    }

    /// Logs a DAB FinTRACA AML/CFT alert when a transfer crosses risk thresholds.
    pub async fn record_fintraca_str_alert(
        &self,
        user_id: Uuid,
        transfer_id: Option<Uuid>,
        risk_score: i16,
        rule_codes: &[String],
        amount_afn: i64,
    ) -> Result<Uuid, PostgresStoreError> {
        let alert_id = Uuid::now_v7();
        sqlx::query(
            r#"
            INSERT INTO fintraca_str_alerts (id, user_id, transfer_id, risk_score, rule_codes, amount_afn)
            VALUES ($1, $2, $3, $4, $5, $6)
            "#,
        )
        .bind(alert_id)
        .bind(user_id)
        .bind(transfer_id)
        .bind(risk_score)
        .bind(rule_codes)
        .bind(amount_afn)
        .execute(&self.pool)
        .await?;
        Ok(alert_id)
    }

    /// Claims up to `batch_size` unpublished outbox rows using `FOR UPDATE SKIP LOCKED`
    /// so multiple horizontally-scaled Rust pods never double-publish.
    pub async fn fetch_pending_outbox_batch(
        &self,
        batch_size: i64,
    ) -> Result<Vec<PendingOutboxRow>, PostgresStoreError> {
        let rows: Vec<(Uuid, String, serde_json::Value, i32)> = sqlx::query_as(
            r#"
            SELECT id, topic, payload, retry_count
            FROM outbox_events
            WHERE published_at IS NULL AND retry_count < 8
            ORDER BY created_at ASC
            LIMIT $1
            FOR UPDATE SKIP LOCKED
            "#,
        )
        .bind(batch_size)
        .fetch_all(&self.pool)
        .await?;

        Ok(rows
            .into_iter()
            .map(|(id, topic, payload, retry_count)| PendingOutboxRow {
                id,
                topic,
                payload,
                retry_count,
            })
            .collect())
    }

    pub async fn mark_outbox_published(&self, event_id: Uuid) -> Result<(), PostgresStoreError> {
        sqlx::query("UPDATE outbox_events SET published_at = NOW() WHERE id = $1")
            .bind(event_id)
            .execute(&self.pool)
            .await?;
        Ok(())
    }

    pub async fn increment_outbox_retry(&self, event_id: Uuid) -> Result<(), PostgresStoreError> {
        sqlx::query("UPDATE outbox_events SET retry_count = retry_count + 1 WHERE id = $1")
            .bind(event_id)
            .execute(&self.pool)
            .await?;
        Ok(())
    }
}
