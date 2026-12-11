//! Valkey 8 Distributed Rate Limiter, AML Velocity Counter, Undo Lock & Online Presence.
//!
//! Uses atomic server-side Lua scripts so rate-limit & Undo-lock checks remain race-free
//! across horizontally scaled Kubernetes pods.

use redis::aio::ConnectionManager;
use redis::{AsyncCommands, Script};
use thiserror::Error;
use uuid::Uuid;

#[derive(Debug, Error)]
pub enum ValkeyError {
    #[error("valkey connection error: {0}")]
    Redis(#[from] redis::RedisError),
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RateLimitDecision {
    pub allowed: bool,
    pub remaining: u32,
    pub retry_after_secs: u64,
}

#[derive(Clone)]
pub struct ValkeyGuard {
    conn: ConnectionManager,
}

/// Atomic sliding-window counter script executed inside Valkey 8.
const RATE_LIMIT_LUA: &str = r#"
local key = KEYS[1]
local limit = tonumber(ARGV[1])
local window_secs = tonumber(ARGV[2])
local current = redis.call('INCR', key)
if current == 1 then
  redis.call('EXPIRE', key, window_secs)
end
local ttl = redis.call('TTL', key)
if current > limit then
  return {0, 0, ttl}
end
return {1, limit - current, ttl}
"#;

impl ValkeyGuard {
    pub async fn connect(valkey_url: &str) -> Result<Self, ValkeyError> {
        let client = redis::Client::open(valkey_url)?;
        let conn = ConnectionManager::new(client).await?;
        Ok(Self { conn })
    }

    /// Enforces atomic distributed rate limit (e.g., 60 req/min per IP, 1 OTP/60s per MSISDN).
    pub async fn check_rate_limit(
        &self,
        bucket_key: &str,
        limit: u32,
        window_secs: u64,
    ) -> Result<RateLimitDecision, ValkeyError> {
        let mut conn = self.conn.clone();
        let script = Script::new(RATE_LIMIT_LUA);
        let result: (i32, u32, i64) = script
            .key(bucket_key)
            .arg(limit)
            .arg(window_secs)
            .invoke_async(&mut conn)
            .await?;

        Ok(RateLimitDecision {
            allowed: result.0 == 1,
            remaining: result.1,
            retry_after_secs: result.2.max(0) as u64,
        })
    }

    /// Acquires an exclusive 12-second distributed lock before executing `VOID_PENDING` or `POST_PENDING`
    /// so an Undo tap at `t = 9.99s` never races with the auto-settlement worker.
    pub async fn acquire_undo_transition_lock(
        &self,
        transfer_id: Uuid,
    ) -> Result<bool, ValkeyError> {
        let mut conn = self.conn.clone();
        let key = format!("pbank:undo_lock:{transfer_id}");
        let acquired: Option<String> = redis::cmd("SET")
            .arg(&key)
            .arg("locked")
            .arg("NX")
            .arg("PX")
            .arg(12_000)
            .query_async(&mut conn)
            .await?;
        Ok(acquired.is_some())
    }

    /// Tracks hourly outbound transfer velocity atomically via Lua for real-time AML/FinTRACA risk scoring.
    pub async fn increment_hourly_transfer_velocity(
        &self,
        user_id: Uuid,
    ) -> Result<u16, ValkeyError> {
        let mut conn = self.conn.clone();
        let key = format!("pbank:aml:vel1h:{user_id}");
        const VELOCITY_LUA: &str = r#"
local count = redis.call('INCR', KEYS[1])
if count == 1 then
  redis.call('EXPIRE', KEYS[1], tonumber(ARGV[1]))
end
return count
"#;
        let script = Script::new(VELOCITY_LUA);
        let count: i64 = script.key(&key).arg(3600_u64).invoke_async(&mut conn).await?;
        Ok(count.clamp(0, i64::from(u16::MAX)) as u16)
    }

    /// Marks user online presence with 45-second heartbeat TTL (powers P2P live presence & `دیده شد`).
    pub async fn heartbeat_online_presence(&self, user_id: Uuid) -> Result<(), ValkeyError> {
        let mut conn = self.conn.clone();
        let key = format!("pbank:presence:{user_id}");
        let _: () = conn.set_ex(&key, "online", 45).await?;
        Ok(())
    }

    pub async fn is_user_online(&self, user_id: Uuid) -> Result<bool, ValkeyError> {
        let mut conn = self.conn.clone();
        let key = format!("pbank:presence:{user_id}");
        let exists: bool = conn.exists(&key).await?;
        Ok(exists)
    }
}
