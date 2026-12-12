-- Migration 0006: 11-Layer Production Neobank Tables & Debezium CDC Publication
-- Covers:
--   Layer 3 (Ballerine KYC/AML Case Management + Maker-Checker)
--   Layer 4 (GoRules/ZEN Hot-Reloadable Versioned Decision Tables)
--   Layer 5 (Temporal/Restate Durable Saga Step Journal)
--   Layer 6 (Debezium Logical Replication Publication for ClickHouse/NATS CDC)
--   Layer 9 (Novu Multi-Channel Notification Log & Chatwoot Support Desk)
--   Layer 11 (Immutable Back-Office Admin Audit Log)

CREATE TABLE IF NOT EXISTS kyc_review_cases (
    case_id             UUID PRIMARY KEY,
    user_id             UUID NOT NULL,
    customer_name_enc   TEXT NOT NULL,
    document_ref_masked VARCHAR(64) NOT NULL,
    requested_tier      SMALLINT NOT NULL CHECK (requested_tier BETWEEN 1 AND 3),
    sanctions_score     DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    status              VARCHAR(32) NOT NULL,
    maker_admin_id      UUID,
    checker_admin_id    UUID,
    sla_due_at          TIMESTAMPTZ NOT NULL,
    history_json        JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_maker_checker_distinct CHECK (
        maker_admin_id IS NULL OR checker_admin_id IS NULL OR maker_admin_id <> checker_admin_id
    )
);
CREATE INDEX IF NOT EXISTS idx_kyc_review_cases_status_sla
    ON kyc_review_cases (status, sla_due_at);

CREATE TABLE IF NOT EXISTS decision_table_versions (
    version             BIGINT PRIMARY KEY,
    updated_by          VARCHAR(128) NOT NULL,
    rules_json          JSONB NOT NULL,
    checksum_sha256     CHAR(64) NOT NULL,
    activated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS durable_sagas (
    saga_id                 UUID PRIMARY KEY,
    kind                    VARCHAR(40) NOT NULL,
    idempotency_key         VARCHAR(128) NOT NULL UNIQUE,
    owner_tb_account_id     NUMERIC(39, 0) NOT NULL,
    amount_afn              BIGINT NOT NULL CHECK (amount_afn > 0),
    rail_name               VARCHAR(64) NOT NULL,
    state                   VARCHAR(40) NOT NULL,
    ledger_transfer_id      UUID,
    compensation_transfer_id UUID,
    lease_expires_at        TIMESTAMPTZ NOT NULL,
    steps_json              JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_durable_sagas_recovery
    ON durable_sagas (state, lease_expires_at)
    WHERE state IN ('started', 'ledger_debit_reserved', 'external_rail_dispatched', 'compensating');

CREATE TABLE IF NOT EXISTS notification_deliveries (
    notification_id     UUID PRIMARY KEY,
    dedupe_key          VARCHAR(128) NOT NULL UNIQUE,
    user_id             UUID NOT NULL,
    template            VARCHAR(64) NOT NULL,
    priority            VARCHAR(32) NOT NULL,
    delivered_channel   VARCHAR(32) NOT NULL,
    attempted_channels  JSONB NOT NULL,
    title_dari          TEXT NOT NULL,
    body_dari           TEXT NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_notification_deliveries_user
    ON notification_deliveries (user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS support_tickets (
    ticket_id           UUID PRIMARY KEY,
    user_id             UUID NOT NULL,
    tb_account_id       NUMERIC(39, 0) NOT NULL,
    category            VARCHAR(40) NOT NULL,
    subject             VARCHAR(160) NOT NULL,
    linked_transfer_id  UUID,
    status              VARCHAR(32) NOT NULL,
    messages_json       JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_support_tickets_user_status
    ON support_tickets (user_id, status, updated_at DESC);

CREATE TABLE IF NOT EXISTS admin_backoffice_audit_log (
    audit_id            UUID PRIMARY KEY,
    admin_id            UUID NOT NULL,
    admin_email         VARCHAR(128) NOT NULL,
    admin_role          VARCHAR(32) NOT NULL,
    action              VARCHAR(64) NOT NULL,
    target_resource     VARCHAR(128) NOT NULL,
    reason              TEXT NOT NULL,
    payload_sha256      CHAR(64) NOT NULL,
    prev_audit_hash     CHAR(64) NOT NULL,
    entry_hash          CHAR(64) NOT NULL,
    trace_id            VARCHAR(64),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Enforce strict WORM append-only immutability on Back-Office audit trail
CREATE OR REPLACE FUNCTION pbank_prevent_admin_audit_mutation()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'admin_backoffice_audit_log is strictly append-only (DAB compliance)';
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_admin_audit_immutable ON admin_backoffice_audit_log;
CREATE TRIGGER trg_admin_audit_immutable
    BEFORE UPDATE OR DELETE ON admin_backoffice_audit_log
    FOR EACH ROW EXECUTE FUNCTION pbank_prevent_admin_audit_mutation();

-- Debezium-compatible Logical Replication Publication for CDC streaming to NATS / ClickHouse
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'pbank_cdc_pub') THEN
        CREATE PUBLICATION pbank_cdc_pub FOR TABLE
            outbox_events,
            durable_sagas,
            kyc_review_cases,
            admin_backoffice_audit_log;
    END IF;
END $$;
