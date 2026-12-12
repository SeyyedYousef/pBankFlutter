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

    /// Layer 2: Distributed single-use FAPI 2.0 DPoP `jti` claim (`SET NX EX`) across all pods.
    pub async fn claim_dpop_jti_once(
        &self,
        jti: &str,
        ttl_secs: u64,
    ) -> Result<bool, ValkeyError> {
        let mut conn = self.conn.clone();
        let key = format!("pbank:fapi:dpop:jti:{jti}");
        let acquired: Option<String> = redis::cmd("SET")
            .arg(&key)
            .arg("1")
            .arg("NX")
            .arg("EX")
            .arg(ttl_secs.max(30))
            .query_async(&mut conn)
            .await?;
        Ok(acquired.is_some())
    }

    /// Layer 8: Distributed CrowdSec-style WAF strike & 15-minute IP quarantine across all pods.
    pub async fn check_or_strike_waf_ip(
        &self,
        client_ip: &str,
        record_strike: bool,
    ) -> Result<bool, ValkeyError> {
        let mut conn = self.conn.clone();
        let ban_key = format!("pbank:waf:ban:{client_ip}");
        let strike_key = format!("pbank:waf:strikes:{client_ip}");
        const WAF_LUA: &str = r#"
local ban_key = KEYS[1]
local strike_key = KEYS[2]
local record = tonumber(ARGV[1])
if redis.call('EXISTS', ban_key) == 1 then
  return 1
end
if record == 1 then
  local strikes = redis.call('INCR', strike_key)
  if strikes == 1 then
    redis.call('EXPIRE', strike_key, 900)
  end
  if strikes >= 3 then
    redis.call('SET', ban_key, '1', 'EX', 900)
    return 1
  end
end
return 0
"#;
        let script = Script::new(WAF_LUA);
        let is_banned: i32 = script
            .key(&ban_key)
            .key(&strike_key)
            .arg(if record_strike { 1 } else { 0 })
            .invoke_async(&mut conn)
            .await?;
        Ok(is_banned == 1)
    }

    /// Layer 4: Distributed Marble real-time sliding-window velocity check (60s burst + 1h fan-out + 24h AFN sum).
    pub async fn record_distributed_velocity(
        &self,
        sender_tb_id: u128,
        recipient_tb_id: u128,
        amount_afn: u64,
        now_unix: i64,
    ) -> Result<(u64, u64, u64), ValkeyError> {
        let mut conn = self.conn.clone();
        let burst_key = format!("pbank:marble:burst60s:{sender_tb_id}");
        let fanout_key = format!("pbank:marble:fanout1h:{sender_tb_id}");
        let vol24h_key = format!("pbank:marble:vol24h:{sender_tb_id}");
        let member = format!("{now_unix}:{recipient_tb_id}:{amount_afn}");

        const MARBLE_LUA: &str = r#"
local burst_key = KEYS[1]
local fanout_key = KEYS[2]
local vol24h_key = KEYS[3]
local now_ts = tonumber(ARGV[1])
local member = ARGV[2]
local recipient = ARGV[3]
local amount = tonumber(ARGV[4])

redis.call('ZREMRANGEBYSCORE', burst_key, '-inf', now_ts - 60)
redis.call('ZADD', burst_key, now_ts, member)
redis.call('EXPIRE', burst_key, 120)
local burst_count = redis.call('ZCARD', burst_key)

redis.call('SADD', fanout_key, recipient)
if redis.call('TTL', fanout_key) < 0 then
  redis.call('EXPIRE', fanout_key, 3600)
end
local fanout_count = redis.call('SCARD', fanout_key)

local vol24h = redis.call('INCRBY', vol24h_key, amount)
if redis.call('TTL', vol24h_key) < 0 then
  redis.call('EXPIRE', vol24h_key, 86400)
end

return {burst_count, fanout_count, vol24h}
"#;
        let script = Script::new(MARBLE_LUA);
        let (burst_60s, fanout_1h, vol_24h): (u64, u64, u64) = script
            .key(&burst_key)
            .key(&fanout_key)
            .key(&vol24h_key)
            .arg(now_unix)
            .arg(&member)
            .arg(recipient_tb_id.to_string())
            .arg(amount_afn)
            .invoke_async(&mut conn)
            .await?;
        Ok((burst_60s, fanout_1h, vol_24h))
    }
}
