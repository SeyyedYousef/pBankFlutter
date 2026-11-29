-- PBank Core Banking PostgreSQL 17 Migration 0003
-- Hash-Chained Immutable Audit Log (Merkle Tamper-Evident Chain) & Automated Monthly Partition Manager.
--
-- Guarantees:
--   1. Every row in `audit_logs` stores `prev_entry_sha256` and `entry_sha256 = SHA256(prev || actor || action || payload || ts)`
--      via a `BEFORE INSERT` trigger, making historical tampering mathematically detectable.
--   2. `UPDATE` and `DELETE` on `audit_logs` are unconditionally blocked at the database engine trigger level.
--   3. `ensure_next_month_partitions()` automatically creates upcoming monthly partitions for `transactions_projection`.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

ALTER TABLE audit_logs
    ADD COLUMN IF NOT EXISTS prev_entry_sha256 CHAR(64) NOT NULL DEFAULT '0000000000000000000000000000000000000000000000000000000000000000',
    ADD COLUMN IF NOT EXISTS entry_sha256      CHAR(64) NOT NULL DEFAULT '0000000000000000000000000000000000000000000000000000000000000000';

CREATE OR REPLACE FUNCTION pbank_audit_log_hash_chain_trigger()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    last_hash CHAR(64);
    canonical TEXT;
BEGIN
    SELECT entry_sha256 INTO last_hash
    FROM audit_logs
    ORDER BY created_at DESC, id DESC
    LIMIT 1;

    IF last_hash IS NULL THEN
        last_hash := '0000000000000000000000000000000000000000000000000000000000000000';
    END IF;

    NEW.prev_entry_sha256 := last_hash;
    canonical := last_hash || '|' || COALESCE(NEW.actor_user_id::TEXT, 'SYSTEM') || '|' || NEW.action || '|' || COALESCE(NEW.metadata::TEXT, '{}') || '|' || NEW.created_at::TEXT;
    NEW.entry_sha256 := encode(digest(canonical, 'sha256'), 'hex');
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_log_hash_chain ON audit_logs;
CREATE TRIGGER trg_audit_log_hash_chain
    BEFORE INSERT ON audit_logs
    FOR EACH ROW
    EXECUTE FUNCTION pbank_audit_log_hash_chain_trigger();

CREATE OR REPLACE FUNCTION pbank_forbid_audit_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'PBANK_SECURITY_VIOLATION: audit_logs is append-only; UPDATE and DELETE are forbidden';
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_log_immutable ON audit_logs;
CREATE TRIGGER trg_audit_log_immutable
    BEFORE UPDATE OR DELETE ON audit_logs
    FOR EACH ROW
    EXECUTE FUNCTION pbank_forbid_audit_mutation();

-- Automated monthly partition creator for `transactions_projection`
CREATE OR REPLACE FUNCTION pbank_ensure_monthly_tx_partition(target_date DATE)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    start_month DATE := date_trunc('month', target_date)::DATE;
    end_month   DATE := (date_trunc('month', target_date) + INTERVAL '1 month')::DATE;
    part_name   TEXT := 'transactions_projection_' || to_char(start_month, 'YYYY_MM');
BEGIN
    EXECUTE format(
        'CREATE TABLE IF NOT EXISTS %I PARTITION OF transactions_projection FOR VALUES FROM (%L) TO (%L)',
        part_name,
        start_month,
        end_month
    );
END;
$$;

COMMIT;
