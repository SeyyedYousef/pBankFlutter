-- Layer 10: ClickHouse OLAP Analytical Ledger, Fraud Velocity & Tamper-Evident Audit Schema
-- Streams from PostgreSQL 17 CDC (Debezium / NATS JetStream) for sub-second BI & FinTRACA analytics.

CREATE DATABASE IF NOT EXISTS pbank_olap;

CREATE TABLE IF NOT EXISTS pbank_olap.ledger_events
(
    event_id            UUID,
    occurred_at         DateTime64(3, 'UTC'),
    trace_id            String,
    channel             LowCardinality(String),
    rail_id             LowCardinality(String),
    sender_tb_id        UInt128,
    recipient_tb_id     UInt128,
    amount_puls         UInt64,
    fee_puls            UInt64,
    currency            LowCardinality(String),
    kyc_tier            UInt8,
    aml_risk_score      UInt16,
    saga_state          LowCardinality(String)
)
ENGINE = MergeTree
PARTITION BY toYYYYMM(occurred_at)
ORDER BY (channel, occurred_at, sender_tb_id, event_id)
TTL toDateTime(occurred_at) + INTERVAL 7 YEAR;

CREATE TABLE IF NOT EXISTS pbank_olap.immutable_audit_chain
(
    audit_id            UUID,
    recorded_at         DateTime64(3, 'UTC'),
    actor_role          LowCardinality(String),
    actor_id            UUID,
    action              LowCardinality(String),
    target_resource     String,
    prev_hash_sha256    FixedString(64),
    entry_hash_sha256   FixedString(64),
    trace_id            String
)
ENGINE = MergeTree
PARTITION BY toYYYYMM(recorded_at)
ORDER BY (recorded_at, audit_id)
TTL toDateTime(recorded_at) + INTERVAL 10 YEAR;

-- Materialized View: Real-Time Daily Settlement & Fee Revenue BI Rollup
CREATE TABLE IF NOT EXISTS pbank_olap.daily_settlement_rollup
(
    settlement_day      Date,
    channel             LowCardinality(String),
    currency            LowCardinality(String),
    tx_count            AggregateFunction(count, UUID),
    total_volume_puls   AggregateFunction(sum, UInt64),
    total_fee_puls      AggregateFunction(sum, UInt64)
)
ENGINE = AggregatingMergeTree
PARTITION BY toYYYYMM(settlement_day)
ORDER BY (settlement_day, channel, currency);

CREATE MATERIALIZED VIEW IF NOT EXISTS pbank_olap.mv_daily_settlement
TO pbank_olap.daily_settlement_rollup
AS
SELECT
    toDate(occurred_at) AS settlement_day,
    channel,
    currency,
    countState(event_id) AS tx_count,
    sumState(amount_puls) AS total_volume_puls,
    sumState(fee_puls) AS total_fee_puls
FROM pbank_olap.ledger_events
WHERE saga_state = 'settled'
GROUP BY settlement_day, channel, currency;

-- Materialized View: FinTRACA 500,000 AFN Daily Large Cash Transaction Report (LCTR) Monitor
CREATE MATERIALIZED VIEW IF NOT EXISTS pbank_olap.mv_fintraca_lctr_candidates
ENGINE = SummingMergeTree
PARTITION BY toYYYYMM(tx_day)
ORDER BY (tx_day, sender_tb_id)
AS
SELECT
    toDate(occurred_at) AS tx_day,
    sender_tb_id,
    count() AS tx_count,
    sum(amount_puls) AS total_puls
FROM pbank_olap.ledger_events
GROUP BY tx_day, sender_tb_id;
