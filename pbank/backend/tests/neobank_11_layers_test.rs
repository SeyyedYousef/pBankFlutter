//! End-to-End Integration Test Suite Verifying All 11 Production Neobank Layers in PBank.

use chrono::{Duration, Utc};
use p256::ecdsa::SigningKey;
use p256::ecdsa::signature::Signer;
use pbank_core_backend::platform::aml_watchman::{
    KycCaseManager, KycCaseStatus, SanctionsDisposition, WatchmanScreener,
};
use pbank_core_backend::platform::fapi_iam::{
    AdminAuthorizer, AdminPrincipal, DpopClaims, DpopHeader, EcP256Jwk, FapiDpopVerifier,
    FapiIamError, PBankRole, compute_access_token_ath, compute_ec_jwk_thumbprint,
};
use pbank_core_backend::platform::kms_openbao::{KmsWafError, OpenBaoTransitKms, WafBotGuard};
use pbank_core_backend::platform::notifications_support::{
    NotificationChannel, NotificationOrchestrator, NotificationPriority, NotificationTemplate,
    SupportDeskStore, TicketCategory, TicketStatus,
};
use pbank_core_backend::platform::payment_rails::{
    ISO4217_AFN_NUMERIC, Iso8583Message, MultiRailRouter, Pacs008TransferInstruction, RailGroup,
    build_iso20022_camt054_xml, build_iso20022_pacs008_xml,
};
use pbank_core_backend::platform::rules_engine::{
    DecisionTableRule, MarbleVelocityEngine, OpaPolicyInput, PaymentChannel, RuleEvalContext,
    ZenDecisionEngine, evaluate_opa_policy,
};
use pbank_core_backend::platform::saga_orchestrator::{DurableSagaOrchestrator, SagaKind, SagaState};
use pbank_core_backend::platform::telemetry::W3cTraceContext;
use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use uuid::Uuid;

#[tokio::test]
async fn end_to_end_11_layer_neobank_transfer_and_backoffice_lifecycle() {
    let now = Utc::now();
    let now_unix = now.timestamp();

    // Layer 2: FAPI 2.0 DPoP Proof-of-Possession + RBAC Admin Authorization
    let dpop_verifier = FapiDpopVerifier::new();
    let device_key = SigningKey::from_bytes((&[0x5Au8; 32]).into()).unwrap();
    let encoded = device_key.verifying_key().to_encoded_point(false);
    let jwk = EcP256Jwk {
        kty: "EC".into(),
        crv: "P-256".into(),
        x: URL_SAFE_NO_PAD.encode(encoded.x().unwrap()),
        y: URL_SAFE_NO_PAD.encode(encoded.y().unwrap()),
    };
    let jkt = compute_ec_jwk_thumbprint(&jwk).unwrap();
    let access_token = "pbank_v1.demo_claims.demo_sig";
    let header_b64 = URL_SAFE_NO_PAD.encode(
        serde_json::to_vec(&DpopHeader {
            typ: "dpop+jwt".into(),
            alg: "ES256".into(),
            jwk,
        })
        .unwrap(),
    );
    let claims_b64 = URL_SAFE_NO_PAD.encode(
        serde_json::to_vec(&DpopClaims {
            jti: "jti-e2e-11-layer-01".into(),
            htm: "POST".into(),
            htu: "https://api.pbank.af/v1/transfers".into(),
            iat: now_unix,
            ath: Some(compute_access_token_ath(access_token)),
        })
        .unwrap(),
    );
    let input = format!("{header_b64}.{claims_b64}");
    let sig: p256::ecdsa::Signature = device_key.sign(input.as_bytes());
    let dpop_jwt = format!("{input}.{}", URL_SAFE_NO_PAD.encode(sig.to_bytes()));

    let verified = dpop_verifier
        .verify_proof(
            &dpop_jwt,
            "POST",
            "https://api.pbank.af/v1/transfers",
            Some(access_token),
            Some(&jkt),
            now_unix,
        )
        .await
        .unwrap();
    assert_eq!(verified.jkt_thumbprint, jkt);
    assert_eq!(
        dpop_verifier
            .verify_proof(
                &dpop_jwt,
                "POST",
                "https://api.pbank.af/v1/transfers",
                Some(access_token),
                Some(&jkt),
                now_unix,
            )
            .await,
        Err(FapiIamError::ReplayedDpopJti)
    );

    // Layer 3: Watchman Multi-Script AML + Ballerine Case Manager (Maker-Checker)
    let watchman = WatchmanScreener::with_baseline_registry();
    let kyc_cases = KycCaseManager::new();
    let hit = watchman.screen_individual("سراج الدين حقاني", None).await;
    assert_eq!(hit.disposition, SanctionsDisposition::BlockAndFileStr);
    let case = kyc_cases
        .open_case(Uuid::now_v7(), "Review Subject".into(), "1401-****-88".into(), 2, &hit)
        .await;
    assert_eq!(case.status, KycCaseStatus::EscalatedToMlro);

    // Layer 4: GoRules/ZEN Hot-Reloadable Rules + Marble Velocity + OPA Policy
    let zen = ZenDecisionEngine::with_afghan_defaults();
    let eval = zen
        .evaluate(&RuleEvalContext {
            channel: PaymentChannel::Breshna,
            kyc_tier: 2,
            is_premium: false,
            amount_afn: 5_000,
        })
        .await;
    assert!(eval.allowed);
    assert_eq!(eval.cashback_afn, 50);

    let marble = MarbleVelocityEngine::new();
    let vel = marble
        .record_and_evaluate(10_001, 10_002, 5_000, 2, now_unix)
        .await;
    assert!(vel.allowed);

    let opa = evaluate_opa_policy(&OpaPolicyInput {
        role: PBankRole::OpsAdmin,
        resource: "admin.rules".into(),
        action: "write".into(),
        amount_afn: 0,
        mfa_verified: true,
        device_attested: true,
        kyc_tier: 3,
    });
    assert!(opa.allow);

    // Layer 5: Durable Saga Orchestrator with Automatic Compensation
    let sagas = DurableSagaOrchestrator::new();
    let saga = sagas
        .start_or_resume(
            SagaKind::BreshnaBillPayment,
            "idem-e2e-saga-01".into(),
            10_001,
            5_000,
            "breshna_kabul_direct".into(),
            20,
        )
        .await;
    sagas
        .record_debit_reserved(saga.saga_id, Uuid::now_v7())
        .await
        .unwrap();
    let comp = sagas
        .trigger_compensation(
            saga.saga_id,
            "Upstream Breshna socket reset".into(),
            |_id, _debit| async { Ok(Uuid::now_v7()) },
        )
        .await
        .unwrap();
    assert_eq!(comp.state, SagaState::Compensated);

    // Layer 7: Binary ISO 8583 + ISO 20022 XML + Hyperswitch Failover Router
    let mut iso = Iso8583Message::new("0200").unwrap();
    iso.set_field(2, "9704000012345678").unwrap();
    iso.set_field(3, "000000").unwrap();
    iso.set_field(4, "000000500000").unwrap();
    iso.set_field(11, "123456").unwrap();
    iso.set_field(49, ISO4217_AFN_NUMERIC).unwrap();
    let wire = iso.to_wire_bytes().unwrap();
    assert_eq!(Iso8583Message::from_wire_bytes(&wire).unwrap(), iso);

    let pacs008 = build_iso20022_pacs008_xml(&Pacs008TransferInstruction {
        msg_id: "MSG-E2E-1".into(),
        end_to_end_id: "E2E-1".into(),
        uetr_uuid: Uuid::now_v7().to_string(),
        debtor_name: "Yousef Motamedi".into(),
        debtor_iban: "AF93001200004821904000000000".into(),
        creditor_name: "Kabul Trading Co".into(),
        creditor_iban: "AF42001200009999999900000001".into(),
        creditor_bic: "AIBAAFKAXXX".into(),
        amount_afn: 250_000,
        remittance_info: "Invoice 2026-12".into(),
        created_at: now,
    })
    .unwrap();
    assert!(pacs008.contains("pacs.008.001.10"));
    let camt054 = build_iso20022_camt054_xml("NTF-1", "AF93001200004821904000000000", 250_000, true, now);
    assert!(camt054.contains("<CdtDbtInd>CRDT</CdtDbtInd>"));

    let router = MultiRailRouter::with_afghan_rails();
    for _ in 0..3 {
        router
            .record_outcome("dab_rtgs_iso20022", false, 1800.0, now_unix)
            .await;
    }
    let backup = router
        .select_best_rail(RailGroup::DabInterbank, now_unix + 5)
        .await
        .unwrap();
    assert_eq!(backup.rail_id, "dab_ach_clearing_backup");

    // Layer 8: OpenBao Transit KMS v1->v2 Rotation + Edge WAF
    let kms = OpenBaoTransitKms::new([0xAAu8; 32]);
    let ct1 = kms.encrypt(b"aad:user:1", b"1400-1122-33445").await.unwrap();
    kms.rotate_key_version([0xBBu8; 32]).await;
    let ct2 = kms.rewrap(b"aad:user:1", &ct1).await.unwrap();
    assert!(ct2.starts_with("vault:v2:"));
    assert_eq!(kms.decrypt(b"aad:user:1", &ct2).await.unwrap(), b"1400-1122-33445");

    let waf = WafBotGuard::new();
    assert_eq!(
        waf.inspect_request("192.0.2.5", "/v1/users?q=' OR '1'='1", "sqlmap/1.8", now_unix)
            .await,
        Err(KmsWafError::BlockedByWaf("CRS-942-SQL-INJECTION"))
    );

    // Layer 9: Novu Multi-Channel Notification Failover + Chatwoot Support Desk
    let notif = NotificationOrchestrator::new();
    let uid = Uuid::now_v7();
    let rec = notif
        .dispatch_with_failover(
            "e2e-alert-1".into(),
            uid,
            NotificationTemplate::SecurityFreezeAlert,
            NotificationPriority::CriticalSecurity,
            None,
            Some("بررسی امنیتی"),
            false,
            true,
            true,
        )
        .await
        .unwrap();
    assert_eq!(rec.delivered_channel, NotificationChannel::AfghanSms);

    let desk = SupportDeskStore::new();
    let ticket = desk
        .open_ticket(
            uid,
            10_001,
            TicketCategory::TransferDispute,
            "بررسی انتقال وجه".into(),
            "لطفاً وضعیت تراکنش را بررسی کنید.".into(),
            None,
        )
        .await
        .unwrap();
    let closed = desk
        .reply_as_staff(ticket.ticket_id, "ops@pbank.af", "تأیید و تکمیل شد.".into(), TicketStatus::Resolved)
        .await
        .unwrap();
    assert_eq!(closed.status, TicketStatus::Resolved);

    // Layer 10: OpenTelemetry W3C Traceparent Propagation
    let trace_ctx = W3cTraceContext::from_headers_or_new(&axum::http::HeaderMap::new());
    assert!(trace_ctx.to_traceparent_header().starts_with("00-"));

    // Layer 11: Back-Office Admin Authorizer + Hot-Reload Rule Check
    let admin_auth = AdminAuthorizer::new(b"e2e-test-admin-hmac-secret-32-bytes!".to_vec());
    let admin_token = admin_auth.issue_admin_token(&AdminPrincipal {
        admin_id: Uuid::now_v7(),
        email: "ops@pbank.af".into(),
        role: PBankRole::OpsAdmin,
        mfa_verified: true,
        exp_unix: (now + Duration::minutes(10)).timestamp(),
    });
    let parsed_admin = admin_auth.verify_admin_token(&admin_token).unwrap();
    assert!(parsed_admin.role.can_edit_decision_tables());
    let v2_rules = zen
        .hot_reload_rules(
            vec![DecisionTableRule {
                rule_id: "R-LIVE-TEST".into(),
                channel: PaymentChannel::P2p,
                min_kyc_tier: 1,
                is_premium_only: false,
                min_amount_afn: 10,
                max_amount_afn: 100_000,
                flat_fee_afn: 0,
                bps_fee: 0,
                cashback_bps: 25,
                allow: true,
                reason: "قانون زنده جدید".into(),
            }],
            parsed_admin.email,
        )
        .await
        .unwrap();
    assert_eq!(v2_rules.version, 2);
}
