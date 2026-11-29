-- PBank Core Banking PostgreSQL 17 Migration 0002
-- Adds:
--   1. RFC 9562 UUIDv7 Idempotency Store with SHA-256 request-body conflict detection
--   2. Hardware-Attested Device Bindings (Android StrongBox / iOS Secure Enclave EC P-256 keys)
--   3. Hashed OTP Challenges (zero plaintext OTP storage, brute-force lockout counters)
--   4. DAB FinTRACA AML/CFT Suspicious Transaction Report (STR) Audit Queue

BEGIN;

CREATE TABLE IF NOT EXISTS idempotency_keys (
    idempotency_key     UUID PRIMARY KEY,
    user_id             UUID NOT NULL REFERENCES users(id),
    endpoint_path       TEXT NOT NULL,
    request_sha256_hex  CHAR(64) NOT NULL,
    response_status     SMALLINT NOT NULL,
    response_body_json  JSONB NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at          TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '24 hours')
);

CREATE INDEX IF NOT EXISTS idx_idempotency_expires_at ON idempotency_keys (expires_at);

CREATE TABLE IF NOT EXISTS device_bindings (
    id                      UUID PRIMARY KEY DEFAULT uuidv7(),
    user_id                 UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_fingerprint_hash CHAR(64) NOT NULL,
    platform                TEXT NOT NULL CHECK (platform IN ('ANDROID', 'IOS')),
    hardware_backing        TEXT NOT NULL CHECK (hardware_backing IN ('STRONGBOX', 'TEE', 'SECURE_ENCLAVE')),
    ec_p256_public_key_pem  TEXT NOT NULL,
    attestation_provider    TEXT NOT NULL CHECK (attestation_provider IN ('PLAY_INTEGRITY', 'APP_ATTEST')),
    attestation_verified_at TIMESTAMPTZ NOT NULL,
    revoked_at              TIMESTAMPTZ,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, device_fingerprint_hash)
);

CREATE TABLE IF NOT EXISTS otp_challenges (
    id                  UUID PRIMARY KEY DEFAULT uuidv7(),
    msisdn_e164         TEXT NOT NULL,
    purpose             TEXT NOT NULL CHECK (purpose IN ('LOGIN', 'DEVICE_BIND', 'HIGH_VALUE_TX', 'PIN_RESET')),
    otp_hmac_sha256     CHAR(64) NOT NULL,
    attempts            SMALLINT NOT NULL DEFAULT 0 CHECK (attempts <= 5),
    locked_until        TIMESTAMPTZ,
    consumed_at         TIMESTAMPTZ,
    expires_at          TIMESTAMPTZ NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_otp_msisdn_created ON otp_challenges (msisdn_e164, created_at DESC);

CREATE TABLE IF NOT EXISTS fintraca_str_alerts (
    id                  UUID PRIMARY KEY DEFAULT uuidv7(),
    user_id             UUID NOT NULL REFERENCES users(id),
    transfer_id         UUID,
    risk_score          SMALLINT NOT NULL CHECK (risk_score BETWEEN 0 AND 100),
    rule_codes          TEXT[] NOT NULL,
    amount_afn          BIGINT NOT NULL,
    status              TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'ESCALATED_FINTRACA', 'CLEARED', 'FROZEN')),
    compliance_notes    TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    resolved_at         TIMESTAMPTZ
);

-- Enforce strict Row-Level Security (RLS) on newly added tenant tables
ALTER TABLE idempotency_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE idempotency_keys FORCE ROW LEVEL SECURITY;
CREATE POLICY idempotency_owner_isolation ON idempotency_keys
    USING (user_id = current_setting('app.current_user_id', true)::UUID);

ALTER TABLE device_bindings ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_bindings FORCE ROW LEVEL SECURITY;
CREATE POLICY device_bindings_owner_isolation ON device_bindings
    USING (user_id = current_setting('app.current_user_id', true)::UUID);

COMMIT;
