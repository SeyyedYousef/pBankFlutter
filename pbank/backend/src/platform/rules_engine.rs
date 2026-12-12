//! Layer 4: GoRules/ZEN Hot-Reloadable JSON Decision Tables, Marble Velocity Guard & OPA Policy Engine.
//!
//! Decouples financial fees, cashback tiers, KYC spending limits, velocity caps, and RBAC/ABAC
//! authorization policies from compiled Rust code so Compliance/Ops teams can adjust banking
//! parameters safely at runtime via versioned JSON Decision Tables without redeploying binaries.

use std::collections::{HashMap, HashSet, VecDeque};
use std::sync::Arc;

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use tokio::sync::RwLock;

use crate::platform::fapi_iam::PBankRole;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PaymentChannel {
    P2p,
    Breshna,
    Topup,
    AfPayCard,
    Rtgs,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DecisionTableRule {
    pub rule_id: String,
    pub channel: PaymentChannel,
    pub min_kyc_tier: u8,
    pub is_premium_only: bool,
    pub min_amount_afn: u64,
    pub max_amount_afn: u64,
    pub flat_fee_afn: u64,
    pub bps_fee: u32,
    pub cashback_bps: u32,
    pub allow: bool,
    pub reason: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DecisionTableSet {
    pub version: u64,
    pub updated_by: String,
    pub updated_at: DateTime<Utc>,
    pub rules: Vec<DecisionTableRule>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RuleEvalContext {
    pub channel: PaymentChannel,
    pub kyc_tier: u8,
    pub is_premium: bool,
    pub amount_afn: u64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RuleEvalOutcome {
    pub table_version: u64,
    pub matched_rule_id: String,
    pub allowed: bool,
    pub fee_afn: u64,
    pub cashback_afn: u64,
    pub reason: String,
}

/// GoRules / ZEN-style deterministic first-match Decision Table Engine with live hot-reload.
#[derive(Clone)]
pub struct ZenDecisionEngine {
    table: Arc<RwLock<DecisionTableSet>>,
}

impl Default for ZenDecisionEngine {
    fn default() -> Self {
        Self::with_afghan_defaults()
    }
}

impl ZenDecisionEngine {
    pub fn with_afghan_defaults() -> Self {
        let rules = vec![
            DecisionTableRule {
                rule_id: "R-P2P-PREMIUM-ZERO-FEE".into(),
                channel: PaymentChannel::P2p,
                min_kyc_tier: 1,
                is_premium_only: true,
                min_amount_afn: 10,
                max_amount_afn: 500_000,
                flat_fee_afn: 0,
                bps_fee: 0,
                cashback_bps: 50, // 0.50% pioneer cashback
                allow: true,
                reason: "انتقال رایگان عضویت ویژه پی‌بانک".into(),
            },
            DecisionTableRule {
                rule_id: "R-P2P-STD-TIER1".into(),
                channel: PaymentChannel::P2p,
                min_kyc_tier: 1,
                is_premium_only: false,
                min_amount_afn: 10,
                max_amount_afn: 50_000,
                flat_fee_afn: 0,
                bps_fee: 0,
                cashback_bps: 0,
                allow: true,
                reason: "انتقال استاندارد داخلی رایگان تا ۵۰٬۰۰۰ افغانی".into(),
            },
            DecisionTableRule {
                rule_id: "R-P2P-STD-TIER2-HIGH".into(),
                channel: PaymentChannel::P2p,
                min_kyc_tier: 2,
                is_premium_only: false,
                min_amount_afn: 50_001,
                max_amount_afn: 500_000,
                flat_fee_afn: 15,
                bps_fee: 10, // 0.10%
                cashback_bps: 0,
                allow: true,
                reason: "تعرفه پلکانی انتقال مبالغ بالا مطابق مقررات د افغانستان بانک".into(),
            },
            DecisionTableRule {
                rule_id: "R-BRESHNA-BILL-CASHBACK".into(),
                channel: PaymentChannel::Breshna,
                min_kyc_tier: 1,
                is_premium_only: false,
                min_amount_afn: 50,
                max_amount_afn: 250_000,
                flat_fee_afn: 0,
                bps_fee: 0,
                cashback_bps: 100, // 1.00%
                allow: true,
                reason: "پرداخت بل برق برشنا بدون کمیشن با پاداش نقدی".into(),
            },
            DecisionTableRule {
                rule_id: "R-TOPUP-MNO-CASHBACK".into(),
                channel: PaymentChannel::Topup,
                min_kyc_tier: 1,
                is_premium_only: false,
                min_amount_afn: 20,
                max_amount_afn: 20_000,
                flat_fee_afn: 0,
                bps_fee: 0,
                cashback_bps: 200, // 2.00%
                allow: true,
                reason: "کریدیت موبایل شبکه‌های افغانستان با ۲٪ پاداش".into(),
            },
            DecisionTableRule {
                rule_id: "R-RTGS-DAB-CORPORATE".into(),
                channel: PaymentChannel::Rtgs,
                min_kyc_tier: 3,
                is_premium_only: false,
                min_amount_afn: 100_000,
                max_amount_afn: 20_000_000,
                flat_fee_afn: 150,
                bps_fee: 5,
                cashback_bps: 0,
                allow: true,
                reason: "حواله بین‌بانکی RTGS د افغانستان بانک".into(),
            },
        ];

        Self {
            table: Arc::new(RwLock::new(DecisionTableSet {
                version: 1,
                updated_by: "system-bootstrap".into(),
                updated_at: Utc::now(),
                rules,
            })),
        }
    }

    pub async fn snapshot(&self) -> DecisionTableSet {
        self.table.read().await.clone()
    }

    /// Hot-reloads the live decision table atomically with monotonic version increment.
    pub async fn hot_reload_rules(
        &self,
        rules: Vec<DecisionTableRule>,
        updated_by: String,
    ) -> Result<DecisionTableSet, &'static str> {
        if rules.is_empty() || rules.len() > 256 {
            return Err("جدول قوانین باید بین ۱ تا ۲۵۶ قانون معتبر داشته باشد");
        }
        for rule in &rules {
            if rule.rule_id.trim().is_empty() || rule.min_amount_afn > rule.max_amount_afn {
                return Err("ساختار یکی از قوانین جدول تصمیم‌گیری نامعتبر است");
            }
            if rule.bps_fee > 1_000 || rule.cashback_bps > 1_000 {
                return Err("نرخ کارمزد یا پاداش نمی‌تواند بیش از ۱۰٪ (1000 bps) باشد");
            }
        }

        let mut guard = self.table.write().await;
        guard.version += 1;
        guard.updated_by = updated_by;
        guard.updated_at = Utc::now();
        guard.rules = rules;
        Ok(guard.clone())
    }

    pub async fn evaluate(&self, ctx: &RuleEvalContext) -> RuleEvalOutcome {
        let guard = self.table.read().await;
        for rule in &guard.rules {
            if rule.channel != ctx.channel {
                continue;
            }
            if rule.is_premium_only && !ctx.is_premium {
                continue;
            }
            if ctx.kyc_tier < rule.min_kyc_tier {
                continue;
            }
            if ctx.amount_afn < rule.min_amount_afn || ctx.amount_afn > rule.max_amount_afn {
                continue;
            }
            let variable_fee = (ctx.amount_afn.saturating_mul(rule.bps_fee as u64)) / 10_000;
            let fee_afn = rule.flat_fee_afn.saturating_add(variable_fee);
            let cashback_afn = (ctx.amount_afn.saturating_mul(rule.cashback_bps as u64)) / 10_000;
            return RuleEvalOutcome {
                table_version: guard.version,
                matched_rule_id: rule.rule_id.clone(),
                allowed: rule.allow,
                fee_afn,
                cashback_afn,
                reason: rule.reason.clone(),
            };
        }

        // Fail-closed default if no rule covers this tier/amount combination
        RuleEvalOutcome {
            table_version: guard.version,
            matched_rule_id: "DEFAULT-DENY".into(),
            allowed: false,
            fee_afn: 0,
            cashback_afn: 0,
            reason: "مبلغ یا سطح احراز هویت خارج از سقف مجاز جدول قوانین بانکی است".into(),
        }
    }
}

/// Marble-style real-time sliding-window velocity & fan-out fraud detector.
#[derive(Debug, Clone)]
struct VelocityEvent {
    ts_unix: i64,
    amount_afn: u64,
    recipient_tb_id: u128,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct VelocityCheckDecision {
    pub allowed: bool,
    pub risk_score: u16,
    pub tx_last_60s: usize,
    pub unique_recipients_1h: usize,
    pub volume_24h_afn: u64,
    pub triggered_rule: Option<String>,
}

#[derive(Clone, Default)]
pub struct MarbleVelocityEngine {
    windows: Arc<RwLock<HashMap<u128, VecDeque<VelocityEvent>>>>,
}

impl MarbleVelocityEngine {
    pub fn new() -> Self {
        Self::default()
    }

    pub async fn record_and_evaluate(
        &self,
        sender_tb_id: u128,
        recipient_tb_id: u128,
        amount_afn: u64,
        kyc_tier: u8,
        now_unix: i64,
    ) -> VelocityCheckDecision {
        let mut map = self.windows.write().await;
        let queue = map.entry(sender_tb_id).or_default();

        // Retain 24h sliding window
        while let Some(front) = queue.front() {
            if now_unix - front.ts_unix > 86_400 {
                queue.pop_front();
            } else {
                break;
            }
        }

        let mut tx_60s = 0usize;
        let mut vol_24h = 0u64;
        let mut recipients_1h = HashSet::new();

        for ev in queue.iter() {
            vol_24h = vol_24h.saturating_add(ev.amount_afn);
            if now_unix - ev.ts_unix <= 60 {
                tx_60s += 1;
            }
            if now_unix - ev.ts_unix <= 3_600 {
                recipients_1h.insert(ev.recipient_tb_id);
            }
        }

        let projected_tx_60s = tx_60s + 1;
        let projected_vol_24h = vol_24h.saturating_add(amount_afn);
        recipients_1h.insert(recipient_tb_id);
        let projected_fanout = recipients_1h.len();

        let tier_daily_cap = match kyc_tier {
            0 | 1 => 50_000,
            2 => 500_000,
            _ => 2_500_000,
        };

        let mut risk_score = 0u16;
        let mut triggered = None;
        let mut allowed = true;

        if projected_tx_60s > 5 {
            risk_score = risk_score.saturating_add(65);
            triggered = Some("MARBLE-BURST-60S-EXCEEDED".into());
            allowed = false;
        } else if projected_fanout > 12 {
            risk_score = risk_score.saturating_add(60);
            triggered = Some("MARBLE-MULE-FANOUT-1H".into());
            allowed = false;
        } else if projected_vol_24h > tier_daily_cap {
            risk_score = risk_score.saturating_add(55);
            triggered = Some("MARBLE-DAILY-TIER-CAP".into());
            allowed = false;
        } else if projected_tx_60s >= 3 || projected_fanout >= 6 {
            risk_score = risk_score.saturating_add(30);
            triggered = Some("MARBLE-ELEVATED-VELOCITY-WATCH".into());
        }

        if allowed {
            queue.push_back(VelocityEvent {
                ts_unix: now_unix,
                amount_afn,
                recipient_tb_id,
            });
        }

        VelocityCheckDecision {
            allowed,
            risk_score,
            tx_last_60s: projected_tx_60s,
            unique_recipients_1h: projected_fanout,
            volume_24h_afn: projected_vol_24h,
            triggered_rule: triggered,
        }
    }
}

/// OPA-style centralized ABAC/RBAC policy input & deny-by-default decision evaluator.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct OpaPolicyInput {
    pub role: PBankRole,
    pub resource: String,
    pub action: String,
    pub amount_afn: u64,
    pub mfa_verified: bool,
    pub device_attested: bool,
    pub kyc_tier: u8,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OpaPolicyDecision {
    pub allow: bool,
    pub policy_id: &'static str,
    pub reason: &'static str,
}

pub fn evaluate_opa_policy(input: &OpaPolicyInput) -> OpaPolicyDecision {
    match (input.resource.as_str(), input.action.as_str()) {
        ("transfer", "execute") => {
            if !input.device_attested {
                return OpaPolicyDecision {
                    allow: false,
                    policy_id: "opa.transfer.require_device_attestation",
                    reason: "دستگاه تأییدشده سخت‌افزاری برای اجرای انتقال الزامی است",
                };
            }
            if input.amount_afn >= 100_000 && !input.mfa_verified {
                return OpaPolicyDecision {
                    allow: false,
                    policy_id: "opa.transfer.high_value_mfa",
                    reason: "تراکنش بالای ۱۰۰٬۰۰۰ افغانی نیازمند تایید بایومتریک/MFA است",
                };
            }
            if input.kyc_tier == 0 && input.amount_afn > 5_000 {
                return OpaPolicyDecision {
                    allow: false,
                    policy_id: "opa.transfer.kyc_tier0_cap",
                    reason: "برای مبالغ بالای ۵٬۰۰۰ افغانی تکمیل احراز هویت الزامی است",
                };
            }
            OpaPolicyDecision {
                allow: true,
                policy_id: "opa.transfer.allow",
                reason: "مجاز بر اساس سیاست امنیتی انتقال",
            }
        }
        ("admin.rules", "write") => {
            if input.mfa_verified && input.role.can_edit_decision_tables() {
                OpaPolicyDecision {
                    allow: true,
                    policy_id: "opa.admin.rules.allow",
                    reason: "مجاز برای تغییر زنده جدول قوانین",
                }
            } else {
                OpaPolicyDecision {
                    allow: false,
                    policy_id: "opa.admin.rules.deny",
                    reason: "فقط مدیر عملیات با MFA مجاز به تغییر قوانین بانکی است",
                }
            }
        }
        ("admin.account", "freeze") => {
            if input.mfa_verified && input.role.can_freeze_account() {
                OpaPolicyDecision {
                    allow: true,
                    policy_id: "opa.admin.freeze.allow",
                    reason: "مجاز برای مسدودسازی یا رفع مسدودی حساب",
                }
            } else {
                OpaPolicyDecision {
                    allow: false,
                    policy_id: "opa.admin.freeze.deny",
                    reason: "نقش سازمانی مجوز مسدودسازی حساب را ندارد",
                }
            }
        }
        _ => OpaPolicyDecision {
            allow: false,
            policy_id: "opa.default.deny",
            reason: "دسترسی به صورت پیش‌فرض مسدود است (Deny-by-Default)",
        },
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn zen_engine_hot_reloads_fees_without_redeploy() {
        let engine = ZenDecisionEngine::with_afghan_defaults();
        let before = engine
            .evaluate(&RuleEvalContext {
                channel: PaymentChannel::P2p,
                kyc_tier: 2,
                is_premium: false,
                amount_afn: 100_000,
            })
            .await;
        assert!(before.allowed);
        assert_eq!(before.fee_afn, 15 + 100); // 15 flat + 0.10% of 100,000

        // Hot-reload zero-fee Eid promotional campaign
        let updated = engine
            .hot_reload_rules(
                vec![DecisionTableRule {
                    rule_id: "R-EID-PROMO-ZERO".into(),
                    channel: PaymentChannel::P2p,
                    min_kyc_tier: 1,
                    is_premium_only: false,
                    min_amount_afn: 10,
                    max_amount_afn: 500_000,
                    flat_fee_afn: 0,
                    bps_fee: 0,
                    cashback_bps: 100,
                    allow: true,
                    reason: "کمپاین عید پی‌بانک".into(),
                }],
                "ops-admin@pbank.af".into(),
            )
            .await
            .unwrap();
        assert_eq!(updated.version, 2);

        let after = engine
            .evaluate(&RuleEvalContext {
                channel: PaymentChannel::P2p,
                kyc_tier: 2,
                is_premium: false,
                amount_afn: 100_000,
            })
            .await;
        assert_eq!(after.fee_afn, 0);
        assert_eq!(after.cashback_afn, 1_000);
        assert_eq!(after.table_version, 2);
    }

    #[tokio::test]
    async fn marble_velocity_blocks_60s_burst_attack() {
        let marble = MarbleVelocityEngine::new();
        let now = 1_796_900_000;
        for i in 1..=5 {
            let dec = marble.record_and_evaluate(1001, 2000 + i, 500, 2, now).await;
            assert!(dec.allowed);
        }
        // 6th transfer inside 60 seconds triggers velocity block
        let blocked = marble.record_and_evaluate(1001, 2099, 500, 2, now).await;
        assert!(!blocked.allowed);
        assert_eq!(
            blocked.triggered_rule.as_deref(),
            Some("MARBLE-BURST-60S-EXCEEDED")
        );
    }

    #[test]
    fn opa_policy_enforces_high_value_mfa_and_deny_by_default() {
        let denied = evaluate_opa_policy(&OpaPolicyInput {
            role: PBankRole::Customer,
            resource: "transfer".into(),
            action: "execute".into(),
            amount_afn: 150_000,
            mfa_verified: false,
            device_attested: true,
            kyc_tier: 2,
        });
        assert!(!denied.allow);
        assert_eq!(denied.policy_id, "opa.transfer.high_value_mfa");
    }
}
