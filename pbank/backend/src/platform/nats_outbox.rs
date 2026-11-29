//! NATS JetStream Transactional Outbox Relay Worker.
//!
//! Guarantees At-Least-Once delivery with `Nats-Msg-Id` deduplication:
//! - Polls `outbox_events` via `FOR UPDATE SKIP LOCKED`
//! - Publishes to NATS JetStream with `Nats-Msg-Id = event.id`
//! - Routes permanently failing events (retry >= 7) to Dead-Letter Queue (`pbank.dlq.v1`)

use std::time::Duration;

use async_nats::HeaderMap;
use async_nats::jetstream;
use tokio::sync::watch;

use crate::platform::postgres::PostgresStore;

pub const DLQ_SUBJECT: &str = "pbank.dlq.v1";

pub struct OutboxRelayWorker {
    pg: PostgresStore,
    jetstream: jetstream::Context,
}

impl OutboxRelayWorker {
    pub async fn connect(pg: PostgresStore, nats_url: &str) -> Result<Self, async_nats::ConnectError> {
        let client = async_nats::connect(nats_url).await?;
        let jetstream = jetstream::new(client);
        Ok(Self { pg, jetstream })
    }

    /// Runs continuously until graceful shutdown signal fires.
    pub async fn run_until_shutdown(self, mut shutdown_rx: watch::Receiver<bool>) {
        let mut interval = tokio::time::interval(Duration::from_millis(250));
        loop {
            tokio::select! {
                _ = shutdown_rx.changed() => {
                    if *shutdown_rx.borrow() {
                        tracing::info!("OutboxRelayWorker draining and stopping cleanly");
                        break;
                    }
                }
                _ = interval.tick() => {
                    if let Err(err) = self.relay_single_batch().await {
                        tracing::error!(error = %err, "Outbox relay tick failed");
                    }
                }
            }
        }
    }

    async fn relay_single_batch(&self) -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
        let batch = self.pg.fetch_pending_outbox_batch(64).await?;
        for row in batch {
            let bytes = serde_json::to_vec(&row.payload)?;
            let mut headers = HeaderMap::new();
            headers.insert("Nats-Msg-Id", row.id.to_string().as_str());

            let target_subject = if row.retry_count >= 7 {
                DLQ_SUBJECT
            } else {
                row.topic.as_str()
            };

            match self
                .jetstream
                .publish_with_headers(target_subject.to_string(), headers, bytes.into())
                .await
            {
                Ok(ack_future) => match ack_future.await {
                    Ok(_) => {
                        self.pg.mark_outbox_published(row.id).await?;
                    }
                    Err(err) => {
                        tracing::warn!(event_id = %row.id, error = %err, "NATS JetStream ack failed");
                        self.pg.increment_outbox_retry(row.id).await?;
                    }
                },
                Err(err) => {
                    tracing::warn!(event_id = %row.id, error = %err, "NATS publish failed");
                    self.pg.increment_outbox_retry(row.id).await?;
                }
            }
        }
        Ok(())
    }
}
