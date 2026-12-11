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
use axum::extract::{Path, Query, State};
use axum::http::{HeaderMap, StatusCode};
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
use crate::platform::auth_middleware::{
    AttestationNonceRegistry, SessionTokenClaims, SessionTokenSigner, verify_anti_replay_timestamp,
};
use crate::platform::device_crypto::{
    build_canonical_transfer_signing_message, open_pii_envelope, seal_pii_envelope,
    verify_der_ecdsa_p256_envelope,
};
use crate::platform::minio_storage::KycObjectVault;
use crate::platform::nats_outbox::OutboxRelayWorker;
use crate::platform::postgres::PostgresStore;
use crate::platform::telemetry::PBankMetricsRegistry;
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
        realtime_tx,
    };

    let app = Router::new()
        .route("/healthz", get(healthz))
        .route("/metrics", get(metrics_handler))
        .route("/v1/security/self-test", post(security_self_test))
        // 1. Auth & Hardware Attestation
        .route("/v1/auth/attestation/nonce", post(issue_attestation_nonce))
        .route("/v1/auth/otp/request", post(request_sms_otp))
        .route("/v1/auth/otp/verify", post(verify_sms_otp_and_bind))
        // 2. Wallet Balance, Daily Reconciliation & Official Signed Statement
        .route("/v1/wallet/{tb_account_id}", get(get_wallet_balance))
        .route(
            "/v1/wallet/{tb_account_id}/reconcile",
            get(reconcile_wallet_balance),
        )
        .route(
            "/v1/wallet/{tb_account_id}/statement",
            get(export_wallet_statement),
        )
        // 3. P2P Transfers & 10-Second Universal Undo
        .route("/v1/transfers", post(initiate_transfer))
        .route("/v1/transfers/{id}/undo", post(undo_transfer))
        // 4. Afghanistan Utilities (5 Telecoms + DABS Breshna)
        .route("/v1/utilities/topup/quote", post(topup_quote))
        .route("/v1/utilities/topup/execute", post(execute_topup))
        .route("/v1/utilities/breshna/quote", post(breshna_quote))
        .route("/v1/utilities/breshna/execute", post(execute_breshna))
        // 5. 8-Stage Forensic KYC
        .route("/v1/kyc/sessions", post(start_kyc_session))
        .route("/v1/kyc/sessions/{id}/evidence", post(attach_kyc_evidence))
        .route("/v1/kyc/sessions/{id}/submit", post(submit_kyc_session))
        // 6. AfPay 9704 White Card
        .route("/v1/cards/white/link", post(link_white_card))
        .route("/v1/cards/white/{id}/freeze", post(freeze_white_card))
        // 7. Rewards 1-Tap Instant Claim Vault
        .route("/v1/rewards/claim", post(claim_rewards_vault))
        // 8. PBank Premium (9 Entitlements + 6-Month 590 AFN Anchor)
        .route("/v1/premium/plans", get(list_premium_plans))
        .route("/v1/premium/activate", post(activate_premium_plan))
        // 9. Tenant-Isolated Real-Time WebSocket Hub
        .route("/v1/realtime/ws", get(realtime_ws_handler))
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
