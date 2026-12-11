-- PBank Migration 0005: AIB / DAB / FinTRACA 500k AFN LCTR, 10-Year Immutable Compliance Retention,
-- Sanctions Screening Audit, SIM-Swap/Beneficiary Cooling-Off Holds, and 2026 Anti-RAT/NFC-Relay Event Store.

CREATE TABLE IF NOT EXISTS fintraca_lctr_reports (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id),
    transfer_id UUID REFERENCES transfers(id),
    report_type TEXT NOT NULL CHECK (report_type IN ('LCTR_500K', 'STR_3DAY_SLA')),
    amount_afn BIGINT NOT NULL CHECK (amount_afn > 0),
    rolling_24h_sum_afn BIGINT NOT NULL CHECK (rolling_24h_sum_afn >= amount_afn),
    due_diligence_level TEXT NOT NULL CHECK (due_diligence_level IN ('SDD', 'CDD', 'EDD')),
    risk_flags TEXT[] NOT NULL DEFAULT '{}',
    filing_deadline_utc TIMESTAMPTZ NOT NULL,
    retain_until_utc TIMESTAMPTZ NOT NULL CHECK (retain_until_utc >= created_at + INTERVAL '10 years'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_fintraca_lctr_user_created
    ON fintraca_lctr_reports (user_id, created_at DESC);

CREATE OR REPLACE FUNCTION pbank_prevent_compliance_mutation()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION 'FinTRACA compliance reports are immutable for 10-year statutory retention';
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_fintraca_lctr_no_update ON fintraca_lctr_reports;
CREATE TRIGGER trg_fintraca_lctr_no_update
    BEFORE UPDATE OR DELETE OR TRUNCATE ON fintraca_lctr_reports
    FOR EACH STATEMENT EXECUTE FUNCTION pbank_prevent_compliance_mutation();

CREATE TABLE IF NOT EXISTS sanctions_screening_logs (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id),
    counterparty_hash CHAR(64) NOT NULL,
    verdict TEXT NOT NULL CHECK (verdict IN ('CLEAR', 'PEP_EDD_REQUIRED', 'BLOCKED_SANCTIONED')),
    matched_list TEXT,
    similarity_bps SMALLINT NOT NULL CHECK (similarity_bps BETWEEN 0 AND 10000),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS cooling_off_holds (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id),
    hold_reason TEXT NOT NULL CHECK (hold_reason IN ('SIM_SWAP_24H', 'NEW_DEVICE_24H', 'NEW_BENEFICIARY_HIGH_VALUE', 'MULE_PASS_THROUGH_BURST')),
    outflow_cap_afn BIGINT NOT NULL CHECK (outflow_cap_afn >= 0),
    expires_at_utc TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cooling_off_user_expires
    ON cooling_off_holds (user_id, expires_at_utc DESC);

CREATE TABLE IF NOT EXISTS device_security_events (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES users(id),
    event_code TEXT NOT NULL CHECK (event_code IN (
        'NFC_RELAY_LATENCY_DETECTED',
        'NFC_IMPOSSIBLE_TRAVEL',
        'SCREEN_SHARE_ACTIVE',
        'OVERLAY_TAPJACKING',
        'ACCESSIBILITY_ATS_RISK',
        'ACTIVE_VOICE_CALL_VISHING_RISK',
        'CLIPBOARD_HIJACK_SWAP',
        'CREDENTIAL_VELOCITY_LOCKOUT',
        'DURESS_PIN_SILENT_MODE'
    )),
    severity TEXT NOT NULL CHECK (severity IN ('WARN', 'STEP_UP', 'BLOCK')),
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE fintraca_lctr_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE fintraca_lctr_reports FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS rls_fintraca_lctr_owner ON fintraca_lctr_reports;
CREATE POLICY rls_fintraca_lctr_owner ON fintraca_lctr_reports
    USING (user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid)
    WITH CHECK (user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid);

ALTER TABLE sanctions_screening_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE sanctions_screening_logs FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS rls_sanctions_logs_owner ON sanctions_screening_logs;
CREATE POLICY rls_sanctions_logs_owner ON sanctions_screening_logs
    USING (user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid)
    WITH CHECK (user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid);

ALTER TABLE cooling_off_holds ENABLE ROW LEVEL SECURITY;
ALTER TABLE cooling_off_holds FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS rls_cooling_off_owner ON cooling_off_holds;
CREATE POLICY rls_cooling_off_owner ON cooling_off_holds
    USING (user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid)
    WITH CHECK (user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid);

ALTER TABLE device_security_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_security_events FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS rls_device_sec_events_owner ON device_security_events;
CREATE POLICY rls_device_sec_events_owner ON device_security_events
    USING (user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid)
    WITH CHECK (user_id = NULLIF(current_setting('app.current_user_id', true), '')::uuid);
