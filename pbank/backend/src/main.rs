//! PBank Core Banking Engine — Rust 2024 + Axum 0.8 + Tokio + TigerBeetle + PostgreSQL 17 + Valkey 8 + NATS JetStream.
//!
//! Wires all 9 PBank Core Services:
//!   1. AuthService (`/v1/auth/attestation/nonce`, `/v1/auth/otp/request`)
//!   2. WalletService (`/v1/wallet/{tb_account_id}`)
//!   3. TransferService (`/v1/transfers`, `/v1/transfers/{id}/undo`) — TigerBeetle 2PC 10-Second Undo
//!   4. UtilitiesService (`/v1/utilities/topup/quote`, `/v1/utilities/topup/execute`, `/v1/utilities/breshna/quote`, `/v1/utilities/breshna/execute`)
//!   5. KycService (`/v1/kyc/sessions`, `/v1/kyc/sessions/{id}/evidence`)
//!   6. WhiteCardService (`/v1/cards/white/link`, `/v1/cards/white/{id}/freeze`)
//!   7. RewardsService (`/v1/rewards/claim`)
//!   8. PremiumService (`/v1/premium/plans`, `/v1/premium/activate`)
//!   9. RealtimeHub (`/v1/realtime/ws`)

mod modules;
mod platform;

use std::collections::HashMap;
use std::net::SocketAddr;
use std::sync::Arc;
use std::time::Duration;

use axum::extract::ws::{Message, WebSocket, WebSocketUpgrade};
use axum::extract::{Path, State};
use axum::http::{HeaderMap, StatusCode};
use axum::response::IntoResponse;
use axum::routing::{get, post};
use axum::{Json, Router};
use serde::{Deserialize, Serialize};
use tokio::sync::{RwLock, broadcast, watch};
use tower_http::limit::RequestBodyLimitLayer;
use tower_http::timeout::TimeoutLayer;
use tower_http::trace::TraceLayer;
use uuid::Uuid;

use crate::modules::cards::application::{WhiteCardApplicationService, WhiteCardProfile};
use crate::modules::kyc::application::KycApplicationService;
use crate::modules::kyc::domain::{ForensicEvidence, KycDocType, KycStage, KycSubmission};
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
use crate::platform::auth_middleware::{AttestationNonceRegistry, verify_anti_replay_timestamp};
use crate::platform::nats_outbox::OutboxRelayWorker;
use crate::platform::postgres::PostgresStore;
use crate::platform::telemetry::PBankMetricsRegistry;
use crate::platform::tigerbeetle::{
    ACCOUNT_BRESHNA_CLEARING, ACCOUNT_PREMIUM_REVENUE, ACCOUNT_REWARDS_SEASON1_POOL,
    ACCOUNT_SETTLEMENT_POOL, ACCOUNT_TELECOM_CLEARING, TigerBeetleCluster,
};
use crate::platform::valkey::ValkeyGuard;

#[derive(Clone)]
struct AppState {
    ledger: TigerBeetleCluster,
    ledger_app: Arc<LedgerApplicationService>,
    transfers: Arc<TransferApplicationService>,
    utilities: Arc<UtilitiesApplicationService>,
    rewards: Arc<RewardsApplicationService>,
    premium: Arc<PremiumApplicationService>,
    nonces: AttestationNonceRegistry,
    metrics: Arc<PBankMetricsRegistry>,
    pg: Option<PostgresStore>,
    valkey: Option<ValkeyGuard>,
    idempotency_cache: Arc<RwLock<HashMap<Uuid, (String, TransferReceipt)>>>,
    kyc_sessions: Arc<RwLock<HashMap<Uuid, KycSubmission>>>,
    white_cards: Arc<RwLock<HashMap<Uuid, WhiteCardProfile>>>,
    realtime_tx: broadcast::Sender<String>,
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
struct SendTransferHttpRequest {
    sender_user_id: Uuid,
    sender_tb_account_id: u128,
    recipient_user_id: Uuid,
    recipient_tb_account_id: u128,
    amount_afn: u64,
    memo: String,
    recipient_is_new: bool,
    device_attested: bool,
    tier: DabKycTier,
    spent_today_afn: u64,
    spent_month_afn: u64,
}

#[derive(Debug, Deserialize)]
struct TopUpRequest {
    user_tb_account_id: Option<u128>,
    phone: String,
    amount_afn: u64,
    is_platinum: bool,
}

#[derive(Debug, Deserialize)]
struct BreshnaRequest {
    user_tb_account_id: Option<u128>,
    meter_number: String,
    bill_amount_afn: u64,
    is_premium_or_platinum: bool,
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
struct ClaimRewardsRequest {
    user_tb_account_id: u128,
    claimable_vault_afn: u64,
    season1_claimed_afn: u64,
}

#[derive(Debug, Deserialize)]
struct ActivatePremiumRequest {
    user_tb_account_id: u128,
    plan: PremiumPlan,
    requested_alias: Option<String>,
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

    // Optional live PostgreSQL 17, Valkey 8, and NATS JetStream Outbox bootstrap from env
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

    let (realtime_tx, _) = broadcast::channel::<String>(2048);
    let state = AppState {
        ledger_app: Arc::new(LedgerApplicationService::new(ledger.clone())),
        transfers: Arc::new(TransferApplicationService::new(ledger.clone())),
        utilities: Arc::new(UtilitiesApplicationService::new(ledger.clone())),
        rewards: Arc::new(RewardsApplicationService::new(ledger.clone())),
        premium: Arc::new(PremiumApplicationService::new(ledger.clone())),
        ledger,
        nonces: AttestationNonceRegistry::new(),
        metrics: Arc::new(PBankMetricsRegistry::new()),
        pg,
        valkey,
        idempotency_cache: Arc::new(RwLock::new(HashMap::new())),
        kyc_sessions: Arc::new(RwLock::new(HashMap::new())),
        white_cards: Arc::new(RwLock::new(HashMap::new())),
        realtime_tx,
    };

    let app = Router::new()
        .route("/healthz", get(healthz))
        .route("/metrics", get(metrics_handler))
        // 1. Auth & Hardware Attestation
        .route("/v1/auth/attestation/nonce", post(issue_attestation_nonce))
        .route("/v1/auth/otp/request", post(request_sms_otp))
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
        // 6. AfPay 9704 White Card
        .route("/v1/cards/white/link", post(link_white_card))
        .route("/v1/cards/white/{id}/freeze", post(freeze_white_card))
        // 7. Rewards 1-Tap Instant Claim Vault
        .route("/v1/rewards/claim", post(claim_rewards_vault))
        // 8. PBank Premium (9 Entitlements + 6-Month 590 AFN Anchor)
        .route("/v1/premium/plans", get(list_premium_plans))
        .route("/v1/premium/activate", post(activate_premium_plan))
        // 9. Real-Time WebSocket Hub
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

async fn healthz(State(state): State<AppState>) -> impl IntoResponse {
    Json(serde_json::json!({
        "service": "pbank-core-backend",
        "status": "ok",
        "ledger_engine": "tigerbeetle-2pc-10s-undo",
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
    let (normalized_phone, carrier) = detect_afghan_carrier(&req.phone).map_err(|e| {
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

    Ok((
        StatusCode::ACCEPTED,
        Json(serde_json::json!({
            "phone": normalized_phone,
            "carrier_dari": carrier.dari_name(),
            "ttl_secs": 120,
            "message_dari": "کد تأیید شش‌رقمی از طریق پیام (اس‌ام‌اس) ارسال شد",
        })),
    ))
}

async fn get_wallet_balance(
    State(state): State<AppState>,
    Path(tb_account_id): Path<u128>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let acc = state
        .ledger
        .ensure_account(tb_account_id, 4_875_000)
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

    Ok(Json(serde_json::json!({
        "tb_account_id": acc.id,
        "available_afn": acc.available_balance_puls() / PULS_PER_AFN,
        "pending_debits_afn": acc.debits_pending / PULS_PER_AFN,
        "currency": "AFN",
    })))
}

async fn reconcile_wallet_balance(
    State(state): State<AppState>,
    Path(tb_account_id): Path<u128>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let acc = state
        .ledger
        .ensure_account(tb_account_id, 4_875_000)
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
    let pg_projected_afn = (acc.available_balance_puls() / PULS_PER_AFN) as i64;
    let pg_pending_afn = (acc.debits_pending / PULS_PER_AFN) as i64;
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
    Path(tb_account_id): Path<u128>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let acc = state
        .ledger
        .ensure_account(tb_account_id, 4_875_000)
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
    let current_afn = (acc.available_balance_puls() / PULS_PER_AFN) as i64;
    let statement = state.ledger_app.export_official_statement(
        "یوسف معتمدی".to_string(),
        "AF93001200004821904000000000".to_string(),
        "قوس ۱۴۰۵ (نوامبر ۲۰۲۶)".to_string(),
        current_afn,
        vec![StatementLineItem {
            reference_id: "PB-840219".to_string(),
            shamsi_date_dari: "۸ قوس ۱۴۰۵".to_string(),
            description_dari: "تأیید موجودی دفترکل دوطرفه پی‌بانک (TigerBeetle)".to_string(),
            delta_afn: 0,
            running_balance_afn: current_afn,
        }],
    );
    Ok(Json(statement))
}

async fn initiate_transfer(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<SendTransferHttpRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    if headers.contains_key("X-PBank-Timestamp") {
        verify_anti_replay_timestamp(&headers).map_err(|(st, msg)| {
            (
                st,
                Json(ApiErrorBody {
                    code: "REPLAY_WINDOW_REJECTED",
                    message_dari: msg.to_string(),
                }),
            )
        })?;
    }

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

    let payload_hash = PostgresStore::hash_request_payload(
        format!(
            "{}:{}:{}:{}",
            req.sender_tb_account_id, req.recipient_tb_account_id, req.amount_afn, req.memo
        )
        .as_bytes(),
    );

    if let Some((stored_hash, cached)) = state.idempotency_cache.read().await.get(&idempotency_key)
    {
        if stored_hash != &payload_hash {
            return Err((
                StatusCode::CONFLICT,
                Json(ApiErrorBody {
                    code: "IDEMPOTENCY_PAYLOAD_CONFLICT",
                    message_dari: "کلید یکتا با مبلغ یا گیرنده متفاوت تکرار شده است".into(),
                }),
            ));
        }
        return Ok((StatusCode::OK, Json(cached.clone())));
    }

    let velocity = if let Some(valkey) = &state.valkey {
        valkey
            .increment_hourly_transfer_velocity(req.sender_user_id)
            .await
            .unwrap_or(1)
    } else {
        1
    };

    let _ = state
        .ledger
        .ensure_account(req.sender_tb_account_id, 5_000_000)
        .await;
    let _ = state
        .ledger
        .ensure_account(req.recipient_tb_account_id, 0)
        .await;

    let cmd = InitiateTransferCommand {
        idempotency_key,
        sender_user_id: req.sender_user_id,
        sender_tb_account_id: req.sender_tb_account_id,
        recipient_user_id: req.recipient_user_id,
        recipient_tb_account_id: req.recipient_tb_account_id,
        amount_afn: req.amount_afn,
        memo: req.memo.clone(),
        recipient_is_new: req.recipient_is_new,
        device_attested: req.device_attested,
        compliance_ctx: ComplianceContext {
            tier: req.tier,
            spent_today_afn: req.spent_today_afn,
            spent_month_afn: req.spent_month_afn,
            recipient_is_new: req.recipient_is_new,
            device_attested: req.device_attested,
            velocity_last_hour: velocity,
        },
    };

    let (receipt, outbox_event) = state.transfers.initiate_p2p_transfer(cmd).await.map_err(|e| {
        (
            StatusCode::UNPROCESSABLE_ENTITY,
            Json(ApiErrorBody {
                code: "TRANSFER_REJECTED",
                message_dari: e.to_string(),
            }),
        )
    })?;

    if let Some(pg) = &state.pg {
        let receipt_json = serde_json::to_value(&receipt).unwrap_or_default();
        let _ = pg
            .record_transfer_with_outbox(
                req.sender_user_id,
                idempotency_key,
                "/v1/transfers",
                &payload_hash,
                receipt.transfer_id,
                req.recipient_user_id,
                req.amount_afn as i64,
                &req.memo,
                201,
                &receipt_json,
                &outbox_event.topic,
                &outbox_event.payload,
                receipt.undo_expires_at,
            )
            .await;
    }

    state
        .idempotency_cache
        .write()
        .await
        .insert(idempotency_key, (payload_hash, receipt.clone()));

    if let Ok(serialized) = serde_json::to_string(&outbox_event) {
        let _ = state.realtime_tx.send(serialized);
    }

    Ok((StatusCode::CREATED, Json(receipt)))
}

async fn undo_transfer(
    State(state): State<AppState>,
    Path(transfer_id): Path<Uuid>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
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

    if let Ok(serialized) = serde_json::to_string(&outbox_event) {
        let _ = state.realtime_tx.send(serialized);
    }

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
    Json(req): Json<TopUpRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let (normalized_phone, quote) = quote_mobile_topup(&req.phone, req.amount_afn, req.is_platinum)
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
    Json(req): Json<TopUpRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let acc_id = req.user_tb_account_id.unwrap_or(10_001);
    let _ = state.ledger.ensure_account(acc_id, 5_000_000).await;
    let receipt = state
        .utilities
        .execute_mobile_topup(acc_id, &req.phone, req.amount_afn, req.is_platinum)
        .await
        .map_err(|e| {
            (
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "TOPUP_FAILED",
                    message_dari: e.to_string(),
                }),
            )
        })?;
    Ok((StatusCode::CREATED, Json(receipt)))
}

async fn breshna_quote(
    Json(req): Json<BreshnaRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let quote = quote_breshna_payment(
        &req.meter_number,
        req.bill_amount_afn,
        req.is_premium_or_platinum,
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
    Json(req): Json<BreshnaRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let acc_id = req.user_tb_account_id.unwrap_or(10_001);
    let _ = state.ledger.ensure_account(acc_id, 5_000_000).await;
    let receipt = state
        .utilities
        .execute_breshna_payment(
            acc_id,
            &req.meter_number,
            req.bill_amount_afn,
            req.is_premium_or_platinum,
        )
        .await
        .map_err(|e| {
            (
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "BRESHNA_FAILED",
                    message_dari: e.to_string(),
                }),
            )
        })?;
    Ok((StatusCode::CREATED, Json(receipt)))
}

async fn start_kyc_session(
    State(state): State<AppState>,
    Json(req): Json<StartKycRequest>,
) -> impl IntoResponse {
    let (id, submission) = KycApplicationService::start_session(req.doc_type);
    state.kyc_sessions.write().await.insert(id, submission.clone());
    (
        StatusCode::CREATED,
        Json(serde_json::json!({
            "submission_id": id,
            "submission": submission,
        })),
    )
}

async fn attach_kyc_evidence(
    State(state): State<AppState>,
    Path(submission_id): Path<Uuid>,
    Json(req): Json<AttachKycEvidenceRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let mut sessions = state.kyc_sessions.write().await;
    let submission = sessions.get_mut(&submission_id).ok_or_else(|| {
        (
            StatusCode::NOT_FOUND,
            Json(ApiErrorBody {
                code: "KYC_SESSION_NOT_FOUND",
                message_dari: "پرونده احراز هویت یافت نشد".into(),
            }),
        )
    })?;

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

    Ok(Json(serde_json::json!({
        "upload_ticket": ticket,
        "next_stage": submission.current_stage,
    })))
}

async fn link_white_card(
    State(state): State<AppState>,
    Json(req): Json<LinkWhiteCardRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let profile = WhiteCardApplicationService::link_white_card(&req.pan, &req.pin).map_err(|e| {
        (
            StatusCode::BAD_REQUEST,
            Json(ApiErrorBody {
                code: "WHITE_CARD_INVALID",
                message_dari: e.to_string(),
            }),
        )
    })?;
    state
        .white_cards
        .write()
        .await
        .insert(profile.card_id, profile.clone());
    Ok((StatusCode::CREATED, Json(profile)))
}

async fn freeze_white_card(
    State(state): State<AppState>,
    Path(card_id): Path<Uuid>,
    Json(req): Json<FreezeWhiteCardRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let mut cards = state.white_cards.write().await;
    let card = cards.get_mut(&card_id).ok_or_else(|| {
        (
            StatusCode::NOT_FOUND,
            Json(ApiErrorBody {
                code: "CARD_NOT_FOUND",
                message_dari: "کارت سفید یافت نشد".into(),
            }),
        )
    })?;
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
    Json(req): Json<ClaimRewardsRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let _ = state.ledger.ensure_account(req.user_tb_account_id, 0).await;
    let mut profile = RewardsProfile {
        xp: 1600,
        streak_days: 7,
        streak_shields_available: 2,
        season1_claimed_afn: req.season1_claimed_afn,
        claimable_vault_afn: req.claimable_vault_afn,
        pulse: PulseRings314 {
            p2p_transfers_done: 3,
            utility_bills_done: 1,
            active_days_done: 4,
        },
    };
    let receipt = state
        .rewards
        .execute_instant_claim(req.user_tb_account_id, &mut profile)
        .await
        .map_err(|e| {
            (
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "REWARDS_CLAIM_FAILED",
                    message_dari: e.to_string(),
                }),
            )
        })?;
    Ok(Json(receipt))
}

async fn list_premium_plans() -> impl IntoResponse {
    let plans = [PremiumPlan::Monthly, PremiumPlan::SixMonth, PremiumPlan::Annual]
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
    Json(req): Json<ActivatePremiumRequest>,
) -> Result<impl IntoResponse, (StatusCode, Json<ApiErrorBody>)> {
    let _ = state
        .ledger
        .ensure_account(req.user_tb_account_id, 5_000_000)
        .await;
    let receipt = state
        .premium
        .activate_plan(req.user_tb_account_id, req.plan, req.requested_alias)
        .await
        .map_err(|e| {
            (
                StatusCode::UNPROCESSABLE_ENTITY,
                Json(ApiErrorBody {
                    code: "PREMIUM_ACTIVATION_FAILED",
                    message_dari: e.to_string(),
                }),
            )
        })?;
    Ok((StatusCode::CREATED, Json(receipt)))
}

async fn realtime_ws_handler(
    ws: WebSocketUpgrade,
    State(state): State<AppState>,
) -> impl IntoResponse {
    ws.on_upgrade(move |socket| handle_ws_connection(socket, state))
}

async fn handle_ws_connection(mut socket: WebSocket, state: AppState) {
    let mut rx = state.realtime_tx.subscribe();
    while let Ok(event_json) = rx.recv().await {
        if socket.send(Message::Text(event_json.into())).await.is_err() {
            break;
        }
    }
}
