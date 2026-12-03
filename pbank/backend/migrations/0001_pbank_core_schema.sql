-- ============================================================================
-- PBANK PRODUCTION POSTGRESQL 17+ SCHEMA (Nov 2026)
-- Paired with TigerBeetle Double-Entry Financial Accounting Ledger.
-- Features: UUIDv7 primary keys, Row-Level Security (FORCE RLS / NOBYPASSRLS),
-- AES-256-GCM KMS envelope-encrypted PII, Monthly Partitioning, Immutable Audit
-- Logs, Idempotency Store, and Transactional Outbox.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- RFC 9562 Time-Ordered UUIDv7 Generator (optimal B-Tree index locality)
CREATE OR REPLACE FUNCTION uuidv7() RETURNS uuid AS $$
DECLARE
  unix_ts_ms bytea;
  uuid_bytes bytea;
BEGIN
  unix_ts_ms = substring(int8send(floor(extract(epoch from clock_timestamp()) * 1000)::bigint) from 3);
  uuid_bytes = unix_ts_ms || gen_random_bytes(10);
  uuid_bytes = set_byte(uuid_bytes, 6, (b'0111' || get_byte(uuid_bytes, 6)::bit(4))::bit(8)::int);
  uuid_bytes = set_byte(uuid_bytes, 8, (b'10' || get_byte(uuid_bytes, 8)::bit(6))::bit(8)::int);
  RETURN encode(uuid_bytes, 'hex')::uuid;
END;
$$ LANGUAGE plpgsql VOLATILE;

-- 1. USERS & IDENTITY (KMS AES-256-GCM envelope-encrypted sensitive PII fields)
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT uuidv7(),
  phone_hash BYTEA NOT NULL UNIQUE,               -- Blind index HMAC-SHA256 for lookup
  phone_encrypted BYTEA NOT NULL,                 -- AES-256-GCM envelope-encrypted +93...
  username VARCHAR(32) NOT NULL UNIQUE,
  full_name_dari VARCHAR(120) NOT NULL,
  tazkira_number_encrypted BYTEA,                 -- Encrypted Afghan e-Tazkira ID
  birth_date_solar_hijri VARCHAR(32),             -- e.g. '۲۴ ثور ۱۳۷۶'
  iban VARCHAR(34) NOT NULL UNIQUE,               -- AF48...
  tigerbeetle_account_id NUMERIC(39, 0) NOT NULL UNIQUE, -- 128-bit TB Account ID
  kyc_tier SMALLINT NOT NULL DEFAULT 1 CHECK (kyc_tier BETWEEN 1 AND 3),
  kyc_status VARCHAR(24) NOT NULL DEFAULT 'unverified',
  password_argon2id TEXT NOT NULL,
  two_fa_secret_encrypted BYTEA,
  two_fa_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  recovery_email_encrypted BYTEA,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. HARDWARE DEVICE ATTESTATION & PASSKEYS (FIDO2 / StrongBox / Secure Enclave)
CREATE TABLE user_devices (
  id UUID PRIMARY KEY DEFAULT uuidv7(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  platform VARCHAR(16) NOT NULL CHECK (platform IN ('android', 'ios')),
  device_name VARCHAR(96) NOT NULL,
  ec256_public_key_pem TEXT NOT NULL,
  attestation_verified BOOLEAN NOT NULL DEFAULT FALSE,
  passkey_credential_id TEXT UNIQUE,
  last_active_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  revoked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. WALLET PROJECTION (Synchronized atomically with TigerBeetle Ledger)
CREATE TABLE wallet_projections (
  user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  tigerbeetle_account_id NUMERIC(39, 0) NOT NULL UNIQUE,
  posted_balance_minor_afn BIGINT NOT NULL DEFAULT 0 CHECK (posted_balance_minor_afn >= 0),
  pending_debits_minor_afn BIGINT NOT NULL DEFAULT 0 CHECK (pending_debits_minor_afn >= 0),
  monthly_spent_minor_afn BIGINT NOT NULL DEFAULT 0 CHECK (monthly_spent_minor_afn >= 0),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. TRANSACTIONS PROJECTION (Monthly Range Partitioned for Multi-Billion Row Scale)
CREATE TABLE transactions_projection (
  id UUID NOT NULL DEFAULT uuidv7(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  idempotency_key UUID NOT NULL,
  tigerbeetle_transfer_id NUMERIC(39, 0) NOT NULL,
  reference_id VARCHAR(32) NOT NULL,
  sender_user_id UUID REFERENCES users(id),
  recipient_user_id UUID REFERENCES users(id),
  tx_type VARCHAR(32) NOT NULL DEFAULT 'p2p_transfer', -- 'p2p_transfer' | 'mobile_topup' | 'breshna_bill' | 'reward_payout'
  amount_minor_afn BIGINT NOT NULL CHECK (amount_minor_afn > 0),
  fee_minor_afn BIGINT NOT NULL DEFAULT 0 CHECK (fee_minor_afn >= 0),
  memo TEXT NOT NULL DEFAULT '',
  sharia_contract VARCHAR(24) NOT NULL DEFAULT 'Wakalah', -- 'Qard' | 'Wakalah' | 'Hibah'
  status VARCHAR(24) NOT NULL CHECK (status IN ('pending_undo', 'completed', 'voided', 'failed')),
  undo_expires_at TIMESTAMPTZ,
  read_by_recipient_at TIMESTAMPTZ,
  aml_risk_score SMALLINT NOT NULL DEFAULT 0 CHECK (aml_risk_score BETWEEN 0 AND 100),
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  PRIMARY KEY (id, created_at)
) PARTITION BY RANGE (created_at);

CREATE TABLE transactions_projection_2026_11 PARTITION OF transactions_projection
  FOR VALUES FROM ('2026-11-01 00:00:00+00') TO ('2026-12-01 00:00:00+00');

CREATE TABLE transactions_projection_2026_12 PARTITION OF transactions_projection
  FOR VALUES FROM ('2026-12-01 00:00:00+00') TO ('2027-01-01 00:00:00+00');

CREATE INDEX idx_tx_sender_created ON transactions_projection (sender_user_id, created_at DESC);
CREATE INDEX idx_tx_recipient_created ON transactions_projection (recipient_user_id, created_at DESC);
CREATE UNIQUE INDEX idx_tx_idempotency ON transactions_projection (idempotency_key, created_at);

-- 5. 8-STAGE FORENSIC KYC SUBMISSIONS (e-Tazkira & Passport)
CREATE TABLE kyc_submissions (
  id UUID PRIMARY KEY DEFAULT uuidv7(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  document_type VARCHAR(16) NOT NULL CHECK (document_type IN ('e_tazkira', 'passport')),
  current_stage VARCHAR(32) NOT NULL,
  rejected_stage VARCHAR(32),
  rejection_reason_dari TEXT,
  front_s3_key TEXT,
  front_sha256 CHAR(64),
  back_s3_key TEXT,
  back_sha256 CHAR(64),
  selfie_s3_key TEXT,
  selfie_sha256 CHAR(64),
  forensics_report JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. AFPAY 9704 BIN WHITE CARD (Physical Card Linking & Limits)
CREATE TABLE white_cards (
  id UUID PRIMARY KEY DEFAULT uuidv7(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  serial_hash BYTEA NOT NULL UNIQUE,
  pan_encrypted BYTEA NOT NULL,             -- 9704 XXXX XXXX XXXX
  pan_last4 CHAR(4) NOT NULL,
  factory_color VARCHAR(16) NOT NULL CHECK (factory_color IN ('obsidian', 'pistachio', 'platinum')),
  pin_hsm_block BYTEA,
  is_frozen BOOLEAN NOT NULL DEFAULT FALSE,
  daily_pos_limit_minor_afn BIGINT NOT NULL DEFAULT 10000000,
  daily_atm_limit_minor_afn BIGINT NOT NULL DEFAULT 5000000,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. DABS BRESHNA SAVED METERS
CREATE TABLE breshna_meters (
  id UUID PRIMARY KEY DEFAULT uuidv7(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  label_dari VARCHAR(64) NOT NULL,
  subscription_no VARCHAR(32) NOT NULL,
  meter_no VARCHAR(32) NOT NULL,
  auto_monthly_fetch BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, subscription_no)
);

-- 8. PI-CYCLE REWARDS & WHITE-HAT STREAK SHIELD (164 AFN Season 1 Cap)
CREATE TABLE rewards_profiles (
  user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  season_id SMALLINT NOT NULL DEFAULT 1,
  pioneer_points INTEGER NOT NULL DEFAULT 0 CHECK (pioneer_points >= 0),
  total_earned_minor_afn BIGINT NOT NULL DEFAULT 0 CHECK (total_earned_minor_afn <= 16400),
  streak_days SMALLINT NOT NULL DEFAULT 0 CHECK (streak_days BETWEEN 0 AND 7),
  streak_shield_charges SMALLINT NOT NULL DEFAULT 1,
  last_pulse_date DATE,
  claimed_mission_ids TEXT[] NOT NULL DEFAULT '{}',
  quest_milestone_claimed BOOLEAN NOT NULL DEFAULT FALSE,
  referral_milestone_claimed BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 9. PBANK PREMIUM SUBSCRIPTIONS (9 Capabilities + 2026 Behavioral Decoy Pricing)
CREATE TABLE premium_subscriptions (
  user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  plan_id VARCHAR(32) NOT NULL CHECK (plan_id IN ('monthly', 'quarterly_decoy', 'semiannual_hero', 'annual')),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  expires_at TIMESTAMPTZ NOT NULL,
  aura_color_id VARCHAR(24) NOT NULL DEFAULT 'pistachio_gold',
  stealth_ghost_mode BOOLEAN NOT NULL DEFAULT FALSE,
  read_receipts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  hide_phone_in_receipts BOOLEAN NOT NULL DEFAULT FALSE,
  golden_receipt_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  dari_voice_alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  custom_app_icon VARCHAR(32) NOT NULL DEFAULT 'classic_platinum',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. TRANSACTIONAL OUTBOX (Zero Lost Events to NATS JetStream)
CREATE TABLE outbox_events (
  id UUID PRIMARY KEY DEFAULT uuidv7(),
  aggregate_type VARCHAR(48) NOT NULL DEFAULT 'transfer',
  aggregate_id UUID NOT NULL,
  event_type VARCHAR(64) NOT NULL DEFAULT 'domain_event',
  topic VARCHAR(96) NOT NULL,
  payload JSONB NOT NULL,
  retry_count INTEGER NOT NULL DEFAULT 0 CHECK (retry_count >= 0),
  published_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_outbox_unpublished ON outbox_events (created_at) WHERE published_at IS NULL;

-- 11. APPEND-ONLY SECURITY & REGULATORY AUDIT LOGS (Hash-Chained in Migration 0003)
CREATE TABLE audit_logs (
  id UUID PRIMARY KEY DEFAULT uuidv7(),
  actor_user_id UUID REFERENCES users(id),
  action VARCHAR(96) NOT NULL,
  ip_address INET,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_audit_logs_created ON audit_logs (created_at DESC, id DESC);

-- 12. ROW-LEVEL SECURITY (RLS) ENFORCEMENT (FORCE RLS FOR NOBYPASSRLS RUNTIME ROLE)
ALTER TABLE wallet_projections ENABLE ROW LEVEL SECURITY;
ALTER TABLE wallet_projections FORCE ROW LEVEL SECURITY;
ALTER TABLE transactions_projection ENABLE ROW LEVEL SECURITY;
ALTER TABLE transactions_projection FORCE ROW LEVEL SECURITY;
ALTER TABLE kyc_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE kyc_submissions FORCE ROW LEVEL SECURITY;
ALTER TABLE white_cards ENABLE ROW LEVEL SECURITY;
ALTER TABLE white_cards FORCE ROW LEVEL SECURITY;
ALTER TABLE breshna_meters ENABLE ROW LEVEL SECURITY;
ALTER TABLE breshna_meters FORCE ROW LEVEL SECURITY;
ALTER TABLE rewards_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE rewards_profiles FORCE ROW LEVEL SECURITY;
ALTER TABLE premium_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE premium_subscriptions FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_wallets ON wallet_projections
  USING (user_id = current_setting('app.current_user_id', true)::uuid);
CREATE POLICY tenant_isolation_transactions ON transactions_projection
  USING (
    sender_user_id = current_setting('app.current_user_id', true)::uuid
    OR recipient_user_id = current_setting('app.current_user_id', true)::uuid
  );
CREATE POLICY tenant_isolation_kyc ON kyc_submissions
  USING (user_id = current_setting('app.current_user_id', true)::uuid);
CREATE POLICY tenant_isolation_cards ON white_cards
  USING (user_id = current_setting('app.current_user_id', true)::uuid);
CREATE POLICY tenant_isolation_meters ON breshna_meters
  USING (user_id = current_setting('app.current_user_id', true)::uuid);
CREATE POLICY tenant_isolation_rewards ON rewards_profiles
  USING (user_id = current_setting('app.current_user_id', true)::uuid);
CREATE POLICY tenant_isolation_premium ON premium_subscriptions
  USING (user_id = current_setting('app.current_user_id', true)::uuid);
