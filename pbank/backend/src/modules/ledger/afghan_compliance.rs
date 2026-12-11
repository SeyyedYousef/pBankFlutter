//! Afghanistan Banking Regulatory & 2026 Anti-Fraud Domain Engine (Rust 2024).
//!
//! Aligns PBank Core Banking with:
//! - Da Afghanistan Bank (DAB) Banking Law & Electronic Money Institution (EMI) Rules
//! - Afghanistan International Bank (AIB) Wolfsberg Group AML/CDD/EDD & Sanctions Controls
//! - FinTRACA Statutory 500,000 AFN LCTR, 3-Working-Day STR SLA & 10-Year Immutable Retention
//! - DAB National Shariah Governance Framework (Zero-Riba Islamic Banking)
//! - 2026 Threat Defenses: Pass-Through Money Mule Burst, SIM-Swap 24h Cooling-Off & BIN/OTP Lockout

use chrono::{DateTime, Datelike, Duration, Utc, Weekday};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;

pub const FINTRACA_STATUTORY_LCTR_AFN: u64 = 500_000;
pub const FINTRACA_STRUCTURING_BAND_AFN: u64 = 100_000;
pub const DAB_SDD_CEILING_AFN: u64 = 200_000;
pub const DAB_EMI_REMITTANCE_CAP_AFN: u64 = 150_000;
pub const STATUTORY_RETENTION_YEARS: i32 = 10;
pub const FINTRACA_STR_SLA_WORKING_DAYS: u8 = 3;
pub const SIM_SWAP_24H_COOLING_OFF_CAP_AFN: u64 = 15_000;
pub const MULE_LARGE_INBOUND_THRESHOLD_AFN: u64 = 50_000;
pub const MULE_PASS_THROUGH_RATIO_BPS: u64 = 8_500; // 85.00%

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "SCREAMING_SNAKE_CASE")]
pub enum SanctionsDecision {
    Clear,
    PepEddRequired,
    BlockedSanctioned,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AfghanComplianceDecision {
    pub allowed: bool,
    pub requires_lctr_500k: bool,
    pub requires_str: bool,
    pub sanctions: SanctionsDecision,
    pub str_filing_deadline_utc: Option<DateTime<Utc>>,
    pub retain_until_utc: DateTime<Utc>,
    pub risk_flags: Vec<String>,
    pub message_dari: Option<String>,
}

const SANCTIONS_WATCHLIST: &[(&str, &str)] = &[
    ("UNSC-1988", "haqqani network treasury"),
    ("OFAC-SDN", "al qaida finance bureau"),
    ("OFAC-SDN", "isis khorasan hawala"),
    ("EU-SANCTIONS", "lazarus group treasury"),
    ("NATIONAL-FINTRACA", "sanctioned shell exchange"),
];

const PEP_MARKERS: &[&str] = &[
    "minister",
    "governor",
    "ambassador",
    "senator",
    "وزیر",
    "والی",
    "سفیر",
    "معین",
];

pub fn normalize_counterparty_name(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    let mut prev_space = true;
    for ch in raw.chars() {
        let mapped = match ch {
            'ي' => 'ی',
            'ك' => 'ک',
            'أ' | 'إ' | 'آ' => 'ا',
            'ة' => 'ه',
            '\u{064B}'..='\u{065F}' | '\u{0670}' => continue,
            c => c.to_ascii_lowercase(),
        };
        if mapped.is_alphanumeric() || ('\u{0600}'..='\u{06FF}').contains(&mapped) {
            out.push(mapped);
            prev_space = false;
        } else if !prev_space {
            out.push(' ');
            prev_space = true;
        }
    }
    out.trim().to_string()
}

pub fn jaro_winkler_similarity(a_raw: &str, b_raw: &str) -> f64 {
    let a: Vec<char> = normalize_counterparty_name(a_raw).chars().collect();
    let b: Vec<char> = normalize_counterparty_name(b_raw).chars().collect();
    if a.is_empty() || b.is_empty() {
        return 0.0;
    }
    if a == b {
        return 1.0;
    }
    let max_len = a.len().max(b.len());
    let match_dist = (max_len / 2).saturating_sub(1);
    let mut a_matches = vec![false; a.len()];
    let mut b_matches = vec![false; b.len()];
    let mut matches = 0usize;

    for i in 0..a.len() {
        let start = i.saturating_sub(match_dist);
        let end = (i + match_dist + 1).min(b.len());
        for j in start..end {
            if !b_matches[j] && a[i] == b[j] {
                a_matches[i] = true;
                b_matches[j] = true;
                matches += 1;
                break;
            }
        }
    }
    if matches == 0 {
        return 0.0;
    }
    let mut transpositions = 0usize;
    let mut k = 0usize;
    for i in 0..a.len() {
        if !a_matches[i] {
            continue;
        }
        while !b_matches[k] {
            k += 1;
        }
        if a[i] != b[k] {
            transpositions += 1;
        }
        k += 1;
    }
    let m = matches as f64;
    let jaro = (m / a.len() as f64 + m / b.len() as f64 + (m - transpositions as f64 / 2.0) / m)
        / 3.0;
    let prefix = a
        .iter()
        .zip(b.iter())
        .take(4)
        .take_while(|(x, y)| x == y)
        .count();
    jaro + (prefix as f64 * 0.1 * (1.0 - jaro))
}

pub fn compute_str_deadline_utc(now: DateTime<Utc>) -> DateTime<Utc> {
    let mut cursor = now;
    let mut added = 0u8;
    while added < FINTRACA_STR_SLA_WORKING_DAYS {
        cursor += Duration::days(1);
        if cursor.weekday() != Weekday::Fri {
            added += 1;
        }
    }
    cursor
}

pub fn evaluate_aib_fintraca_transfer(
    amount_afn: u64,
    spent_today_before_afn: u64,
    recipient_label: &str,
    memo: &str,
    now: DateTime<Utc>,
    sim_swap_bound_at: Option<DateTime<Utc>>,
    recent_15m_inbound_afn: u64,
    recent_15m_outbound_afn: u64,
) -> AfghanComplianceDecision {
    let retain_until = now
        .with_year(now.year() + STATUTORY_RETENTION_YEARS)
        .unwrap_or_else(|| now + Duration::days(3650));
    let mut flags = Vec::new();

    let combined = normalize_counterparty_name(&format!("{recipient_label} {memo}"));
    for (list_name, pattern) in SANCTIONS_WATCHLIST {
        let score = if combined.contains(pattern) {
            1.0
        } else {
            jaro_winkler_similarity(&combined, pattern)
        };
        if score >= 0.88 {
            flags.push(format!("SANCTIONS_MATCH:{list_name}"));
            return AfghanComplianceDecision {
                allowed: false,
                requires_lctr_500k: amount_afn >= FINTRACA_STATUTORY_LCTR_AFN,
                requires_str: true,
                sanctions: SanctionsDecision::BlockedSanctioned,
                str_filing_deadline_utc: Some(compute_str_deadline_utc(now)),
                retain_until_utc: retain_until,
                risk_flags: flags,
                message_dari: Some(
                    "انتقال به دلیل تطابق با فهرست تحریم‌های بین‌المللی و مقررات فینتراکا مسدود شد"
                        .into(),
                ),
            };
        }
    }

    if let Some(bound_at) = sim_swap_bound_at {
        let elapsed = now.signed_duration_since(bound_at);
        if elapsed >= Duration::zero()
            && elapsed < Duration::hours(24)
            && spent_today_before_afn.saturating_add(amount_afn) > SIM_SWAP_24H_COOLING_OFF_CAP_AFN
        {
            flags.push("SIM_SWAP_24H_COOLING_OFF_EXCEEDED".into());
            return AfghanComplianceDecision {
                allowed: false,
                requires_lctr_500k: false,
                requires_str: false,
                sanctions: SanctionsDecision::Clear,
                str_filing_deadline_utc: None,
                retain_until_utc: retain_until,
                risk_flags: flags,
                message_dari: Some(
                    "به دلیل ثبت دستگاه جدید یا تغییر سیم‌کارت، سقف انتقال در ۲۴ ساعت اول ۱۵٬۰۰۰ افغانی است"
                        .into(),
                ),
            };
        }
    }

    if recent_15m_inbound_afn >= MULE_LARGE_INBOUND_THRESHOLD_AFN {
        let burst_out = recent_15m_outbound_afn.saturating_add(amount_afn);
        let ratio_bps = burst_out
            .saturating_mul(10_000)
            .checked_div(recent_15m_inbound_afn)
            .unwrap_or(0);
        if ratio_bps >= MULE_PASS_THROUGH_RATIO_BPS {
            flags.push("PASS_THROUGH_MULE_BURST".into());
            return AfghanComplianceDecision {
                allowed: false,
                requires_lctr_500k: amount_afn >= FINTRACA_STATUTORY_LCTR_AFN,
                requires_str: true,
                sanctions: SanctionsDecision::Clear,
                str_filing_deadline_utc: Some(compute_str_deadline_utc(now)),
                retain_until_utc: retain_until,
                risk_flags: flags,
                message_dari: Some(
                    "الگوی برداشت سریع بخش عمده واریزی جدید (حساب واسطه) شناسایی شد؛ انتقال متوقف گردید"
                        .into(),
                ),
            };
        }
    }

    let is_pep = PEP_MARKERS
        .iter()
        .any(|m| combined.contains(&normalize_counterparty_name(m)));
    let sanctions = if is_pep {
        flags.push("PEP_EDD_FLAGGED".into());
        SanctionsDecision::PepEddRequired
    } else {
        SanctionsDecision::Clear
    };

    let rolling_today = spent_today_before_afn.saturating_add(amount_afn);
    let requires_lctr_500k =
        amount_afn >= FINTRACA_STATUTORY_LCTR_AFN || rolling_today >= FINTRACA_STATUTORY_LCTR_AFN;
    if requires_lctr_500k {
        flags.push("FINTRACA_LCTR_500K".into());
    }

    let requires_str =
        spent_today_before_afn > 0
            && amount_afn < FINTRACA_STATUTORY_LCTR_AFN
            && rolling_today >= FINTRACA_STATUTORY_LCTR_AFN;
    if requires_str {
        flags.push("FINTRACA_LCTR_STRUCTURING_STR".into());
    }

    AfghanComplianceDecision {
        allowed: true,
        requires_lctr_500k,
        requires_str,
        sanctions,
        str_filing_deadline_utc: if requires_str {
            Some(compute_str_deadline_utc(now))
        } else {
            None
        },
        retain_until_utc: retain_until,
        risk_flags: flags,
        message_dari: None,
    }
}

/// Progressive exponential backoff tracker countering BIN/carding/OTP brute-force bots.
#[derive(Debug, Default)]
pub struct ProgressiveLockoutGuard {
    entries: HashMap<String, (u32, DateTime<Utc>)>,
}

impl ProgressiveLockoutGuard {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn check_allowed(&self, key: &str, now: DateTime<Utc>) -> Result<(), i64> {
        if let Some((_, until)) = self.entries.get(key) {
            if now < *until {
                return Err((*until - now).num_seconds().max(1));
            }
        }
        Ok(())
    }

    pub fn record_failure(&mut self, key: &str, now: DateTime<Utc>) -> i64 {
        const SCHEDULE: [i64; 6] = [0, 0, 30, 120, 600, 3600];
        let count = self.entries.get(key).map(|(c, _)| *c).unwrap_or(0) + 1;
        let delay = SCHEDULE[(count as usize - 1).min(SCHEDULE.len() - 1)];
        self.entries
            .insert(key.to_string(), (count, now + Duration::seconds(delay)));
        delay
    }

    pub fn record_success(&mut self, key: &str) {
        self.entries.remove(key);
    }
}
