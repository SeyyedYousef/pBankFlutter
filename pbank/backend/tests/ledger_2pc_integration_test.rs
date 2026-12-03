//! End-to-End Integration Tests for PBank Core Banking Engine:
//! - Concurrent double-spend attempts on TigerBeetle 2-Phase Commit
//! - Universal 10-Second Undo race condition safety
//! - Sharia Hibah 1-Tap Rewards Instant Claim Vault settlement
//! - DABS Breshna Platinum zero-fee vs Standard 15 AFN fee settlement

use std::sync::Arc;

use pbank_core_backend::modules::ledger::domain::{ComplianceContext, DabKycTier};
use pbank_core_backend::modules::rewards::application::RewardsApplicationService;
use pbank_core_backend::modules::rewards::domain::{PulseRings314, RewardsProfile};
use pbank_core_backend::modules::transfer::application::{
    InitiateTransferCommand, TransferApplicationService,
};
use pbank_core_backend::modules::utilities::application::UtilitiesApplicationService;
use pbank_core_backend::platform::tigerbeetle::{
    ACCOUNT_BRESHNA_CLEARING, ACCOUNT_REWARDS_SEASON1_POOL, ACCOUNT_TELECOM_CLEARING,
    TigerBeetleCluster,
};
use uuid::Uuid;

#[tokio::test]
async fn prevents_concurrent_double_spend_and_handles_atomic_undo() {
    let cluster = TigerBeetleCluster::connect(vec!["127.0.0.1:3000".into()]);
    let sender_acc: u128 = 5001;
    let recipient_acc: u128 = 5002;

    // Sender starts with exactly 10,000 AFN (1,000,000 Puls)
    cluster.ensure_account(sender_acc, 1_000_000).await.unwrap();
    cluster.ensure_account(recipient_acc, 0).await.unwrap();

    let service = Arc::new(TransferApplicationService::new(cluster.clone()));

    let make_cmd = |amount_afn: u64| InitiateTransferCommand {
        idempotency_key: Uuid::now_v7(),
        sender_user_id: Uuid::now_v7(),
        sender_tb_account_id: sender_acc,
        recipient_user_id: Uuid::now_v7(),
        recipient_tb_account_id: recipient_acc,
        amount_afn,
        memo: "انتقال تست هم‌زمانی".into(),
        recipient_is_new: false,
        device_attested: true,
        compliance_ctx: ComplianceContext {
            tier: DabKycTier::Tier3Platinum,
            spent_today_afn: 0,
            spent_month_afn: 0,
            recipient_is_new: false,
            device_attested: true,
            velocity_last_hour: 1,
        },
    };

    // Launch two concurrent 7,000 AFN transfers against a 10,000 AFN balance
    let s1 = service.clone();
    let s2 = service.clone();
    let (res1, res2) = tokio::join!(
        s1.initiate_p2p_transfer(make_cmd(7_000)),
        s2.initiate_p2p_transfer(make_cmd(7_000))
    );

    // Exactly one must succeed and one must fail with InsufficientFunds
    assert_ne!(res1.is_ok(), res2.is_ok(), "double-spend guard must reject one transfer");

    let receipt = res1.or(res2).unwrap().0;
    assert_eq!(
        cluster.get_account(sender_acc).await.unwrap().available_balance_puls(),
        300_000
    );

    // Undo the winning transfer within the 10-second window -> full 10,000 AFN restored
    service.undo_transfer(receipt.transfer_id).await.unwrap();
    assert_eq!(
        cluster.get_account(sender_acc).await.unwrap().available_balance_puls(),
        1_000_000
    );

    // Second undo call on the same transfer ID must fail deterministically
    assert!(service.undo_transfer(receipt.transfer_id).await.is_err());
}

#[tokio::test]
async fn settles_rewards_claim_and_breshna_zero_fee_platinum_on_tigerbeetle() {
    let cluster = TigerBeetleCluster::connect(vec!["127.0.0.1:3000".into()]);
    let user_acc: u128 = 9001;

    cluster.ensure_account(user_acc, 500_000).await.unwrap(); // 5,000 AFN
    cluster
        .ensure_account(ACCOUNT_REWARDS_SEASON1_POOL, 100_000_000)
        .await
        .unwrap();
    cluster.ensure_account(ACCOUNT_BRESHNA_CLEARING, 0).await.unwrap();
    cluster.ensure_account(ACCOUNT_TELECOM_CLEARING, 0).await.unwrap();

    let rewards_svc = RewardsApplicationService::new(cluster.clone());
    let mut profile = RewardsProfile {
        xp: 1800,
        streak_days: 7,
        streak_shields_available: 2,
        season1_claimed_afn: 100,
        claimable_vault_afn: 50,
        pulse: PulseRings314 {
            p2p_transfers_done: 3,
            utility_bills_done: 1,
            active_days_done: 4,
        },
    };

    let claim_receipt = rewards_svc
        .execute_instant_claim(user_acc, &mut profile)
        .await
        .unwrap();
    assert_eq!(claim_receipt.credited_afn, 50);
    assert_eq!(
        cluster.get_account(user_acc).await.unwrap().available_balance_puls(),
        550_000 // 5,050 AFN
    );

    let util_svc = UtilitiesApplicationService::new(cluster.clone());
    let breshna_receipt = util_svc
        .execute_breshna_payment(user_acc, "44890211", 1050, true)
        .await
        .unwrap();
    assert_eq!(breshna_receipt.quote.service_fee_afn, 0);
    assert_eq!(
        cluster.get_account(user_acc).await.unwrap().available_balance_puls(),
        445_000 // 4,450 AFN
    );
}

#[test]
fn verifies_session_tokens_and_kms_aes256_gcm_in_integration() {
    use chrono::Utc;
    use pbank_core_backend::platform::auth_middleware::{SessionTokenClaims, SessionTokenSigner};
    use pbank_core_backend::platform::device_crypto::{open_pii_envelope, seal_pii_envelope};

    let signer = SessionTokenSigner::new(b"integration-hmac-key-32-bytes-af".to_vec());
    let claims = SessionTokenClaims {
        session_id: Uuid::now_v7(),
        user_id: Uuid::now_v7(),
        tb_account_id: 10_001,
        exp_unix: Utc::now().timestamp() + 600,
    };
    let tok = signer.sign_token(&claims);
    assert_eq!(signer.verify_token(&tok).unwrap(), claims);

    let kek = [0x77u8; 32];
    let sealed = seal_pii_envelope(&kek, [0x11u8; 12], b"aad:10001", b"+93799123456").unwrap();
    let plain = open_pii_envelope(&kek, b"aad:10001", &sealed).unwrap();
    assert_eq!(plain, b"+93799123456");
}
