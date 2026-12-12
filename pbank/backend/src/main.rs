//! PBank Core Banking Engine — Rust 2024 + Axum 0.8 + Tokio + TigerBeetle + PostgreSQL 17 + Valkey 8 + NATS JetStream.
//!
//! Wires all 9 PBank Core Services with Authenticated Sessions, Hardware ECDSA P-256 Signature Verification,
//! Server-Authoritative DAB KYC Limits, Real Reconciliation, and Tenant-Isolated WebSockets:
//!   1. AuthService (`/v1/auth/attestation/nonce`, `/v1/auth/otp/request`, `/v1/auth/otp/verify`)
//!   2. WalletService (`/v1/wallet/{tb_account_id}`, `/reconcile`, `/statement`)
//!   3. TransferService (`/v1/transfers`, `/v1/transfers/{id}/undo`) — TigerBeetle 2PC 10-Second Undo
//!   4. UtilitiesService (`/v1/utilities/topup/quote`, `/v1/utilities/topup/execute`, `/v1/utilities/breshna/quote`, `/v1/utilities/breshna/execute`)
//!   5. KycService (`/v1/kyc/sessions`, `/v1/kyc/sessions/{id}/evidence`, `/v1/kyc/sessions/{id}/submit`)
//!   6. WhiteCardService (`/v1/cards/white/link`, `/v1/cards/white/{id}/freeze`)
//!   7. RewardsService (`/v1/rewards/claim`)
//!   8. PremiumService (`/v1/premium/plans`, `/v1/premium/activate`)
//!   9. RealtimeHub (`/v1/realtime/ws`) + Security Self-Test (`/v1/security/self-test`)

mod modules;
mod platform;

use std::collections::{HashMap, HashSet};
use std::net::SocketAddr;
use std::sync::Arc;
use std::time::Duration;

use axum::extract::ws::{Message, WebSocket, WebSocketUpgrade};
use axum::extract::{Path, Query, Request, State};
use axum::http::{HeaderMap, HeaderValue, StatusCode};
use axum::middleware::{self, Next};
use axum::response::IntoResponse;
use axum::routing::{get, post};
use axum::{Json, Router};
use base64::Engine;
use base64::engine::general_purpose::STANDARD as BASE64_STD;
use chrono::Utc;
use p256::ecdsa::SigningKey;
use p256::ecdsa::signature::Signer;
use p256::pkcs8::EncodePublicKey;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use tokio::sync::{RwLock, broadcast, watch};
use tower_http::limit::RequestBodyLimitLayer;
use tower_http::timeout::TimeoutLayer;
use tower_http::trace::TraceLayer;
use uuid::Uuid;

use crate::modules::auth::application::AuthApplicationService;
use crate::modules::auth::domain::{OtpChallengeState, OtpPurpose};
use crate::modules::cards::application::{WhiteCardApplicationService, WhiteCardProfile};
use crate::modules::kyc::application::KycApplicationService;
use crate::modules::kyc::domain::{ForensicEvidence, KycDocType, KycStage, KycSubmission};
use crate::modules::ledger::afghan_compliance::{
    ProgressiveLockoutGuard, evaluate_aib_fintraca_transfer,
};
use crate::modules::ledger::application::LedgerApplicationService;
use crate::modules::ledger::domain::{ComplianceContext, DabKycTier, PULS_PER_AFN};
use crate::modules::ledger::reconciliation::StatementLineItem;
use crate::modules::premium::application::PremiumApplicationService;
use crate::modules::premium::domain::{PremiumEntitlements, PremiumPlan};
use crate::modules::rewards::application::RewardsApplicationService;
use crate::modules::rewards::domain::{PulseRings314, RewardsProfile};
use crate::modules::transfer::application::{
    InitiateTransferCommand, TransferApplicationService, TransferReceipt,
};
use crate::modules::utilities::application::UtilitiesApplicationService;
use crate::modules::utilities::domain::{
    detect_afghan_carrier, quote_breshna_payment, quote_mobile_topup,
};
use crate::platform::aml_watchman::{KycCaseManager, KycCaseStatus, WatchmanScreener};
use crate::platform::auth_middleware::{
    AttestationNonceRegistry, SessionTokenClaims, SessionTokenSigner, verify_anti_replay_timestamp,
};
use crate::platform::device_crypto::{
    build_canonical_transfer_signing_message, open_pii_envelope, seal_pii_envelope,
    verify_der_ecdsa_p256_envelope,
};
use crate::platform::fapi_iam::{AdminAuthorizer, FapiDpopVerifier, PBankRole};
use crate::platform::kms_openbao::{OpenBaoTransitKms, WafBotGuard};
use crate::platform::minio_storage::KycObjectVault;
use crate::platform::nats_outbox::OutboxRelayWorker;
use crate::platform::network_connectors::{ClickHouseLedgerEventRow, NetworkConnectors};
use crate::platform::notifications_support::{
    NotificationOrchestrator, NotificationPriority, NotificationTemplate, SupportDeskStore,
    TicketCategory, TicketStatus,
};
use crate::platform::payment_rails::{
    ISO4217_AFN_NUMERIC, Iso8583Message, MultiRailRouter, Pacs008TransferInstruction, RailGroup,
    build_iso20022_pacs008_xml,
};
use crate::platform::postgres::PostgresStore;
use crate::platform::rules_engine::{
    DecisionTableRule, MarbleVelocityEngine, OpaPolicyInput, PaymentChannel, RuleEvalContext,
    ZenDecisionEngine, evaluate_opa_policy,
};
use crate::platform::saga_orchestrator::{DurableSagaOrchestrator, SagaKind};
use crate::platform::telemetry::{PBankMetricsRegistry, W3cTraceContext};
use crate::platform::tigerbeetle::{
    ACCOUNT_BRESHNA_CLEARING, ACCOUNT_PREMIUM_REVENUE, ACCOUNT_REWARDS_SEASON1_POOL,
    ACCOUNT_SETTLEMENT_POOL, ACCOUNT_TELECOM_CLEARING, TigerBeetleCluster, TransferCode,
    is_system_clearing_account,
};
use crate::platform::valkey::ValkeyGuard;

/// Server-authoritative user & wallet profile (never trusts client-supplied KYC tiers or vault amounts).
#[derive(Debug, Clone, Serialize, Deserialize)]
struct ServerUserProfile {
    user_id: Uuid,
    tb_account_id: u128,
    full_name_dari: String,
    pbank_alias: String,
    afghan_iban: String,
    msisdn_e164: String,
    kyc_tier: DabKycTier,
    is_premium: bool,
    #[serde(default)]
    is_frozen: bool,
    spent_today_afn: u64,
    spent_month_afn: u64,
    public_key_spki_der: Option<Vec<u8>>,
    #[serde(default)]
    sim_swap_bound_at: Option<chrono::DateTime<Utc>>,
    #[serde(default)]
    recent_inbounds: Vec<(chrono::DateTime<Utc>, u64)>,
    #[serde(default)]
    recent_outbounds: Vec<(chrono::DateTime<Utc>, u64)>,
    rewards: RewardsProfile,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
struct TenantRealtimeEnvelope {
    target_user_ids: Vec<Uuid>,
    topic: String,
    payload: serde_json::Value,
}

#[derive(Debug, Clone)]
enum IdempotencyEntry {
    InProgress {
        payload_hash: String,
    },
    Completed {
        payload_hash: String,
        status_code: u16,
        body: serde_json::Value,
    },
}

#[derive(Clone)]
struct AppState {
    ledger: TigerBeetleCluster,
    auth_app: Arc<AuthApplicationService>,
    ledger_app: Arc<LedgerApplicationService>,
    transfers: Arc<TransferApplicationService>,
    utilities: Arc<UtilitiesApplicationService>,
    rewards: Arc<RewardsApplicationService>,
    premium: Arc<PremiumApplicationService>,
    kyc_vault: KycObjectVault,
    nonces: AttestationNonceRegistry,
    token_signer: SessionTokenSigner,
    metrics: Arc<PBankMetricsRegistry>,
    pg: Option<PostgresStore>,
    valkey: Option<ValkeyGuard>,
    otp_challenges: Arc<RwLock<HashMap<String, OtpChallengeState>>>,
    users_by_tb_id: Arc<RwLock<HashMap<u128, ServerUserProfile>>>,
    transfer_owners: Arc<RwLock<HashMap<Uuid, (Uuid, u128, u64)>>>,
    idempotency_cache: Arc<RwLock<HashMap<(Uuid, String), IdempotencyEntry>>>,
    kyc_sessions: Arc<RwLock<HashMap<Uuid, (Uuid, KycSubmission)>>>,
    white_cards: Arc<RwLock<HashMap<Uuid, (Uuid, WhiteCardProfile)>>>,
    bound_card_pan_hashes: Arc<RwLock<HashSet<String>>>,
    /// Per-account exclusive mutex serializing HTTP/2 single-packet race bursts.
    account_locks: Arc<RwLock<HashMap<u128, Arc<tokio::sync::Mutex<()>>>>>,
    /// Progressive exponential backoff defending against dark-web OTP & BIN enumeration bots.
    credential_lockout: Arc<RwLock<ProgressiveLockoutGuard>>,
    /// Layer 2–11 Production Neobank Engines
    admin_auth: AdminAuthorizer,
    fapi_dpop: FapiDpopVerifier,
    watchman: WatchmanScreener,
    kyc_cases: KycCaseManager,
    zen_rules: ZenDecisionEngine,
    marble_velocity: MarbleVelocityEngine,
    sagas: DurableSagaOrchestrator,
    rail_router: MultiRailRouter,
    openbao_kms: OpenBaoTransitKms,
    waf_guard: WafBotGuard,
    notifications: NotificationOrchestrator,
    support_desk: SupportDeskStore,
    connectors: NetworkConnectors,
    admin_audit_trail: Arc<RwLock<Vec<serde_json::Value>>>,
    realtime_tx: broadcast::Sender<TenantRealtimeEnvelope>,
}

#[derive(Debug, Serialize)]
struct ApiErrorBody {
    code: &'static str,
    message_dari: String,
}

#[derive(Debug, Deserialize)]
struct RequestOtpHttp {
    phone: String,
    attestation_nonce: String,
}

#[derive(Debug, Deserialize)]
struct VerifyOtpHttp {
    phone: String,
    otp_code: String,
    hardware_backing: Option<String>,
    ec_p256_public_key_spki_b64: Option<String>,
}

#[derive(Debug, Deserialize)]
struct SendTransferHttpRequest {
    recipient_user_id: Option<Uuid>,
    recipient_tb_account_id: u128,
    amount_afn: u64,
    memo: String,
    #[serde(default)]
    recipient_is_new: bool,
}

#[derive(Debug, Deserialize)]
struct TopUpRequest {
    phone: String,
    amount_afn: u64,
}

#[derive(Debug, Deserialize)]
struct BreshnaRequest {
    meter_number: String,
    bill_amount_afn: u64,
}

#[derive(Debug, Deserialize)]
struct StartKycRequest {
    doc_type: KycDocType,
}

#[derive(Debug, Deserialize)]
struct AttachKycEvidenceRequest {
    stage: KycStage,
    evidence: ForensicEvidence,
}

#[derive(Debug, Deserialize)]
struct LinkWhiteCardRequest {
    pan: String,
    pin: String,
}

#[derive(Debug, Deserialize)]
struct FreezeWhiteCardRequest {
    freeze: bool,
}

#[derive(Debug, Deserialize)]
struct ActivatePremiumRequest {
    plan: PremiumPlan,
    requested_alias: Option<String>,
}

#[derive(Debug, Deserialize)]
struct WsQuery {
    token: Option<String>,
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    tracing_subscriber::fmt()
        .json()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "pbank_core_backend=info,tower_http=info".into()),
        )
        .init();

    let tb_addrs = std::env::var("TIGERBEETLE_ADDRESSES")
        .unwrap_or_else(|_| "127.0.0.1:3000".to_string())
        .split(',')
        .map(str::trim)
        .map(String::from)
        .collect::<Vec<_>>();

    let ledger = TigerBeetleCluster::connect(tb_addrs);
    ledger
        .ensure_account(ACCOUNT_SETTLEMENT_POOL, 10_000_000_000_000)
        .await?;
    ledger.ensure_account(ACCOUNT_BRESHNA_CLEARING, 0).await?;
    ledger.ensure_account(ACCOUNT_TELECOM_CLEARING, 0).await?;
    ledger
        .ensure_account(ACCOUNT_REWARDS_SEASON1_POOL, 500_000_000_000)
        .await?;
    ledger.ensure_account(ACCOUNT_PREMIUM_REVENUE, 0).await?;

    // Seed official pioneer demo account #10001 (8,656 AFN = 865,600 Puls) & recipient #10002
    let pioneer_user_id = Uuid::parse_str("0195f1b2-7b4c-7000-8000-000000000001")?;
    ledger.ensure_account(10_001, 865_600).await?;
    ledger.ensure_account(10_002, 120_000).await?;

    let mut initial_users = HashMap::new();
    initial_users.insert(
        10_001_u128,
        ServerUserProfile {
            user_id: pioneer_user_id,
            tb_account_id: 10_001,
            full_name_dari: "یوسف معتمدی".to_string(),
            pbank_alias: "@yousef_af".to_string(),
            afghan_iban: "AF93001200004821904000000000".to_string(),
            msisdn_e164: "+93799123456".to_string(),
            kyc_tier: DabKycTier::Tier2Verified,
            is_premium: true,
            is_frozen: false,
            spent_today_afn: 0,
            spent_month_afn: 1_450,
            public_key_spki_der: None,
            sim_swap_bound_at: None,
            recent_inbounds: Vec::new(),
            recent_outbounds: Vec::new(),
            rewards: RewardsProfile {
                xp: 1_600,
                streak_days: 7,
                streak_shields_available: 2,
                season1_claimed_afn: 22,
                claimable_vault_afn: 27,
                pulse: PulseRings314 {
                    p2p_transfers_done: 3,
                    utility_bills_done: 1,
                    active_days_done: 4,
                },
            },
        },
    );

    let (shutdown_tx, shutdown_rx) = watch::channel(false);
    let pg = match std::env::var("DATABASE_URL") {
        Ok(url) if !url.is_empty() => match sqlx::PgPool::connect(&url).await {
            Ok(pool) => Some(PostgresStore::new(pool)),
            Err(err) => {
                tracing::warn!(error = %err, "PostgreSQL unavailable at startup; running degraded");
                None
            }
        },
        _ => None,
    };

    if let (Some(pg_store), Ok(nats_url)) = (pg.clone(), std::env::var("NATS_URL")) {
        if let Ok(worker) = OutboxRelayWorker::connect(pg_store, &nats_url).await {
            tokio::spawn(worker.run_until_shutdown(shutdown_rx.clone()));
            tracing::info!("NATS JetStream Transactional Outbox Relay Worker started");
        }
    }

    let valkey = match std::env::var("VALKEY_URL") {
        Ok(url) if !url.is_empty() => ValkeyGuard::connect(&url).await.ok(),
        _ => None,
    };

    let is_prod = std::env::var("APP_ENV").unwrap_or_default() == "production";
    let otp_secret = match std::env::var("PBANK_OTP_HMAC_SECRET") {
        Ok(val) if val.len() >= 16 => val.into_bytes(),
        _ if is_prod => return Err("FATAL: PBANK_OTP_HMAC_SECRET must be set in production".into()),
        _ => b"pbank-otp-hmac-secret-256-kabul-v1".to_vec(),
    };

    let zen_rules = ZenDecisionEngine::with_afghan_defaults();
    if let Some(pg_store) = &pg {
        if let Ok(Some((ver, updated_by, rules_json))) = pg_store.load_latest_decision_table().await {
            if let Ok(parsed_rules) = serde_json::from_value::<Vec<DecisionTableRule>>(rules_json) {
                let _ = zen_rules.hot_reload_rules(parsed_rules, updated_by).await;
                tracing::info!(version = ver, "Hydrated GoRules/ZEN decision table from PostgreSQL 17");
            }
        }
        if let Ok(stale_sagas) = pg_store.load_expired_in_flight_sagas().await {
            if !stale_sagas.is_empty() {
                tracing::warn!(
                    count = stale_sagas.len(),
                    "Detected expired in-flight durable sagas in PostgreSQL requiring recovery"
                );
            }
        }
    }
    if let Some(first_tb) = std::env::var("TIGERBEETLE_ADDRESSES")
        .ok()
        .and_then(|s| s.split(',').next().map(str::trim).map(String::from))
    {
        let reachable = NetworkConnectors::probe_tigerbeetle_tcp(&first_tb).await;
        tracing::info!(address = %first_tb, tcp_reachable = reachable, "TigerBeetle cluster TCP probe complete");
    }

    let (realtime_tx, _) = broadcast::channel::<TenantRealtimeEnvelope>(2048);
    let state = AppState {
        auth_app: Arc::new(AuthApplicationService::new(otp_secret)),
        ledger_app: Arc::new(LedgerApplicationService::new(ledger.clone())),
        transfers: Arc::new(TransferApplicationService::new(ledger.clone())),
        utilities: Arc::new(UtilitiesApplicationService::new(ledger.clone())),
        rewards: Arc::new(RewardsApplicationService::new(ledger.clone())),
        premium: Arc::new(PremiumApplicationService::new(ledger.clone())),
        kyc_vault: KycObjectVault::from_env(),
        ledger,
        nonces: AttestationNonceRegistry::new(),
        token_signer: SessionTokenSigner::from_env(),
        metrics: Arc::new(PBankMetricsRegistry::new()),
        pg,
        valkey,
        otp_challenges: Arc::new(RwLock::new(HashMap::new())),
        users_by_tb_id: Arc::new(RwLock::new(initial_users)),
        transfer_owners: Arc::new(RwLock::new(HashMap::new())),
        idempotency_cache: Arc::new(RwLock::new(HashMap::new())),
        kyc_sessions: Arc::new(RwLock::new(HashMap::new())),
        white_cards: Arc::new(RwLock::new(HashMap::new())),
        bound_card_pan_hashes: Arc::new(RwLock::new(HashSet::new())),
        account_locks: Arc::new(RwLock::new(HashMap::new())),
        credential_lockout: Arc::new(RwLock::new(ProgressiveLockoutGuard::new())),
        admin_auth: AdminAuthorizer::from_env(),
        fapi_dpop: FapiDpopVerifier::new(),
        watchman: WatchmanScreener::with_baseline_registry(),
        kyc_cases: KycCaseManager::new(),
        zen_rules,
        marble_velocity: MarbleVelocityEngine::new(),
        sagas: DurableSagaOrchestrator::new(),
        rail_router: MultiRailRouter::with_afghan_rails(),
        openbao_kms: OpenBaoTransitKms::from_env(),
        waf_guard: WafBotGuard::new(),
        notifications: NotificationOrchestrator::new(),
        support_desk: SupportDeskStore::new(),
        connectors: NetworkConnectors::from_env(),
        admin_audit_trail: Arc::new(RwLock::new(Vec::new())),
        realtime_tx,
    };

    let app = Router::new()
        .route("/healthz", get(healthz))
        .route("/metrics", get(metrics_handler))
        .route("/v1/security/self-test", post(security_self_test))
        // 1. Auth & Hardware Attestation (Layer 2)
        .route("/v1/auth/attestation/nonce", post(issue_attestation_nonce))
        .route("/v1/auth/otp/request", post(request_sms_otp))
        .route("/v1/auth/otp/verify", post(verify_sms_otp_and_bind))
        // 2. Wallet Balance, Daily Reconciliation & Official Signed Statement (Layer 1)
        .route("/v1/wallet/{tb_account_id}", get(get_wallet_balance))
        .route(
            "/v1/wallet/{tb_account_id}/reconcile",
            get(reconcile_wallet_balance),
        )
        .route(
            "/v1/wallet/{tb_account_id}/statement",
            get(export_wallet_statement),
        )
        // 3. P2P Transfers & 10-Second Universal Undo (Layer 1 + Layer 4 + Layer 5)
        .route("/v1/transfers", post(initiate_transfer))
        .route("/v1/transfers/{id}/undo", post(undo_transfer))
        // 4. Afghanistan Utilities (5 Telecoms + DABS Breshna)
        .route("/v1/utilities/topup/quote", post(topup_quote))
        .route("/v1/utilities/topup/execute", post(execute_topup))
        .route("/v1/utilities/breshna/quote", post(breshna_quote))
        .route("/v1/utilities/breshna/execute", post(execute_breshna))
        // 5. 8-Stage Forensic KYC (Layer 3)
        .route("/v1/kyc/sessions", post(start_kyc_session))
        .route("/v1/kyc/sessions/{id}/evidence", post(attach_kyc_evidence))
        .route("/v1/kyc/sessions/{id}/submit", post(submit_kyc_session))
        // 6. AfPay 9704 White Card (Layer 7)
        .route("/v1/cards/white/link", post(link_white_card))
        .route("/v1/cards/white/{id}/freeze", post(freeze_white_card))
        // 7. Rewards 1-Tap Instant Claim Vault
        .route("/v1/rewards/claim", post(claim_rewards_vault))
        // 8. PBank Premium (9 Entitlements + 6-Month 590 AFN Anchor)
        .route("/v1/premium/plans", get(list_premium_plans))
        .route("/v1/premium/activate", post(activate_premium_plan))
        // 9. Tenant-Isolated Real-Time WebSocket Hub
        .route("/v1/realtime/ws", get(realtime_ws_handler))
        // 10. Payment Rails: Binary ISO 8583 & ISO 20022 pacs.008 (Layer 7)
        .route("/v1/rails/iso8583/echo", post(rails_iso8583_echo))
        .route("/v1/rails/iso20022/pacs008", post(rails_build_pacs008))
        // 11. Notifications & Live Support Desk (Layer 9)
        .route("/v1/notifications", get(list_user_notifications))
        .route(
            "/v1/support/tickets",
            get(list_support_tickets).post(create_support_ticket),
        )
        // 12. Back-Office Admin Operations with Strict MFA + RBAC + Maker-Checker (Layer 11)
        .route("/v1/admin/kyc/cases", get(admin_list_kyc_cases))
        .route(
            "/v1/admin/kyc/cases/{id}/decision",
            post(admin_decide_kyc_case),
        )
        .route("/v1/admin/aml/screen", post(admin_watchman_screen))
        .route(
            "/v1/admin/accounts/{tb_account_id}/freeze",
            post(admin_freeze_account),
        )
        .route(
            "/v1/admin/rules/decision-table",
            get(admin_get_decision_table).post(admin_update_decision_table),
        )
        .route("/v1/admin/sagas", get(admin_list_sagas))
        .route("/v1/admin/rails/health", get(admin_rails_health))
        .route(
            "/v1/admin/support/tickets/{id}/reply",
            post(admin_reply_support_ticket),
        )
        .layer(middleware::from_fn_with_state(
            state.clone(),
            waf_and_otel_middleware,
        ))
        .layer(TraceLayer::new_for_http())
        .layer(TimeoutLayer::new(Duration::from_secs(15)))
        .layer(RequestBodyLimitLayer::new(2 * 1024 * 1024))
        .with_state(state);

    let bind_addr: SocketAddr = std::env::var("PBANK_BIND_ADDR")
        .unwrap_or_else(|_| "0.0.0.0:8080".to_string())
        .parse()?;

    tracing::info!(%bind_addr, "PBank Core Banking API started with all 9 services");
    let listener = tokio::net::TcpListener::bind(bind_addr).await?;
    axum::serve(listener, app)
        .with_graceful_shutdown(async move {
            let _ = tokio::signal::ctrl_c().await;
            let _ = shutdown_tx.send(true);
            tracing::info!("Shutdown signal received; draining PBank Core Banking connections");
        })
        .await?;

    Ok(())
}

fn require_auth(
    state: &AppState,
    headers: &HeaderMap,
) -> Result<SessionTokenClaims, (StatusCode, Json<ApiErrorBody>)> {
    state
        .token_signer
        .extract_from_headers(headers)
        .map_err(|(status, msg)| {
            (
                status,
                Json(ApiErrorBody {
                    code: "UNAUTHORIZED",
                    message_dari: msg.to_string(),
                }),
            )
        })
}

async fn healthz(State(state): State<AppState>) -> impl IntoResponse {
    Json(serde_json::json!({
        "service": "pbank-core-backend",
        "status": "ok",
        "ledger_engine": "tigerbeetle-2pc-10s-undo-wal",
        "crypto": "ecdsa-p256-aes256-gcm",
        "postgres_connected": state.pg.is_some(),
        "valkey_connected": state.valkey.is_some(),
    }))
}

async fn metrics_handler(State(state): State<AppState>) -> impl IntoResponse {
    (
        [(
            axum::http::header::CONTENT_TYPE,
            "text/plain; version=0.0.4; charset=utf-8",
        )],
        state.metrics.render_openmetrics(),
    )
}

fn is_production_env() -> bool {
    std::env::var("APP_ENV")
        .map(|v| v.eq_ignore_ascii_case("production"))
        .unwrap_or(false)
}

async fn acquire_account_lock(state: &AppState, tb_account_id: u128) -> Arc<tokio::sync::Mutex<()>> {
    let mut map = state.account_locks.write().await;
    map.entry(tb_account_id)
        .or_insert_with(|| Arc::new(tokio::sync::Mutex::new(())))
        .clone()
}

enum IdempotencyReservation {
    Acquired,
    Replay(StatusCode, serde_json::Value),
}

async fn reserve_idempotency(
    state: &AppState,
    user_id: Uuid,
    key: &str,
    payload_hash: &str,
) -> Result<IdempotencyReservation, (StatusCode, Json<ApiErrorBody>)> {
    let mut cache = state.idempotency_cache.write().await;
    let map_key = (user_id, key.to_string());
    if let Some(existing) = cache.get(&map_key) {
        match existing {
            IdempotencyEntry::InProgress {
                payload_hash: stored,
            } => {
                if stored != payload_hash {
                    return Err((
                        StatusCode::CONFLICT,
                        Json(ApiErrorBody {
                            code: "IDEMPOTENCY_PAYLOAD_CONFLICT",
                            message_dari: "کلید یکتا با مبلغ یا پارامتر متفاوت تکرار شده است"
                                .into(),
                        }),
                    ));
                }
                return Err((
                    StatusCode::CONFLICT,
                    Json(ApiErrorBody {
                        code: "IDEMPOTENCY_IN_PROGRESS",
                        message_dari: "درخواست مشابه هم‌اکنون در حال پردازش است؛ لحظه‌ای صبر کنید"
                            .into(),
                    }),
                ));
            }
            IdempotencyEntry::Completed {
                payload_hash: stored,
                status_code,
                body,
            } => {
                if stored != payload_hash {
                    return Err((
                        StatusCode::CONFLICT,
                        Json(ApiErrorBody {
                            code: "IDEMPOTENCY_PAYLOAD_CONFLICT",
                            message_dari: "کلید یکتا با مبلغ یا گیرنده متفاوت تکرار شده است"
                                .into(),
                        }),
                    ));
                }
                let st = StatusCode::from_u16(*status_code).unwrap_or(StatusCode::OK);
                return Ok(IdempotencyReservation::Replay(st, body.clone()));
            }
        }
    }
    cache.insert(
        map_key,
        IdempotencyEntry::InProgress {
            payload_hash: payload_hash.to_string(),
        },
    );
    Ok(IdempotencyReservation::Acquired)
}

async fn complete_idempotency(
    state: &AppState,
    user_id: Uuid,
    key: &str,
    payload_hash: String,
    status_code: StatusCode,
    body: serde_json::Value,
) {
    state.idempotency_cache.write().await.insert(
        (user_id, key.to_string()),
        IdempotencyEntry::Completed {
            payload_hash,
            status_code: status_code.as_u16(),
            body,
        },
    );
}

async fn release_idempotency(state: &AppState, user_id: Uuid, key: &str) {
    state
        .idempotency_cache
        .write()
        .await
        .remove(&(user_id, key.to_string()));
}

async fn security_self_test() -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    if is_production_env() {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "SELFTEST_DISABLED_IN_PRODUCTION",
                message_dari: "مسیر آزمون امنیتی در محیط عملیاتی غیرفعال است".into(),
            }),
        ));
    }
    let key_seed = [0x33u8; 32];
    let sk = SigningKey::from_bytes((&key_seed).into()).unwrap();
    let spki = sk.verifying_key().to_public_key_der().unwrap();
    let msg = build_canonical_transfer_signing_message(
        "0195f1b2-7b4c-7000-8000-000000000001",
        Utc::now().timestamp(),
        10_001,
        10_002,
        2_500,
    );
    let sig: p256::ecdsa::Signature = sk.sign(&msg);
    let sig_digest = verify_der_ecdsa_p256_envelope(spki.as_bytes(), &msg, sig.to_der().as_bytes())
        .map_err(|e| {
            (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(ApiErrorBody {
                    code: "CRYPTO_SELFTEST_FAILED",
                    message_dari: e.to_string(),
                }),
            )
        })?;

    let kek = [0x55u8; 32];
    let sealed = seal_pii_envelope(&kek, [0x09u8; 12], b"pbank-selftest", b"1400-0402-98124")
        .map_err(|e| {
            (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(ApiErrorBody {
                    code: "KMS_SELFTEST_FAILED",
                    message_dari: e.to_string(),
                }),
            )
        })?;
    let opened = open_pii_envelope(&kek, b"pbank-selftest", &sealed).map_err(|e| {
        (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(ApiErrorBody {
                code: "KMS_OPEN_FAILED",
                message_dari: e.to_string(),
            }),
        )
    })?;

    Ok(Json(serde_json::json!({
        "status": "VERIFIED_8_GATE_PASS",
        "ecdsa_p256_verified": true,
        "ecdsa_envelope_sha256": hex::encode(sig_digest),
        "aes_256_gcm_roundtrip_ok": opened == b"1400-0402-98124",
    })))
}

async fn issue_attestation_nonce(State(state): State<AppState>) -> impl IntoResponse {
    let record = state.nonces.issue_nonce().await;
    Json(serde_json::json!({
        "nonce": record.nonce,
        "expires_at": record.expires_at,
    }))
}

async fn request_sms_otp(
    State(state): State<AppState>,
    Json(req): Json<RequestOtpHttp>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let (normalized_phone, _) = detect_afghan_carrier(&req.phone).map_err(|e| {
        (
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "INVALID_AFGHAN_PHONE",
                message_dari: e.to_string(),
            }),
        )
    })?;

    if let Some(valkey) = &state.valkey {
        let bucket = format!("pbank:otp_rate:{normalized_phone}");
        if let Ok(decision) = valkey.check_rate_limit(&bucket, 1, 60).await {
            if !decision.allowed {
                return Err((
                    StatusCode::TOO_MANY_REQUESTS,
                    Json(ApiErrorBody {
                        code: "OTP_COOLDOWN_ACTIVE",
                        message_dari: "لطفاً پیش از درخواست پیام (اس‌ام‌اس) جدید ۶۰ ثانیه صبر کنید"
                            .into(),
                    }),
                ));
            }
        }
    }

    if let Some(existing) = state.otp_challenges.read().await.get(&normalized_phone) {
        existing.can_resend(Utc::now()).map_err(|e| {
            (
                StatusCode::TOO_MANY_REQUESTS,
                Json(ApiErrorBody {
                    code: "OTP_COOLDOWN_ACTIVE",
                    message_dari: e.to_string(),
                }),
            )
        })?;
    }

    state
        .nonces
        .consume_nonce(&req.attestation_nonce)
        .await
        .map_err(|msg| {
            (
                StatusCode::FORBIDDEN,
                Json(ApiErrorBody {
                    code: "ATTESTATION_REQUIRED",
                    message_dari: msg.to_string(),
                }),
            )
        })?;

    // CSPRNG 6-digit OTP generation via OsRng (falls back to fixed sandbox OTP ONLY when explicitly set in non-prod)
    let otp_code = match std::env::var("PBANK_FIXED_SANDBOX_OTP") {
        Ok(fixed) if std::env::var("APP_ENV").unwrap_or_default() != "production" => fixed,
        _ => pbank_core_backend::platform::otp_valkey_store::generate_csprng_6digit_otp(),
    };

    let (carrier_dari, challenge) = state
        .auth_app
        .create_otp_challenge(&normalized_phone, OtpPurpose::Login, &otp_code)
        .map_err(|e| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "OTP_CHALLENGE_FAILED",
                    message_dari: e.to_string(),
                }),
            )
        })?;

    state
        .otp_challenges
        .write()
        .await
        .insert(normalized_phone.clone(), challenge);

    Ok((
        StatusCode::ACCEPTED,
        Json(serde_json::json!({
            "phone": normalized_phone,
            "carrier_dari": carrier_dari,
            "ttl_secs": 120,
            "message_dari": "کد تأیید از طریق پیام (اس‌ام‌اس) ارسال شد",
        })),
    ))
}

async fn verify_sms_otp_and_bind(
    State(state): State<AppState>,
    Json(req): Json<VerifyOtpHttp>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let (normalized_phone, _) = detect_afghan_carrier(&req.phone).map_err(|e| {
        (
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "INVALID_AFGHAN_PHONE",
                message_dari: e.to_string(),
            }),
        )
    })?;

    let spki_der = match &req.ec_p256_public_key_spki_b64 {
        Some(b64) if !b64.is_empty() => Some(BASE64_STD.decode(b64).map_err(|_| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "INVALID_PUBLIC_KEY",
                    message_dari: "کلید عمومی سخت‌افزاری معتبر نیست".into(),
                }),
            )
        })?),
        _ => None,
    };

    let otp_bucket = format!("otp:{normalized_phone}");
    if let Err(retry_secs) = state
        .credential_lockout
        .read()
        .await
        .check_allowed(&otp_bucket, Utc::now())
    {
        return Err((
            StatusCode::TOO_MANY_REQUESTS,
            Json(ApiErrorBody {
                code: "OTP_PROGRESSIVE_LOCKOUT",
                message_dari: format!(
                    "به دلیل تلاش‌های ناموفق متوالی، تأیید کد تا {retry_secs} ثانیه محدود شده است"
                ),
            }),
        ));
    }

    let bound = {
        let mut map = state.otp_challenges.write().await;
        let challenge = map.get_mut(&normalized_phone).ok_or_else(|| {
            (
                StatusCode::NOT_FOUND,
                Json(ApiErrorBody {
                    code: "OTP_CHALLENGE_NOT_FOUND",
                    message_dari: "ابتدا درخواست ارسال کد تأیید بدهید".into(),
                }),
            )
        })?;
        match state.auth_app.verify_and_bind_device(
            challenge,
            &req.otp_code,
            req.hardware_backing.as_deref().unwrap_or("STRONGBOX"),
            req.ec_p256_public_key_spki_b64.clone(),
        ) {
            Ok(b) => {
                state
                    .credential_lockout
                    .write()
                    .await
                    .record_success(&otp_bucket);
                b
            }
            Err(e) => {
                state
                    .credential_lockout
                    .write()
                    .await
                    .record_failure(&otp_bucket, Utc::now());
                return Err((
                    StatusCode::UNAUTHORIZED,
                    Json(ApiErrorBody {
                        code: "OTP_VERIFY_FAILED",
                        message_dari: e.to_string(),
                    }),
                ));
            }
        }
    };

    // Map MSISDN deterministically to a personal TigerBeetle account without arbitrary re-minting
    let phone_hash = Sha256::digest(normalized_phone.as_bytes());
    let tb_account_id = if normalized_phone == "+93799123456" {
        10_001_u128
    } else {
        let low64 = u64::from_be_bytes(phone_hash[0..8].try_into().unwrap());
        20_000_u128 + u128::from(low64 % 900_000_000)
    };

    // Never mint arbitrary free balances for new accounts; new accounts start at 0 Puls.
    let initial_credit_puls = if tb_account_id == 10_001_u128 && !is_production_env() {
        865_600
    } else {
        0
    };
    let _ = state
        .ledger
        .ensure_account(tb_account_id, initial_credit_puls)
        .await;

    let last4 = &normalized_phone[normalized_phone.len() - 4..];
    let profile = {
        let mut users = state.users_by_tb_id.write().await;
        let entry = users
            .entry(tb_account_id)
            .or_insert_with(|| ServerUserProfile {
                user_id: bound.user_id,
                tb_account_id,
                full_name_dari: format!("کاربر {last4}"),
                pbank_alias: format!("@user{last4}"),
                afghan_iban: format!("AF93001200004821{last4}00000000"),
                msisdn_e164: normalized_phone.clone(),
                kyc_tier: DabKycTier::Tier1Basic,
                is_premium: false,
                is_frozen: false,
                spent_today_afn: 0,
                spent_month_afn: 0,
                public_key_spki_der: spki_der.clone(),
                sim_swap_bound_at: Some(Utc::now()),
                recent_inbounds: Vec::new(),
                recent_outbounds: Vec::new(),
                rewards: RewardsProfile {
                    xp: 0,
                    streak_days: 1,
                    streak_shields_available: 1,
                    season1_claimed_afn: 0,
                    claimable_vault_afn: 2,
                    pulse: PulseRings314 {
                        p2p_transfers_done: 0,
                        utility_bills_done: 0,
                        active_days_done: 1,
                    },
                },
            });
        if let Some(new_spki) = spki_der {
            if entry.public_key_spki_der.as_ref() != Some(&new_spki) {
                entry.public_key_spki_der = Some(new_spki);
                entry.sim_swap_bound_at = Some(Utc::now());
            }
        }
        entry.clone()
    };

    let claims = SessionTokenClaims {
        session_id: bound.session_id,
        user_id: profile.user_id,
        tb_account_id: profile.tb_account_id,
        exp_unix: bound.expires_at.timestamp(),
    };
    let session_token = state.token_signer.sign_token(&claims);

    Ok((
        StatusCode::OK,
        Json(serde_json::json!({
            "user_id": profile.user_id,
            "tb_account_id": profile.tb_account_id.to_string(),
            "session_token": session_token,
            "pbank_alias": profile.pbank_alias,
            "afghan_iban": profile.afghan_iban,
            "kyc_tier": profile.kyc_tier,
            "expires_at": bound.expires_at,
        })),
    ))
}

async fn get_wallet_balance(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(tb_account_id): Path<u128>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    if claims.tb_account_id != tb_account_id {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "ACCOUNT_ACCESS_DENIED",
                message_dari: "دسترسی به حساب کاربر دیگر مجاز نیست".into(),
            }),
        ));
    }

    let profile = state
        .users_by_tb_id
        .read()
        .await
        .get(&tb_account_id)
        .cloned()
        .ok_or_else(|| {
            (
                StatusCode::NOT_FOUND,
                Json(ApiErrorBody {
                    code: "USER_NOT_FOUND",
                    message_dari: "حساب کاربری یافت نشد".into(),
                }),
            )
        })?;

    let overview = state
        .ledger_app
        .get_wallet_overview(
            tb_account_id,
            profile.kyc_tier,
            profile.spent_today_afn,
            profile.spent_month_afn,
        )
        .await
        .map_err(|e| {
            (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(ApiErrorBody {
                    code: "LEDGER_ERROR",
                    message_dari: e.to_string(),
                }),
            )
        })?;

    Ok(Json(overview))
}

async fn reconcile_wallet_balance(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(tb_account_id): Path<u128>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    if claims.tb_account_id != tb_account_id {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "ACCOUNT_ACCESS_DENIED",
                message_dari: "دسترسی به تطبیق حساب کاربر دیگر مجاز نیست".into(),
            }),
        ));
    }

    let acc = state.ledger.get_account(tb_account_id).await.map_err(|e| {
        (
            StatusCode::NOT_FOUND,
            Json(ApiErrorBody {
                code: "LEDGER_ACCOUNT_MISSING",
                message_dari: e.to_string(),
            }),
        )
    })?;

    let Some(pg) = &state.pg else {
        return Err((
            StatusCode::SERVICE_UNAVAILABLE,
            Json(ApiErrorBody {
                code: "RECONCILIATION_DB_UNAVAILABLE",
                message_dari: "پایگاه داده تطبیق در دسترس نیست؛ بررسی مغایرت ممکن نشد".into(),
            }),
        ));
    };

    let (pg_projected_afn, pg_pending_afn) = match pg
        .fetch_wallet_projection(claims.user_id, tb_account_id)
        .await
    {
        Ok(Some(row)) => (row.posted_balance_afn, row.pending_debits_afn),
        Ok(None) => {
            return Err((
                StatusCode::CONFLICT,
                Json(ApiErrorBody {
                    code: "RECONCILIATION_PROJECTION_MISSING",
                    message_dari: "رکورد تطبیق کیف‌پول در پایگاه داده یافت نشد".into(),
                }),
            ));
        }
        Err(_) => {
            return Err((
                StatusCode::SERVICE_UNAVAILABLE,
                Json(ApiErrorBody {
                    code: "RECONCILIATION_DB_ERROR",
                    message_dari: "خطا در خواندن جدول تطبیق حساب".into(),
                }),
            ));
        }
    };
    let _ = acc;

    let verdict = state
        .ledger_app
        .verify_account_reconciliation(tb_account_id, pg_projected_afn, pg_pending_afn)
        .await
        .map_err(|e| {
            (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(ApiErrorBody {
                    code: "RECONCILIATION_ERROR",
                    message_dari: e.to_string(),
                }),
            )
        })?;
    Ok(Json(verdict))
}

async fn export_wallet_statement(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(tb_account_id): Path<u128>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    if claims.tb_account_id != tb_account_id {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "ACCOUNT_ACCESS_DENIED",
                message_dari: "صدور صورت‌حساب برای کاربر دیگر مجاز نیست".into(),
            }),
        ));
    }

    let profile = state
        .users_by_tb_id
        .read()
        .await
        .get(&tb_account_id)
        .cloned()
        .ok_or_else(|| {
            (
                StatusCode::NOT_FOUND,
                Json(ApiErrorBody {
                    code: "USER_NOT_FOUND",
                    message_dari: "پروفایل حساب یافت نشد".into(),
                }),
            )
        })?;

    let transfers = state.ledger.list_account_transfers(tb_account_id).await;
    let opening_balance_afn: i64 = 8_656;
    let mut running = opening_balance_afn;
    let mut items = Vec::with_capacity(transfers.len());

    for t in transfers {
        let amt_afn = (t.amount_puls / PULS_PER_AFN) as i64;
        let signed = if t.credit_account_id == tb_account_id {
            amt_afn
        } else {
            -amt_afn
        };
        running = running.saturating_add(signed);
        let desc = match t.code {
            TransferCode::P2pTransfer => "انتقال فوری پی‌بانک",
            TransferCode::BreshnaBillPayment => "پرداخت بل برق برشنا",
            TransferCode::TelecomTopUp => "خرید کریدت موبایل",
            TransferCode::RewardCashbackClaim => "دریافت پاداش نقدی پیشگام",
            TransferCode::PremiumSubscription => "فعال‌سازی اشتراک پریمیوم پی‌بانک",
        };
        items.push(StatementLineItem {
            tx_id: format!("PB-{}", t.id % 1_000_000),
            solar_date_dari: "۸ قوس ۱۴۰۵".to_string(),
            description_dari: desc.to_string(),
            signed_amount_afn: signed,
            running_balance_afn: running,
        });
    }

    let statement = state.ledger_app.export_official_statement(
        profile.full_name_dari,
        profile.afghan_iban,
        "قوس ۱۴۰۵ (نوامبر ۲۰۲۶)".to_string(),
        opening_balance_afn,
        items,
    );
    Ok(Json(statement))
}

async fn initiate_transfer(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<SendTransferHttpRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let client_ts = verify_anti_replay_timestamp(&headers).map_err(|(st, msg)| {
        (
            st,
            Json(ApiErrorBody {
                code: "REPLAY_WINDOW_REJECTED",
                message_dari: msg.to_string(),
            }),
        )
    })?;

    let idem_raw = headers
        .get("Idempotency-Key")
        .and_then(|v| v.to_str().ok())
        .ok_or_else(|| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "MISSING_IDEMPOTENCY_KEY",
                    message_dari: "کلید یکتای Idempotency-Key برای تراکنش مالی الزامی است".into(),
                }),
            )
        })?;

    let idempotency_key = Uuid::parse_str(idem_raw).map_err(|_| {
        (
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "INVALID_IDEMPOTENCY_KEY",
                message_dari: "ساختار کلید یکتا (UUIDv7) معتبر نیست".into(),
            }),
        )
    })?;

    // Per-account exclusive serializer prevents HTTP/2 single-packet race bursts
    let account_mutex = acquire_account_lock(&state, claims.tb_account_id).await;
    let _account_guard = account_mutex.lock().await;

    let sender_profile = state
        .users_by_tb_id
        .read()
        .await
        .get(&claims.tb_account_id)
        .cloned()
        .ok_or_else(|| {
            (
                StatusCode::FORBIDDEN,
                Json(ApiErrorBody {
                    code: "SENDER_ACCOUNT_NOT_FOUND",
                    message_dari: "حساب فرستنده یافت نشد".into(),
                }),
            )
        })?;

    if sender_profile.is_frozen {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "ACCOUNT_FROZEN_BY_COMPLIANCE",
                message_dari: "این حساب به دلیل بررسی امنیتی یا تطبیق مقررات موقتاً مسدود شده است"
                    .into(),
            }),
        ));
    }

    if req.recipient_tb_account_id == claims.tb_account_id {
        return Err((
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "SELF_TRANSFER_FORBIDDEN",
                message_dari: "انتقال وجه به حساب خودتان مجاز نیست".into(),
            }),
        ));
    }
    if is_system_clearing_account(req.recipient_tb_account_id) {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "SYSTEM_ACCOUNT_RESTRICTED",
                message_dari: "انتقال مستقیم به حساب‌های تسویه سیستمی مجاز نیست".into(),
            }),
        ));
    }

    // Verify hardware ECDSA P-256 signature if user bound an HSM/Secure Enclave key;
    // never mark unattested sessions as hardware-attested.
    let device_attested = if let Some(spki_der) = &sender_profile.public_key_spki_der {
        let sig_b64 = headers
            .get("X-PBank-Device-Sig")
            .and_then(|v| v.to_str().ok())
            .ok_or_else(|| {
                (
                    StatusCode::UNAUTHORIZED,
                    Json(ApiErrorBody {
                        code: "MISSING_HARDWARE_SIGNATURE",
                        message_dari: "امضای سخت‌افزاری تراکنش ارسال نشده است".into(),
                    }),
                )
            })?;
        let sig_der = BASE64_STD.decode(sig_b64).map_err(|_| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "MALFORMED_HARDWARE_SIGNATURE",
                    message_dari: "قالب امضای سخت‌افزاری معتبر نیست".into(),
                }),
            )
        })?;
        let canonical = build_canonical_transfer_signing_message(
            idem_raw,
            client_ts,
            claims.tb_account_id,
            req.recipient_tb_account_id,
            req.amount_afn,
        );
        verify_der_ecdsa_p256_envelope(spki_der, &canonical, &sig_der).map_err(|e| {
            (
                StatusCode::UNAUTHORIZED,
                Json(ApiErrorBody {
                    code: "INVALID_HARDWARE_SIGNATURE",
                    message_dari: e.to_string(),
                }),
            )
        })?;
        true
    } else {
        false
    };

    // Layer 2: If client supplies RFC 9449 FAPI 2.0 DPoP header, cryptographically verify proof-of-possession
    if let Some(dpop_raw) = headers.get("DPoP").and_then(|v| v.to_str().ok()) {
        let access_tok = headers
            .get(axum::http::header::AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.strip_prefix("Bearer ").or_else(|| v.strip_prefix("bearer ")));
        let verified_dpop = state
            .fapi_dpop
            .verify_proof(
                dpop_raw,
                "POST",
                "/v1/transfers",
                access_tok,
                None,
                Utc::now().timestamp(),
            )
            .await
            .map_err(|e| {
                (
                    StatusCode::UNAUTHORIZED,
                    Json(ApiErrorBody {
                        code: "FAPI2_DPOP_INVALID",
                        message_dari: e.to_string(),
                    }),
                )
            })?;
        if let Some(valkey) = &state.valkey {
            if let Ok(false) = valkey.claim_dpop_jti_once(&verified_dpop.jti, 180).await {
                return Err((
                    StatusCode::UNAUTHORIZED,
                    Json(ApiErrorBody {
                        code: "FAPI2_DPOP_REPLAYED",
                        message_dari: "شناسه DPoP قبلاً در کلاستر مصرف شده است".into(),
                    }),
                ));
            }
        }
    }

    // Layer 4: Evaluate GoRules/ZEN hot-reloadable decision table & Marble real-time velocity guard
    let sender_kyc_u8 = match sender_profile.kyc_tier {
        DabKycTier::Tier1Basic => 1,
        DabKycTier::Tier2Verified => 2,
        DabKycTier::Tier3Corporate => 3,
    };
    let zen_outcome = state
        .zen_rules
        .evaluate(&RuleEvalContext {
            channel: PaymentChannel::P2p,
            kyc_tier: sender_kyc_u8,
            is_premium: sender_profile.is_premium,
            amount_afn: req.amount_afn,
        })
        .await;
    if !zen_outcome.allowed {
        return Err((
            StatusCode::UNPROCESSABLE_ENTITY,
            Json(ApiErrorBody {
                code: "RULES_TABLE_DENIED",
                message_dari: zen_outcome.reason,
            }),
        ));
    }
    let now_unix = Utc::now().timestamp();
    if let Some(valkey) = &state.valkey {
        if let Ok((burst_60s, fanout_1h, _vol_24h)) = valkey
            .record_distributed_velocity(
                claims.tb_account_id,
                req.recipient_tb_account_id,
                req.amount_afn,
                now_unix,
            )
            .await
        {
            if burst_60s > 5 || fanout_1h > 12 {
                return Err((
                    StatusCode::TOO_MANY_REQUESTS,
                    Json(ApiErrorBody {
                        code: "MARBLE_DISTRIBUTED_VELOCITY_BLOCKED",
                        message_dari: "محدودیت سرعت تراکنش در سطح کلاستر فعال شد".into(),
                    }),
                ));
            }
        }
    }
    let velocity_decision = state
        .marble_velocity
        .record_and_evaluate(
            claims.tb_account_id,
            req.recipient_tb_account_id,
            req.amount_afn,
            sender_kyc_u8,
            now_unix,
        )
        .await;
    if !velocity_decision.allowed {
        return Err((
            StatusCode::TOO_MANY_REQUESTS,
            Json(ApiErrorBody {
                code: "MARBLE_VELOCITY_BLOCKED",
                message_dari: "سرعت یا الگوی انتقال‌های اخیر از سقف مجاز ایمنی فراتر رفته است"
                    .into(),
            }),
        ));
    }

    let payload_hash = PostgresStore::hash_request_payload(
        format!(
            "{}:{}:{}:{}",
            claims.tb_account_id, req.recipient_tb_account_id, req.amount_afn, req.memo
        )
        .as_bytes(),
    );

    let idem_scope = format!("transfer:{idempotency_key}");
    if let IdempotencyReservation::Replay(st, cached_body) =
        reserve_idempotency(&state, claims.user_id, &idem_scope, &payload_hash).await?
    {
        return Ok((st, Json(cached_body)));
    }

    // Atomically reserve DAB daily/monthly quota under write lock BEFORE ledger execution
    // so concurrent requests cannot race past daily/monthly KYC spending caps.
    let (reserved_today_before, reserved_month_before, sender_tier) = {
        let mut users = state.users_by_tb_id.write().await;
        let Some(u) = users.get_mut(&claims.tb_account_id) else {
            drop(users);
            release_idempotency(&state, claims.user_id, &idem_scope).await;
            return Err((
                StatusCode::FORBIDDEN,
                Json(ApiErrorBody {
                    code: "SENDER_ACCOUNT_NOT_FOUND",
                    message_dari: "حساب فرستنده یافت نشد".into(),
                }),
            ));
        };
        let before_today = u.spent_today_afn;
        let before_month = u.spent_month_afn;
        u.spent_today_afn = u.spent_today_afn.saturating_add(req.amount_afn);
        u.spent_month_afn = u.spent_month_afn.saturating_add(req.amount_afn);
        (before_today, before_month, u.kyc_tier)
    };

    // Enforce AIB / DAB / FinTRACA sanctions, 500k LCTR, SIM-swap 24h cooling-off & pass-through mule checks
    let now_utc = Utc::now();
    let burst_cutoff = now_utc - chrono::Duration::minutes(15);
    let recent_15m_in: u64 = sender_profile
        .recent_inbounds
        .iter()
        .filter(|(t, _)| *t >= burst_cutoff)
        .map(|(_, amt)| *amt)
        .sum();
    let recent_15m_out: u64 = sender_profile
        .recent_outbounds
        .iter()
        .filter(|(t, _)| *t >= burst_cutoff)
        .map(|(_, amt)| *amt)
        .sum();
    let recipient_label = state
        .users_by_tb_id
        .read()
        .await
        .get(&req.recipient_tb_account_id)
        .map(|u| format!("{} {}", u.full_name_dari, u.pbank_alias))
        .unwrap_or_else(|| format!("account:{}", req.recipient_tb_account_id));
    let afghan_compliance = evaluate_aib_fintraca_transfer(
        req.amount_afn,
        reserved_today_before,
        &recipient_label,
        &req.memo,
        now_utc,
        sender_profile.sim_swap_bound_at,
        recent_15m_in,
        recent_15m_out,
    );
    if !afghan_compliance.allowed {
        if let Some(u) = state.users_by_tb_id.write().await.get_mut(&claims.tb_account_id) {
            u.spent_today_afn = u.spent_today_afn.saturating_sub(req.amount_afn);
            u.spent_month_afn = u.spent_month_afn.saturating_sub(req.amount_afn);
        }
        release_idempotency(&state, claims.user_id, &idem_scope).await;
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "AFGHAN_COMPLIANCE_BLOCKED",
                message_dari: afghan_compliance
                    .message_dari
                    .unwrap_or_else(|| "تراکنش توسط سامانه انطباق و ضدتقلب مسدود شد".into()),
            }),
        ));
    }
    if afghan_compliance.requires_lctr_500k || afghan_compliance.requires_str {
        tracing::warn!(
            user_id = %claims.user_id,
            amount_afn = req.amount_afn,
            lctr_500k = afghan_compliance.requires_lctr_500k,
            str_required = afghan_compliance.requires_str,
            flags = ?afghan_compliance.risk_flags,
            "FinTRACA statutory compliance report queued (10-year retention)"
        );
    }

    let velocity = if let Some(valkey) = &state.valkey {
        valkey
            .increment_hourly_transfer_velocity(claims.user_id)
            .await
            .unwrap_or(1)
    } else {
        1
    };

    let _ = state.ledger.ensure_account(req.recipient_tb_account_id, 0).await;
    let recipient_user_id = req.recipient_user_id.unwrap_or_else(Uuid::now_v7);

    let cmd = InitiateTransferCommand {
        idempotency_key,
        sender_user_id: claims.user_id,
        sender_tb_account_id: claims.tb_account_id,
        recipient_user_id,
        recipient_tb_account_id: req.recipient_tb_account_id,
        amount_afn: req.amount_afn,
        memo: req.memo.clone(),
        recipient_is_new: req.recipient_is_new,
        device_attested,
        compliance_ctx: ComplianceContext {
            tier: sender_tier,
            spent_today_afn: reserved_today_before,
            spent_month_afn: reserved_month_before,
            recipient_is_new: req.recipient_is_new,
            device_attested,
            velocity_last_hour: velocity,
        },
    };

    let (receipt, outbox_event) = match state.transfers.initiate_p2p_transfer(cmd).await {
        Ok(res) => res,
        Err(e) => {
            // Roll back reserved DAB quota and release in-progress idempotency slot
            if let Some(u) = state.users_by_tb_id.write().await.get_mut(&claims.tb_account_id) {
                u.spent_today_afn = u.spent_today_afn.saturating_sub(req.amount_afn);
                u.spent_month_afn = u.spent_month_afn.saturating_sub(req.amount_afn);
            }
            release_idempotency(&state, claims.user_id, &idem_scope).await;
            return Err((
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "TRANSFER_REJECTED",
                    message_dari: e.to_string(),
                }),
            ));
        }
    };

    state.transfer_owners.write().await.insert(
        receipt.transfer_id,
        (claims.user_id, claims.tb_account_id, req.amount_afn),
    );
    {
        let mut users = state.users_by_tb_id.write().await;
        if let Some(sender) = users.get_mut(&claims.tb_account_id) {
            sender.recent_outbounds.push((now_utc, req.amount_afn));
            sender.recent_outbounds.retain(|(t, _)| *t >= burst_cutoff);
        }
        if let Some(recipient) = users.get_mut(&req.recipient_tb_account_id) {
            recipient.recent_inbounds.push((now_utc, req.amount_afn));
            recipient.recent_inbounds.retain(|(t, _)| *t >= burst_cutoff);
        }
    }

    let receipt_json = serde_json::to_value(&receipt).unwrap_or_default();
    if let Some(pg) = &state.pg {
        let _ = pg
            .record_transfer_with_outbox(
                claims.user_id,
                idempotency_key,
                "/v1/transfers",
                &payload_hash,
                receipt.transfer_id,
                receipt.tb_transfer_id,
                recipient_user_id,
                req.amount_afn as i64,
                &req.memo,
                i16::from(receipt.aml_risk_score),
                201,
                &receipt_json,
                &outbox_event.topic,
                &outbox_event.payload,
                receipt.undo_expires_at,
            )
            .await;
    }

    complete_idempotency(
        &state,
        claims.user_id,
        &idem_scope,
        payload_hash,
        StatusCode::CREATED,
        receipt_json.clone(),
    )
    .await;

    let _ = state.realtime_tx.send(TenantRealtimeEnvelope {
        target_user_ids: vec![claims.user_id, recipient_user_id],
        topic: outbox_event.topic,
        payload: outbox_event.payload,
    });

    Ok((StatusCode::CREATED, Json(receipt_json)))
}

async fn undo_transfer(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(transfer_id): Path<Uuid>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;

    let (owner_user_id, owner_tb_id, amount_afn) = state
        .transfer_owners
        .read()
        .await
        .get(&transfer_id)
        .copied()
        .ok_or_else(|| {
            (
                StatusCode::NOT_FOUND,
                Json(ApiErrorBody {
                    code: "TRANSFER_NOT_FOUND",
                    message_dari: "تراکنش مورد نظر یافت نشد".into(),
                }),
            )
        })?;

    if owner_user_id != claims.user_id {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "UNDO_FORBIDDEN",
                message_dari: "فقط فرستنده تراکنش مجاز به لغو آن است".into(),
            }),
        ));
    }

    if let Some(valkey) = &state.valkey {
        if let Ok(false) = valkey.acquire_undo_transition_lock(transfer_id).await {
            return Err((
                StatusCode::CONFLICT,
                Json(ApiErrorBody {
                    code: "UNDO_TRANSITION_LOCKED",
                    message_dari: "تراکنش در حال تسویه یا لغو است؛ لحظه‌ای صبر کنید".into(),
                }),
            ));
        }
    }

    let outbox_event = state.transfers.undo_transfer(transfer_id).await.map_err(|e| {
        (
            StatusCode::CONFLICT,
            Json(ApiErrorBody {
                code: "UNDO_FAILED",
                message_dari: e.to_string(),
            }),
        )
    })?;

    {
        let mut users = state.users_by_tb_id.write().await;
        if let Some(u) = users.get_mut(&owner_tb_id) {
            u.spent_today_afn = u.spent_today_afn.saturating_sub(amount_afn);
            u.spent_month_afn = u.spent_month_afn.saturating_sub(amount_afn);
        }
    }

    if let Some(pg) = &state.pg {
        let _ = pg
            .mark_transfer_voided_with_outbox(
                claims.user_id,
                transfer_id,
                &outbox_event.topic,
                &outbox_event.payload,
            )
            .await;
    }

    let _ = state.realtime_tx.send(TenantRealtimeEnvelope {
        target_user_ids: vec![claims.user_id],
        topic: outbox_event.topic,
        payload: outbox_event.payload,
    });

    Ok((
        StatusCode::OK,
        Json(serde_json::json!({
            "transfer_id": transfer_id,
            "status": "VOIDED",
            "message_dari": "انتقال پول با موفقیت لغو شد و مبلغ به موجودی شما برگشت",
        })),
    ))
}

async fn topup_quote(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<TopUpRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let is_platinum = match state.token_signer.extract_from_headers(&headers) {
        Ok(claims) => state
            .users_by_tb_id
            .read()
            .await
            .get(&claims.tb_account_id)
            .map(|u| u.is_premium)
            .unwrap_or(false),
        Err(_) => false,
    };

    let (normalized_phone, quote) = quote_mobile_topup(&req.phone, req.amount_afn, is_platinum)
        .map_err(|e| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "INVALID_TOPUP_REQUEST",
                    message_dari: e.to_string(),
                }),
            )
        })?;
    Ok(Json(serde_json::json!({
        "phone": normalized_phone,
        "carrier_dari": quote.carrier.dari_name(),
        "quote": quote,
    })))
}

async fn execute_topup(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<TopUpRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let account_mutex = acquire_account_lock(&state, claims.tb_account_id).await;
    let _account_guard = account_mutex.lock().await;
    let idem_raw = headers
        .get("Idempotency-Key")
        .and_then(|v| v.to_str().ok())
        .filter(|s| !s.trim().is_empty())
        .ok_or_else(|| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "MISSING_IDEMPOTENCY_KEY",
                    message_dari: "کلید یکتای Idempotency-Key برای خرید کریدت الزامی است".into(),
                }),
            )
        })?;
    let payload_hash = PostgresStore::hash_request_payload(
        format!("topup:{}:{}:{}", claims.tb_account_id, req.phone, req.amount_afn).as_bytes(),
    );
    let idem_scope = format!("topup:{idem_raw}");
    if let IdempotencyReservation::Replay(st, cached) =
        reserve_idempotency(&state, claims.user_id, &idem_scope, &payload_hash).await?
    {
        return Ok((st, Json(cached)));
    }

    let is_platinum = state
        .users_by_tb_id
        .read()
        .await
        .get(&claims.tb_account_id)
        .map(|u| u.is_premium)
        .unwrap_or(false);

    let receipt = match state
        .utilities
        .execute_mobile_topup(claims.tb_account_id, &req.phone, req.amount_afn, is_platinum)
        .await
    {
        Ok(r) => r,
        Err(e) => {
            release_idempotency(&state, claims.user_id, &idem_scope).await;
            return Err((
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "TOPUP_FAILED",
                    message_dari: e.to_string(),
                }),
            ));
        }
    };
    let body = serde_json::to_value(&receipt).unwrap_or_default();
    complete_idempotency(
        &state,
        claims.user_id,
        &idem_scope,
        payload_hash,
        StatusCode::CREATED,
        body.clone(),
    )
    .await;
    Ok((StatusCode::CREATED, Json(body)))
}

async fn breshna_quote(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<BreshnaRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let is_premium_or_platinum = match state.token_signer.extract_from_headers(&headers) {
        Ok(claims) => state
            .users_by_tb_id
            .read()
            .await
            .get(&claims.tb_account_id)
            .map(|u| u.is_premium)
            .unwrap_or(false),
        Err(_) => false,
    };

    let quote = quote_breshna_payment(
        &req.meter_number,
        req.bill_amount_afn,
        is_premium_or_platinum,
    )
    .map_err(|e| {
        (
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "INVALID_BRESHNA_METER",
                message_dari: e.to_string(),
            }),
        )
    })?;
    Ok(Json(quote))
}

async fn execute_breshna(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<BreshnaRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let account_mutex = acquire_account_lock(&state, claims.tb_account_id).await;
    let _account_guard = account_mutex.lock().await;
    let idem_raw = headers
        .get("Idempotency-Key")
        .and_then(|v| v.to_str().ok())
        .filter(|s| !s.trim().is_empty())
        .ok_or_else(|| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "MISSING_IDEMPOTENCY_KEY",
                    message_dari: "کلید یکتای Idempotency-Key برای پرداخت بل برق الزامی است".into(),
                }),
            )
        })?;
    let payload_hash = PostgresStore::hash_request_payload(
        format!(
            "breshna:{}:{}:{}",
            claims.tb_account_id, req.meter_number, req.bill_amount_afn
        )
        .as_bytes(),
    );
    let idem_scope = format!("breshna:{idem_raw}");
    if let IdempotencyReservation::Replay(st, cached) =
        reserve_idempotency(&state, claims.user_id, &idem_scope, &payload_hash).await?
    {
        return Ok((st, Json(cached)));
    }

    let is_premium_or_platinum = state
        .users_by_tb_id
        .read()
        .await
        .get(&claims.tb_account_id)
        .map(|u| u.is_premium)
        .unwrap_or(false);

    let receipt = match state
        .utilities
        .execute_breshna_payment(
            claims.tb_account_id,
            &req.meter_number,
            req.bill_amount_afn,
            is_premium_or_platinum,
        )
        .await
    {
        Ok(r) => r,
        Err(e) => {
            release_idempotency(&state, claims.user_id, &idem_scope).await;
            return Err((
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "BRESHNA_FAILED",
                    message_dari: e.to_string(),
                }),
            ));
        }
    };
    let body = serde_json::to_value(&receipt).unwrap_or_default();
    complete_idempotency(
        &state,
        claims.user_id,
        &idem_scope,
        payload_hash,
        StatusCode::CREATED,
        body.clone(),
    )
    .await;
    Ok((StatusCode::CREATED, Json(body)))
}

async fn start_kyc_session(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<StartKycRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let (id, submission) = KycApplicationService::start_session(req.doc_type);
    state
        .kyc_sessions
        .write()
        .await
        .insert(id, (claims.user_id, submission.clone()));
    Ok((
        StatusCode::CREATED,
        Json(serde_json::json!({
            "submission_id": id,
            "submission": submission,
        })),
    ))
}

async fn attach_kyc_evidence(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(submission_id): Path<Uuid>,
    Json(req): Json<AttachKycEvidenceRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let mut sessions = state.kyc_sessions.write().await;
    let (owner_id, submission) = sessions.get_mut(&submission_id).ok_or_else(|| {
        (
            StatusCode::NOT_FOUND,
            Json(ApiErrorBody {
                code: "KYC_SESSION_NOT_FOUND",
                message_dari: "پرونده احراز هویت یافت نشد".into(),
            }),
        )
    })?;

    if *owner_id != claims.user_id {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "KYC_FORBIDDEN",
                message_dari: "دسترسی به پرونده کاربر دیگر مجاز نیست".into(),
            }),
        ));
    }

    let sha256_hex = req.evidence.sha256_hex.clone();
    let stage_slug = format!("{:?}", req.stage).to_ascii_lowercase();
    let ticket = KycApplicationService::verify_and_issue_upload_ticket(
        submission_id,
        submission,
        req.stage,
        req.evidence,
    )
    .map_err(|e| {
        (
            StatusCode::UNPROCESSABLE_ENTITY,
            Json(ApiErrorBody {
                code: "KYC_FORENSIC_REJECTED",
                message_dari: e.to_string(),
            }),
        )
    })?;

    let presigned = state
        .kyc_vault
        .sign_forensic_put_url(submission_id, &stage_slug, &sha256_hex, Utc::now())
        .ok();

    Ok(Json(serde_json::json!({
        "upload_ticket": ticket,
        "presigned_vault": presigned,
        "next_stage": submission.current_stage,
    })))
}

async fn submit_kyc_session(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(submission_id): Path<Uuid>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let mut sessions = state.kyc_sessions.write().await;
    let (owner_id, submission) = sessions.get_mut(&submission_id).ok_or_else(|| {
        (
            StatusCode::NOT_FOUND,
            Json(ApiErrorBody {
                code: "KYC_SESSION_NOT_FOUND",
                message_dari: "پرونده احراز هویت یافت نشد".into(),
            }),
        )
    })?;

    if *owner_id != claims.user_id {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "KYC_FORBIDDEN",
                message_dari: "دسترسی غیرمجاز به پرونده احراز هویت".into(),
            }),
        ));
    }

    submission.submit_for_review().map_err(|e| {
        (
            StatusCode::UNPROCESSABLE_ENTITY,
            Json(ApiErrorBody {
                code: "KYC_INCOMPLETE",
                message_dari: e.to_string(),
            }),
        )
    })?;

    Ok(Json(serde_json::json!({
        "submission_id": submission_id,
        "status": submission.status,
    })))
}

async fn link_white_card(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<LinkWhiteCardRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let card_bucket = format!("card_bind:{}", claims.user_id);
    if let Err(retry_secs) = state
        .credential_lockout
        .read()
        .await
        .check_allowed(&card_bucket, Utc::now())
    {
        return Err((
            StatusCode::TOO_MANY_REQUESTS,
            Json(ApiErrorBody {
                code: "CARDING_VELOCITY_LOCKOUT",
                message_dari: format!(
                    "به دلیل تلاش‌های ناموفق متوالی ثبت کارت، دسترسی تا {retry_secs} ثانیه محدود شد"
                ),
            }),
        ));
    }
    let profile = match WhiteCardApplicationService::link_white_card(&req.pan, &req.pin) {
        Ok(p) => {
            state
                .credential_lockout
                .write()
                .await
                .record_success(&card_bucket);
            p
        }
        Err(e) => {
            state
                .credential_lockout
                .write()
                .await
                .record_failure(&card_bucket, Utc::now());
            return Err((
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "WHITE_CARD_INVALID",
                    message_dari: e.to_string(),
                }),
            ));
        }
    };
    let clean_pan: String = req.pan.chars().filter(|c| c.is_ascii_digit()).collect();
    let pan_hash = hex::encode(Sha256::digest(clean_pan.as_bytes()));
    {
        let mut bound_pans = state.bound_card_pan_hashes.write().await;
        if !bound_pans.insert(pan_hash) {
            return Err((
                StatusCode::CONFLICT,
                Json(ApiErrorBody {
                    code: "CARD_ALREADY_BOUND",
                    message_dari: "این کارت سفید قبلاً به یک حساب متصل شده و قابل ثبت مجدد نیست"
                        .into(),
                }),
            ));
        }
    }
    state
        .white_cards
        .write()
        .await
        .insert(profile.card_id, (claims.user_id, profile.clone()));
    Ok((StatusCode::CREATED, Json(profile)))
}

async fn freeze_white_card(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(card_id): Path<Uuid>,
    Json(req): Json<FreezeWhiteCardRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let mut cards = state.white_cards.write().await;
    let (owner_id, card) = cards.get_mut(&card_id).ok_or_else(|| {
        (
            StatusCode::NOT_FOUND,
            Json(ApiErrorBody {
                code: "CARD_NOT_FOUND",
                message_dari: "کارت سفید یافت نشد".into(),
            }),
        )
    })?;
    if *owner_id != claims.user_id {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "CARD_FORBIDDEN",
                message_dari: "دسترسی به کارت کاربر دیگر مجاز نیست".into(),
            }),
        ));
    }
    let status = WhiteCardApplicationService::set_freeze_state(card, req.freeze).map_err(|e| {
        (
            StatusCode::CONFLICT,
            Json(ApiErrorBody {
                code: "CARD_STATUS_LOCKED",
                message_dari: e.to_string(),
            }),
        )
    })?;
    Ok(Json(serde_json::json!({ "card_id": card_id, "status": status })))
}

async fn claim_rewards_vault(
    State(state): State<AppState>,
    headers: HeaderMap,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let account_mutex = acquire_account_lock(&state, claims.tb_account_id).await;
    let _account_guard = account_mutex.lock().await;
    let idem_raw = headers
        .get("Idempotency-Key")
        .and_then(|v| v.to_str().ok())
        .filter(|s| !s.trim().is_empty())
        .unwrap_or("default-claim");
    let payload_hash = PostgresStore::hash_request_payload(
        format!("rewards_claim:{}:{}", claims.tb_account_id, idem_raw).as_bytes(),
    );
    let idem_scope = format!("rewards:{idem_raw}");
    if let IdempotencyReservation::Replay(st, cached) =
        reserve_idempotency(&state, claims.user_id, &idem_scope, &payload_hash).await?
    {
        return Ok((st, Json(cached)));
    }

    // Snapshot & zero claimable vault under short write lock; release lock BEFORE ledger IO
    let (prev_rewards, mut working_rewards) = {
        let mut users = state.users_by_tb_id.write().await;
        let Some(user) = users.get_mut(&claims.tb_account_id) else {
            drop(users);
            release_idempotency(&state, claims.user_id, &idem_scope).await;
            return Err((
                StatusCode::NOT_FOUND,
                Json(ApiErrorBody {
                    code: "USER_NOT_FOUND",
                    message_dari: "حساب کاربری یافت نشد".into(),
                }),
            ));
        };
        let snapshot = user.rewards.clone();
        let working = user.rewards.clone();
        user.rewards.claimable_vault_afn = 0;
        (snapshot, working)
    };

    let receipt = match state
        .rewards
        .execute_instant_claim(claims.tb_account_id, &mut working_rewards)
        .await
    {
        Ok(r) => r,
        Err(e) => {
            if let Some(user) = state.users_by_tb_id.write().await.get_mut(&claims.tb_account_id) {
                user.rewards = prev_rewards;
            }
            release_idempotency(&state, claims.user_id, &idem_scope).await;
            return Err((
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "REWARDS_CLAIM_FAILED",
                    message_dari: e.to_string(),
                }),
            ));
        }
    };

    if let Some(user) = state.users_by_tb_id.write().await.get_mut(&claims.tb_account_id) {
        user.rewards = working_rewards;
    }

    let body = serde_json::to_value(&receipt).unwrap_or_default();
    complete_idempotency(
        &state,
        claims.user_id,
        &idem_scope,
        payload_hash,
        StatusCode::OK,
        body.clone(),
    )
    .await;
    Ok((StatusCode::OK, Json(body)))
}

async fn list_premium_plans() -> impl IntoResponse {
    let plans = [
        PremiumPlan::Monthly,
        PremiumPlan::QuarterlyDecoy,
        PremiumPlan::SixMonth,
        PremiumPlan::Annual,
    ]
    .into_iter()
    .map(|p| {
        serde_json::json!({
            "plan": p,
            "price_afn": p.price_afn(),
            "duration_days": p.duration_days(),
            "recommended_anchor": p.is_recommended_anchor(),
        })
    })
    .collect::<Vec<_>>();

    Json(serde_json::json!({
        "plans": plans,
        "entitlements": PremiumEntitlements::full_platinum(Some("@pioneer".into())),
    }))
}

async fn activate_premium_plan(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<ActivatePremiumRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let account_mutex = acquire_account_lock(&state, claims.tb_account_id).await;
    let _account_guard = account_mutex.lock().await;
    let idem_raw = headers
        .get("Idempotency-Key")
        .and_then(|v| v.to_str().ok())
        .filter(|s| !s.trim().is_empty())
        .ok_or_else(|| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "MISSING_IDEMPOTENCY_KEY",
                    message_dari: "کلید یکتای Idempotency-Key برای فعال‌سازی پریمیوم الزامی است"
                        .into(),
                }),
            )
        })?;
    let payload_hash = PostgresStore::hash_request_payload(
        format!(
            "premium:{}:{:?}:{:?}",
            claims.tb_account_id, req.plan, req.requested_alias
        )
        .as_bytes(),
    );
    let idem_scope = format!("premium:{idem_raw}");
    if let IdempotencyReservation::Replay(st, cached) =
        reserve_idempotency(&state, claims.user_id, &idem_scope, &payload_hash).await?
    {
        return Ok((st, Json(cached)));
    }

    let receipt = match state
        .premium
        .activate_plan(claims.tb_account_id, req.plan, req.requested_alias.clone())
        .await
    {
        Ok(r) => r,
        Err(e) => {
            release_idempotency(&state, claims.user_id, &idem_scope).await;
            return Err((
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "PREMIUM_ACTIVATION_FAILED",
                    message_dari: e.to_string(),
                }),
            ));
        }
    };

    if let Some(u) = state.users_by_tb_id.write().await.get_mut(&claims.tb_account_id) {
        u.is_premium = true;
        if let Some(alias) = &receipt.entitlements.custom_pbank_alias {
            u.pbank_alias = alias.clone();
        }
    }

    let body = serde_json::to_value(&receipt).unwrap_or_default();
    complete_idempotency(
        &state,
        claims.user_id,
        &idem_scope,
        payload_hash,
        StatusCode::CREATED,
        body.clone(),
    )
    .await;
    Ok((StatusCode::CREATED, Json(body)))
}

async fn realtime_ws_handler(
    ws: WebSocketUpgrade,
    headers: HeaderMap,
    Query(query): Query<WsQuery>,
    State(state): State<AppState>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = if let Some(tok) = query.token {
        if is_production_env() {
            return Err((
                StatusCode::UNAUTHORIZED,
                Json(ApiErrorBody {
                    code: "WS_QUERY_TOKEN_FORBIDDEN",
                    message_dari: "ارسال توکن در نشانی وب‌سوکت در محیط عملیاتی مجاز نیست".into(),
                }),
            ));
        }
        state.token_signer.verify_token(&tok).map_err(|msg| {
            (
                StatusCode::UNAUTHORIZED,
                Json(ApiErrorBody {
                    code: "WS_UNAUTHORIZED",
                    message_dari: msg.to_string(),
                }),
            )
        })?
    } else {
        require_auth(&state, &headers)?
    };

    let user_id = claims.user_id;
    Ok(ws.on_upgrade(move |socket| handle_ws_connection(socket, state, user_id)))
}

async fn handle_ws_connection(mut socket: WebSocket, state: AppState, user_id: Uuid) {
    let mut rx = state.realtime_tx.subscribe();
    while let Ok(env) = rx.recv().await {
        // Strict tenant isolation: only deliver events addressed to this authenticated user
        if !env.target_user_ids.contains(&user_id) {
            continue;
        }
        if let Ok(event_json) = serde_json::to_string(&serde_json::json!({
            "topic": env.topic,
            "payload": env.payload,
        })) {
            if socket.send(Message::Text(event_json.into())).await.is_err() {
                break;
            }
        }
    }
}

/// Layer 8 & 10 Middleware: Coraza/CrowdSec WAF inspection + OpenTelemetry W3C `traceparent` propagation.
async fn waf_and_otel_middleware(
    State(state): State<AppState>,
    req: Request,
    next: Next,
) -> impl IntoResponse {
    let trace_ctx = W3cTraceContext::from_headers_or_new(req.headers());
    let client_ip = req
        .headers()
        .get("x-forwarded-for")
        .and_then(|v| v.to_str().ok())
        .and_then(|s| s.split(',').next())
        .map(str::trim)
        .unwrap_or("direct");
    let user_agent = req
        .headers()
        .get(axum::http::header::USER_AGENT)
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    let path_and_query = req
        .uri()
        .path_and_query()
        .map(|pq| pq.as_str())
        .unwrap_or("/");

    let started = std::time::Instant::now();
    let span_path = path_and_query.to_string();
    if let Some(valkey) = &state.valkey {
        if let Ok(true) = valkey.check_or_strike_waf_ip(client_ip, false).await {
            state
                .metrics
                .waf_blocked_requests_total
                .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
            let mut resp = (
                StatusCode::FORBIDDEN,
                Json(ApiErrorBody {
                    code: "WAF_CLUSTER_QUARANTINE",
                    message_dari: "نشانی IP موقتاً توسط سیستم دفاعی کلاستر مسدود شده است".into(),
                }),
            )
                .into_response();
            if let Ok(val) = HeaderValue::from_str(&trace_ctx.to_traceparent_header()) {
                resp.headers_mut().insert("traceparent", val);
            }
            return resp;
        }
    }

    if let Err(err) = state
        .waf_guard
        .inspect_request(client_ip, path_and_query, user_agent, Utc::now().timestamp())
        .await
    {
        if let Some(valkey) = &state.valkey {
            let _ = valkey.check_or_strike_waf_ip(client_ip, true).await;
        }
        state
            .metrics
            .waf_blocked_requests_total
            .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
        let mut resp = (
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "WAF_BLOCKED",
                message_dari: err.to_string(),
            }),
        )
            .into_response();
        if let Ok(val) = HeaderValue::from_str(&trace_ctx.to_traceparent_header()) {
            resp.headers_mut().insert("traceparent", val);
        }
        return resp;
    }

    let mut response = next.run(req).await;
    if let Ok(val) = HeaderValue::from_str(&trace_ctx.to_traceparent_header()) {
        response.headers_mut().insert("traceparent", val);
    }
    let elapsed_ms = started.elapsed().as_millis() as u64;
    let exporter = state.connectors.observability.clone();
    let trace_clone = trace_ctx.clone();
    tokio::spawn(async move {
        let _ = exporter
            .export_otlp_span(&trace_clone, &span_path, elapsed_ms)
            .await;
    });
    response
}

#[derive(Debug, Deserialize)]
struct Iso8583EchoRequest {
    stan: String,
    terminal_id: String,
    amount_puls: Option<u64>,
}

async fn rails_iso8583_echo(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<Iso8583EchoRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let _claims = require_auth(&state, &headers)?;
    let now = Utc::now();
    let best_rail = state
        .rail_router
        .select_best_rail(RailGroup::AfPayCard, now.timestamp())
        .await
        .map_err(|e| {
            (
                StatusCode::SERVICE_UNAVAILABLE,
                Json(ApiErrorBody {
                    code: "NO_HEALTHY_RAIL",
                    message_dari: e.to_string(),
                }),
            )
        })?;

    let mut msg = Iso8583Message::new("0800").map_err(|e| {
        (
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "INVALID_MTI",
                message_dari: e.to_string(),
            }),
        )
    })?;
    let stan_padded = format!("{:0>6}", req.stan.chars().take(6).collect::<String>());
    let tid_padded = format!("{:0<8}", req.terminal_id.chars().take(8).collect::<String>());
    let amt_padded = format!("{:012}", req.amount_puls.unwrap_or(0));
    let _ = msg.set_field(3, "990000");
    let _ = msg.set_field(4, amt_padded);
    let _ = msg.set_field(7, now.format("%m%d%H%M%S").to_string());
    let _ = msg.set_field(11, stan_padded);
    let _ = msg.set_field(39, "00");
    let _ = msg.set_field(41, tid_padded);
    let _ = msg.set_field(49, ISO4217_AFN_NUMERIC);

    let wire = msg.to_wire_bytes().map_err(|e| {
        (
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "ISO8583_ENCODE_FAILED",
                message_dari: e.to_string(),
            }),
        )
    })?;
    let started = std::time::Instant::now();
    let (live_tcp_dispatched, roundtrip) = if state.connectors.afpay_tcp.is_configured() {
        match state.connectors.afpay_tcp.exchange_message(&msg).await {
            Ok(resp_msg) => (true, resp_msg),
            Err(err) => {
                state
                    .rail_router
                    .record_outcome(
                        &best_rail.rail_id,
                        false,
                        started.elapsed().as_millis() as f64,
                        now.timestamp(),
                    )
                    .await;
                state
                    .metrics
                    .rail_failovers_total
                    .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                return Err((
                    StatusCode::BAD_GATEWAY,
                    Json(ApiErrorBody {
                        code: "AFPAY_SWITCH_ERROR",
                        message_dari: err.to_string(),
                    }),
                ));
            }
        }
    } else {
        let parsed = Iso8583Message::from_wire_bytes(&wire).map_err(|e| {
            (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(ApiErrorBody {
                    code: "ISO8583_DECODE_FAILED",
                    message_dari: e.to_string(),
                }),
            )
        })?;
        (false, parsed)
    };
    state
        .rail_router
        .record_outcome(
            &best_rail.rail_id,
            true,
            started.elapsed().as_millis().max(1) as f64,
            now.timestamp(),
        )
        .await;

    Ok(Json(serde_json::json!({
        "selected_rail": best_rail.rail_id,
        "live_tcp_dispatched": live_tcp_dispatched,
        "wire_hex": hex::encode(&wire),
        "wire_bytes": wire.len(),
        "parsed": roundtrip,
    })))
}

#[derive(Debug, Deserialize)]
struct Pacs008Request {
    creditor_name: String,
    creditor_iban: String,
    creditor_bic: String,
    amount_afn: u64,
    remittance_info: String,
}

async fn rails_build_pacs008(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<Pacs008Request>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let user = state
        .users_by_tb_id
        .read()
        .await
        .get(&claims.tb_account_id)
        .cloned()
        .ok_or_else(|| {
            (
                StatusCode::NOT_FOUND,
                Json(ApiErrorBody {
                    code: "USER_NOT_FOUND",
                    message_dari: "حساب کاربری یافت نشد".into(),
                }),
            )
        })?;

    let kyc_tier_u8 = match user.kyc_tier {
        DabKycTier::Tier1Basic => 1,
        DabKycTier::Tier2Verified => 2,
        DabKycTier::Tier3Corporate => 3,
    };
    let rule_eval = state
        .zen_rules
        .evaluate(&RuleEvalContext {
            channel: PaymentChannel::Rtgs,
            kyc_tier: kyc_tier_u8,
            is_premium: user.is_premium,
            amount_afn: req.amount_afn,
        })
        .await;
    let now = Utc::now();
    let best_rail = state
        .rail_router
        .select_best_rail(RailGroup::DabInterbank, now.timestamp())
        .await
        .map_err(|e| {
            (
                StatusCode::SERVICE_UNAVAILABLE,
                Json(ApiErrorBody {
                    code: "NO_HEALTHY_INTERBANK_RAIL",
                    message_dari: e.to_string(),
                }),
            )
        })?;

    let uetr = Uuid::now_v7().to_string();
    let msg_id = format!("PBANK-RTGS-{}", Uuid::now_v7().simple());
    let saga = state
        .sagas
        .start_or_resume(
            SagaKind::InterbankRtgs,
            msg_id.clone(),
            claims.tb_account_id,
            req.amount_afn,
            best_rail.rail_id.clone(),
            45,
        )
        .await;

    let xml = build_iso20022_pacs008_xml(&Pacs008TransferInstruction {
        msg_id: msg_id.clone(),
        end_to_end_id: format!("E2E-{}", saga.saga_id.simple()),
        uetr_uuid: uetr,
        debtor_name: user.full_name_dari,
        debtor_iban: user.afghan_iban,
        creditor_name: req.creditor_name,
        creditor_iban: req.creditor_iban,
        creditor_bic: req.creditor_bic,
        amount_afn: req.amount_afn,
        remittance_info: req.remittance_info,
        created_at: now,
    })
    .map_err(|e| {
        (
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "ISO20022_INVALID",
                message_dari: e.to_string(),
            }),
        )
    })?;

    if let Some(pg) = &state.pg {
        let steps_json = serde_json::to_value(&saga.steps).unwrap_or_default();
        let _ = pg
            .upsert_durable_saga(
                saga.saga_id,
                "interbank_rtgs",
                &saga.idempotency_key,
                saga.owner_tb_account_id,
                saga.amount_afn as i64,
                &saga.rail_name,
                "started",
                saga.ledger_transfer_id,
                saga.compensation_transfer_id,
                saga.lease_expires_at,
                &steps_json,
            )
            .await;
    }

    let rtgs_ack = if state.connectors.dab_rtgs.is_configured() {
        Some(
            state
                .connectors
                .dab_rtgs
                .submit_pacs008_xml(&xml, &msg_id)
                .await
                .map_err(|e| {
                    (
                        StatusCode::BAD_GATEWAY,
                        Json(ApiErrorBody {
                            code: "DAB_RTGS_GATEWAY_ERROR",
                            message_dari: e.to_string(),
                        }),
                    )
                })?,
        )
    } else {
        None
    };

    let ch_exporter = state.connectors.observability.clone();
    let olap_row = ClickHouseLedgerEventRow {
        event_id: saga.saga_id.to_string(),
        occurred_at: now.format("%Y-%m-%d %H:%M:%S%.3f").to_string(),
        trace_id: W3cTraceContext::from_headers_or_new(&headers).trace_id,
        channel: "rtgs".into(),
        rail_id: best_rail.rail_id.clone(),
        sender_tb_id: claims.tb_account_id,
        recipient_tb_id: 0,
        amount_puls: req.amount_afn.saturating_mul(PULS_PER_AFN),
        fee_puls: rule_eval.fee_afn.saturating_mul(PULS_PER_AFN),
        currency: "AFN".into(),
        kyc_tier: kyc_tier_u8,
        aml_risk_score: 0,
        saga_state: "started".into(),
    };
    tokio::spawn(async move {
        let _ = ch_exporter.insert_clickhouse_ledger_event(&olap_row).await;
    });

    Ok(Json(serde_json::json!({
        "saga_id": saga.saga_id,
        "selected_rail": best_rail.rail_id,
        "rtgs_live_ack": rtgs_ack,
        "rules_evaluation": rule_eval,
        "pacs008_xml": xml,
    })))
}

async fn list_user_notifications(
    State(state): State<AppState>,
    headers: HeaderMap,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let list = state.notifications.list_for_user(claims.user_id).await;
    Ok(Json(serde_json::json!({ "notifications": list })))
}

#[derive(Debug, Deserialize)]
struct CreateTicketRequest {
    category: TicketCategory,
    subject: String,
    message: String,
    linked_transfer_id: Option<Uuid>,
}

async fn create_support_ticket(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<CreateTicketRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let ticket = state
        .support_desk
        .open_ticket(
            claims.user_id,
            claims.tb_account_id,
            req.category,
            req.subject,
            req.message,
            req.linked_transfer_id,
        )
        .await
        .map_err(|msg| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "INVALID_SUPPORT_TICKET",
                    message_dari: msg.to_string(),
                }),
            )
        })?;
    if let Some(pg) = &state.pg {
        let msgs_json = serde_json::to_value(&ticket.messages).unwrap_or_default();
        let _ = pg
            .upsert_support_ticket(
                ticket.ticket_id,
                ticket.user_id,
                ticket.tb_account_id,
                &format!("{:?}", ticket.category),
                &ticket.subject,
                ticket.linked_transfer_id,
                "open",
                &msgs_json,
            )
            .await;
    }
    Ok((StatusCode::CREATED, Json(ticket)))
}

async fn list_support_tickets(
    State(state): State<AppState>,
    headers: HeaderMap,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let claims = require_auth(&state, &headers)?;
    let tickets = state.support_desk.list_for_user(claims.user_id).await;
    Ok(Json(serde_json::json!({ "tickets": tickets })))
}

fn require_admin(
    state: &AppState,
    headers: &HeaderMap,
    predicate: fn(PBankRole) -> bool,
) -> Result<crate::platform::fapi_iam::AdminPrincipal, (StatusCode, Json<ApiErrorBody>)> {
    state
        .admin_auth
        .authorize_headers(headers, predicate)
        .map_err(|(status, msg)| {
            (
                status,
                Json(ApiErrorBody {
                    code: "ADMIN_FORBIDDEN",
                    message_dari: msg.to_string(),
                }),
            )
        })
}

async fn record_admin_audit(
    state: &AppState,
    admin: &crate::platform::fapi_iam::AdminPrincipal,
    action: &str,
    target: &str,
    reason: &str,
) {
    state
        .metrics
        .admin_actions_total
        .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    let payload_entry = serde_json::json!({
        "audit_id": Uuid::now_v7(),
        "admin_id": admin.admin_id,
        "admin_email": admin.email,
        "admin_role": admin.role,
        "action": action,
        "target": target,
        "reason": reason,
        "recorded_at": Utc::now(),
    });
    if let Some(pg) = &state.pg {
        let raw_bytes = serde_json::to_vec(&payload_entry).unwrap_or_default();
        let _ = pg
            .append_admin_backoffice_audit(
                admin.admin_id,
                &admin.email,
                &format!("{:?}", admin.role),
                action,
                target,
                reason,
                &raw_bytes,
                None,
            )
            .await;
    }
    let mut trail = state.admin_audit_trail.write().await;
    trail.push(payload_entry);
}

async fn admin_list_kyc_cases(
    State(state): State<AppState>,
    headers: HeaderMap,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let _admin = require_admin(&state, &headers, PBankRole::can_review_kyc)?;
    let cases = state.kyc_cases.list_cases(None).await;
    Ok(Json(serde_json::json!({ "cases": cases })))
}

#[derive(Debug, Deserialize)]
struct AdminKycDecisionRequest {
    status: KycCaseStatus,
    note: String,
}

async fn admin_decide_kyc_case(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(case_id): Path<Uuid>,
    Json(req): Json<AdminKycDecisionRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let admin = require_admin(&state, &headers, PBankRole::can_review_kyc)?;
    let updated = state
        .kyc_cases
        .decide_case(case_id, admin.admin_id, req.status, req.note.clone())
        .await
        .map_err(|msg| {
            (
                StatusCode::CONFLICT,
                Json(ApiErrorBody {
                    code: "KYC_CASE_DECISION_REJECTED",
                    message_dari: msg.to_string(),
                }),
            )
        })?;
    record_admin_audit(
        &state,
        &admin,
        "kyc_case_decision",
        &case_id.to_string(),
        &req.note,
    )
    .await;
    let _ = state
        .notifications
        .dispatch_with_failover(
            format!("kyc-case:{case_id}:{:?}", updated.status),
            updated.user_id,
            NotificationTemplate::KycCaseUpdated,
            NotificationPriority::TransactionalReceipt,
            None,
            Some(&format!("{:?}", updated.status)),
            true,
            true,
            true,
        )
        .await;
    Ok(Json(updated))
}

#[derive(Debug, Deserialize)]
struct WatchmanScreenRequest {
    full_name: String,
    document_id: Option<String>,
}

async fn admin_watchman_screen(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<WatchmanScreenRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let admin = require_admin(&state, &headers, PBankRole::can_review_kyc)?;
    let result = state
        .watchman
        .screen_individual(&req.full_name, req.document_id.as_deref())
        .await;
    record_admin_audit(
        &state,
        &admin,
        "watchman_aml_screen",
        &result.normalized_query,
        "Manual Watchman sanctions & PEP check",
    )
    .await;
    Ok(Json(result))
}

#[derive(Debug, Deserialize)]
struct AdminFreezeRequest {
    freeze: bool,
    reason: String,
}

async fn admin_freeze_account(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(tb_account_id): Path<u128>,
    Json(req): Json<AdminFreezeRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let admin = require_admin(&state, &headers, PBankRole::can_freeze_account)?;
    let opa = evaluate_opa_policy(&OpaPolicyInput {
        role: admin.role,
        resource: "admin.account".into(),
        action: "freeze".into(),
        amount_afn: 0,
        mfa_verified: admin.mfa_verified,
        device_attested: true,
        kyc_tier: 3,
    });
    if !opa.allow {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "OPA_POLICY_DENIED",
                message_dari: opa.reason.to_string(),
            }),
        ));
    }

    let user_id = {
        let mut users = state.users_by_tb_id.write().await;
        let Some(user) = users.get_mut(&tb_account_id) else {
            return Err((
                StatusCode::NOT_FOUND,
                Json(ApiErrorBody {
                    code: "ACCOUNT_NOT_FOUND",
                    message_dari: "حساب مشتری یافت نشد".into(),
                }),
            ));
        };
        user.is_frozen = req.freeze;
        user.user_id
    };

    record_admin_audit(
        &state,
        &admin,
        if req.freeze {
            "freeze_account"
        } else {
            "unfreeze_account"
        },
        &tb_account_id.to_string(),
        &req.reason,
    )
    .await;

    let _ = state
        .notifications
        .dispatch_with_failover(
            format!("acct-freeze:{tb_account_id}:{}:{}", req.freeze, Utc::now().timestamp()),
            user_id,
            NotificationTemplate::SecurityFreezeAlert,
            NotificationPriority::CriticalSecurity,
            None,
            Some(if req.freeze { "مسدود موقت" } else { "فعال مجدد" }),
            true,
            true,
            true,
        )
        .await;
    state
        .metrics
        .notifications_dispatched_total
        .fetch_add(1, std::sync::atomic::Ordering::Relaxed);

    Ok(Json(serde_json::json!({
        "tb_account_id": tb_account_id,
        "is_frozen": req.freeze,
        "opa_policy_id": opa.policy_id,
    })))
}

async fn admin_get_decision_table(
    State(state): State<AppState>,
    headers: HeaderMap,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let _admin = require_admin(&state, &headers, PBankRole::can_view_operations)?;
    Ok(Json(state.zen_rules.snapshot().await))
}

#[derive(Debug, Deserialize)]
struct UpdateDecisionTableRequest {
    rules: Vec<DecisionTableRule>,
    reason: String,
}

async fn admin_update_decision_table(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<UpdateDecisionTableRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let admin = require_admin(&state, &headers, PBankRole::can_edit_decision_tables)?;
    let opa = evaluate_opa_policy(&OpaPolicyInput {
        role: admin.role,
        resource: "admin.rules".into(),
        action: "write".into(),
        amount_afn: 0,
        mfa_verified: admin.mfa_verified,
        device_attested: true,
        kyc_tier: 3,
    });
    if !opa.allow {
        return Err((
            StatusCode::FORBIDDEN,
            Json(ApiErrorBody {
                code: "OPA_POLICY_DENIED",
                message_dari: opa.reason.to_string(),
            }),
        ));
    }

    let updated = state
        .zen_rules
        .hot_reload_rules(req.rules, admin.email.clone())
        .await
        .map_err(|msg| {
            (
                StatusCode::BAD_REQUEST,
                Json(ApiErrorBody {
                    code: "INVALID_DECISION_TABLE",
                    message_dari: msg.to_string(),
                }),
            )
        })?;

    if let Some(pg) = &state.pg {
        let rules_json = serde_json::to_value(&updated.rules).unwrap_or_default();
        let _ = pg
            .save_decision_table_version(updated.version as i64, &updated.updated_by, &rules_json)
            .await;
    }

    record_admin_audit(
        &state,
        &admin,
        "hot_reload_decision_table",
        &format!("v{}", updated.version),
        &req.reason,
    )
    .await;
    Ok(Json(updated))
}

async fn admin_list_sagas(
    State(state): State<AppState>,
    headers: HeaderMap,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let _admin = require_admin(&state, &headers, PBankRole::can_view_operations)?;
    let sagas = state.sagas.list_recent(100).await;
    Ok(Json(serde_json::json!({ "sagas": sagas })))
}

async fn admin_rails_health(
    State(state): State<AppState>,
    headers: HeaderMap,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let _admin = require_admin(&state, &headers, PBankRole::can_view_operations)?;
    let rails = state.rail_router.snapshot_health().await;
    let kms_version = state.openbao_kms.active_version().await;
    Ok(Json(serde_json::json!({
        "kms_active_key_version": kms_version,
        "openbao_http_live": state.connectors.openbao_http.is_configured(),
        "afpay_tcp_live": state.connectors.afpay_tcp.is_configured(),
        "dab_rtgs_live": state.connectors.dab_rtgs.is_configured(),
        "rails": rails,
    })))
}

#[derive(Debug, Deserialize)]
struct AdminTicketReplyRequest {
    body: String,
    status: TicketStatus,
}

async fn admin_reply_support_ticket(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(ticket_id): Path<Uuid>,
    Json(req): Json<AdminTicketReplyRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let admin = require_admin(&state, &headers, PBankRole::can_manage_support_tickets)?;
    let updated = state
        .support_desk
        .reply_as_staff(ticket_id, &admin.email, req.body.clone(), req.status)
        .await
        .map_err(|msg| {
            (
                StatusCode::NOT_FOUND,
                Json(ApiErrorBody {
                    code: "TICKET_NOT_FOUND",
                    message_dari: msg.to_string(),
                }),
            )
        })?;
    if let Some(pg) = &state.pg {
        let msgs_json = serde_json::to_value(&updated.messages).unwrap_or_default();
        let _ = pg
            .upsert_support_ticket(
                updated.ticket_id,
                updated.user_id,
                updated.tb_account_id,
                &format!("{:?}", updated.category),
                &updated.subject,
                updated.linked_transfer_id,
                &format!("{:?}", updated.status),
                &msgs_json,
            )
            .await;
    }
    record_admin_audit(
        &state,
        &admin,
        "support_ticket_reply",
        &ticket_id.to_string(),
        &format!("status={:?}", req.status),
    )
    .await;
    if let Some(notif) = state
        .notifications
        .dispatch_with_failover(
            format!("ticket-reply:{ticket_id}:{}", updated.messages.len()),
            updated.user_id,
            NotificationTemplate::SupportReplyReceived,
            NotificationPriority::TransactionalReceipt,
            None,
            Some(&updated.subject),
            true,
            true,
            true,
        )
        .await
    {
        if let Some(pg) = &state.pg {
            let att = serde_json::to_value(&notif.attempted_channels).unwrap_or_default();
            let _ = pg
                .record_notification_delivery(
                    notif.notification_id,
                    &notif.dedupe_key,
                    notif.user_id,
                    "support_reply_received",
                    "transactional_receipt",
                    &format!("{:?}", notif.delivered_channel),
                    &att,
                    &notif.title_dari,
                    &notif.body_dari,
                )
                .await;
        }
    }
    Ok(Json(updated))
}
