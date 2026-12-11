-- PBank 2026 Core Banking Hardening Migration (0004)
-- Eliminates double-spending races, outbox double-publish, audit hash-chain forks,
-- TRUNCATE audit bypass, and empty-session RLS cast errors.

-- 1. Wallet projections: optimistic concurrency version + non-negative available balance invariant
ALTER TABLE wallet_projections
    ADD COLUMN IF NOT EXISTS optimistic_version BIGINT NOT NULL DEFAULT 1;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_wallet_pending_le_posted'
    ) THEN
        ALTER TABLE wallet_projections
            ADD CONSTRAINT chk_wallet_pending_le_posted
            CHECK (pending_debits_minor_afn <= posted_balance_minor_afn);
    END IF;
END $$;

-- 2. Transactions projection: enforce sender != recipient at database constraint level
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_tx_no_self_transfer'
    ) THEN
        ALTER TABLE transactions_projection
            ADD CONSTRAINT chk_tx_no_self_transfer
            CHECK (recipient_user_id IS NULL OR sender_user_id <> recipient_user_id);
    END IF;
END $$;

-- 3. Idempotency keys: atomic IN_PROGRESS -> COMPLETED / FAILED state machine scoped per user
ALTER TABLE idempotency_keys
    ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'COMPLETED';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'chk_idempotency_status'
    ) THEN
        ALTER TABLE idempotency_keys
            ADD CONSTRAINT chk_idempotency_status
            CHECK (status IN ('IN_PROGRESS', 'COMPLETED', 'FAILED'));
    END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS uq_idempotency_user_key
    ON idempotency_keys (user_id, idempotency_key);

-- 4. Outbox lease column for multi-pod atomic SKIP LOCKED claiming
ALTER TABLE outbox_events
    ADD COLUMN IF NOT EXISTS claimed_at TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS idx_outbox_unclaimed
    ON outbox_events (created_at ASC)
    WHERE published_at IS NULL;

-- 5. Audit log hash-chain concurrency serialization + TRUNCATE immutability guard
CREATE OR REPLACE FUNCTION pbank_audit_chain_before_insert()
RETURNS TRIGGER AS $$
DECLARE
    v_prev_hash TEXT;
BEGIN
    -- Serialize hash-chain tip reads across concurrent transactions to prevent chain forks
    PERFORM pg_advisory_xact_lock(9712026);

    SELECT current_hash INTO v_prev_hash
    FROM audit_logs
    ORDER BY created_at DESC, id DESC
    LIMIT 1;

    NEW.prev_hash := COALESCE(v_prev_hash, '0000000000000000000000000000000000000000000000000000000000000000');
    NEW.current_hash := encode(
        digest(
            NEW.prev_hash || '|' || NEW.id::TEXT || '|' || COALESCE(NEW.actor_user_id::TEXT, 'SYSTEM') || '|' || NEW.action || '|' || NEW.metadata::TEXT,
            'sha256'
        ),
        'hex'
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION pbank_audit_forbid_truncate()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'audit_logs is append-only immutable per Da Afghanistan Bank retention policy (TRUNCATE forbidden)';
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_audit_logs_no_truncate ON audit_logs;
CREATE TRIGGER trg_audit_logs_no_truncate
    BEFORE TRUNCATE ON audit_logs
    FOR EACH STATEMENT
    EXECUTE FUNCTION pbank_audit_forbid_truncate();

-- 6. Harden RLS policies with safe NULLIF(..., '')::uuid cast and explicit WITH CHECK
DROP POLICY IF EXISTS users_tenant_isolation ON users;
CREATE POLICY users_tenant_isolation ON users
    USING (id = NULLIF(current_setting('app.current_user_id', true), '')::UUID)
    WITH CHECK (id = NULLIF(current_setting('app.current_user_id', true), '')::UUID);

DROP POLICY IF EXISTS devices_tenant_isolation ON user_devices;
CREATE POLICY devices_tenant_isolation ON user_devices
    USING (user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID)
    WITH CHECK (user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID);

DROP POLICY IF EXISTS wallets_tenant_isolation ON wallet_projections;
CREATE POLICY wallets_tenant_isolation ON wallet_projections
    USING (user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID)
    WITH CHECK (user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID);

DROP POLICY IF EXISTS tx_tenant_isolation ON transactions_projection;
CREATE POLICY tx_tenant_isolation ON transactions_projection
    USING (
        sender_user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID
        OR recipient_user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID
    )
    WITH CHECK (
        sender_user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID
    );

DROP POLICY IF EXISTS idempotency_tenant_isolation ON idempotency_keys;
CREATE POLICY idempotency_tenant_isolation ON idempotency_keys
    USING (user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID)
    WITH CHECK (user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID);

DROP POLICY IF EXISTS fintraca_tenant_isolation ON fintraca_str_alerts;
CREATE POLICY fintraca_tenant_isolation ON fintraca_str_alerts
    USING (user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID)
    WITH CHECK (user_id = NULLIF(current_setting('app.current_user_id', true), '')::UUID);
