//! Layer 3: OpenSanctions / Moov Watchman Fuzzy Sanctions & PEP Screening + Ballerine Case Management.
//!
//! Delivers production KYC/KYB/AML compliance tailored to Da Afghanistan Bank (DAB) & FinTRACA:
//! - Multi-script text normalizer (Dari/Arabic diacritic stripping, Arabic-to-Dari `ي`->`ی` / `ك`->`ک`
//!   canonicalization, and Latin ASCII folding).
//! - Watchman-grade multi-signal entity matcher:
//!   1. Full-name Jaro-Winkler similarity (weight 0.50)
//!   2. Token-sorted Jaro-Winkler similarity (weight 0.35 — catches reversed surname/given-name order)
//!   3. American Soundex phonetic overlap (weight 0.15 — catches `Mohammad`/`Muhammad`/`Mohamad`)
//!   4. Exact e-Tazkira / Passport ID match override (`score = 1.0`)
//! - Ballerine-style KYC/AML Case Management Queue with SLA deadlines, Maker-Checker dual-control
//!   for high-risk MLRO overrides, and immutable transition audit entries.

use std::collections::{HashMap, HashSet};
use std::sync::Arc;

use chrono::{DateTime, Duration, Utc};
use serde::{Deserialize, Serialize};
use tokio::sync::RwLock;
use uuid::Uuid;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SanctionsListSource {
    Un1988,
    OfacSdn,
    EuConsolidated,
    FintracaDomesticPep,
    OpenSanctionsConsolidated,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct WatchlistEntity {
    pub entity_id: String,
    pub canonical_name: String,
    pub aliases: Vec<String>,
    pub document_ids: Vec<String>,
    pub source: SanctionsListSource,
    pub is_pep: bool,
    pub risk_weight: u8,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SanctionsDisposition {
    Clear,
    EscalateToManualReview,
    BlockAndFileStr,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct SanctionsMatchHit {
    pub entity_id: String,
    pub matched_name: String,
    pub source: SanctionsListSource,
    pub is_pep: bool,
    pub score: f64,
    pub matched_by_document_id: bool,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct SanctionsScreeningResult {
    pub normalized_query: String,
    pub disposition: SanctionsDisposition,
    pub top_score: f64,
    pub hits: Vec<SanctionsMatchHit>,
    pub screened_at: DateTime<Utc>,
}

/// Normalizes Latin, Dari, and Arabic names for cross-script sanctions matching.
pub fn normalize_multilingual_name(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    let mut prev_space = true;

    for ch in raw.chars() {
        // Strip Arabic tashkeel / harakat diacritics & tatweel
        if ('\u{064B}'..='\u{065F}').contains(&ch) || ch == '\u{0640}' || ch == '\u{200C}' {
            continue;
        }
        let mapped = match ch {
            'ي' | 'ئ' | 'ى' => 'ی',
            'ك' => 'ک',
            'أ' | 'إ' | 'آ' => 'ا',
            'ة' => 'ه',
            'ؤ' => 'و',
            c if c.is_ascii_alphanumeric() => c.to_ascii_lowercase(),
            c if c.is_alphabetic() => c,
            _ => ' ',
        };
        if mapped == ' ' {
            if !prev_space {
                out.push(' ');
                prev_space = true;
            }
        } else {
            out.push(mapped);
            prev_space = false;
        }
    }
    out.trim().to_string()
}

/// Computes American Soundex code (4 chars) for Latin tokens to catch phonetic transliteration drift.
pub fn soundex_token(token: &str) -> String {
    let ascii: Vec<char> = token
        .chars()
        .filter(|c| c.is_ascii_alphabetic())
        .map(|c| c.to_ascii_uppercase())
        .collect();
    if ascii.is_empty() {
        return String::new();
    }

    let code_of = |c: char| -> Option<char> {
        match c {
            'B' | 'F' | 'P' | 'V' => Some('1'),
            'C' | 'G' | 'J' | 'K' | 'Q' | 'S' | 'X' | 'Z' => Some('2'),
            'D' | 'T' => Some('3'),
            'L' => Some('4'),
            'M' | 'N' => Some('5'),
            'R' => Some('6'),
            _ => None,
        }
    };

    let mut result = String::with_capacity(4);
    result.push(ascii[0]);
    let mut prev_code = code_of(ascii[0]);

    for &c in &ascii[1..] {
        if result.len() == 4 {
            break;
        }
        let curr = code_of(c);
        if let Some(digit) = curr {
            if Some(digit) != prev_code {
                result.push(digit);
            }
        }
        if c != 'H' && c != 'W' {
            prev_code = curr;
        }
    }
    while result.len() < 4 {
        result.push('0');
    }
    result
}

/// Exact Jaro-Winkler similarity (`0.0..=1.0`, Winkler prefix scaling `p = 0.1`, max prefix `4`).
pub fn jaro_winkler_similarity(a: &str, b: &str) -> f64 {
    if a == b {
        return if a.is_empty() { 0.0 } else { 1.0 };
    }
    let s1: Vec<char> = a.chars().collect();
    let s2: Vec<char> = b.chars().collect();
    let len1 = s1.len();
    let len2 = s2.len();
    if len1 == 0 || len2 == 0 {
        return 0.0;
    }

    let match_distance = (len1.max(len2) / 2).saturating_sub(1);
    let mut s1_matches = vec![false; len1];
    let mut s2_matches = vec![false; len2];
    let mut matches = 0usize;

    for i in 0..len1 {
        let start = i.saturating_sub(match_distance);
        let end = (i + match_distance + 1).min(len2);
        for j in start..end {
            if s2_matches[j] || s1[i] != s2[j] {
                continue;
            }
            s1_matches[i] = true;
            s2_matches[j] = true;
            matches += 1;
            break;
        }
    }

    if matches == 0 {
        return 0.0;
    }

    let mut transpositions = 0usize;
    let mut k = 0usize;
    for i in 0..len1 {
        if !s1_matches[i] {
            continue;
        }
        while !s2_matches[k] {
            k += 1;
        }
        if s1[i] != s2[k] {
            transpositions += 1;
        }
        k += 1;
    }

    let m = matches as f64;
    let jaro =
        (m / (len1 as f64) + m / (len2 as f64) + (m - (transpositions as f64) / 2.0) / m) / 3.0;

    let mut prefix = 0usize;
    for i in 0..len1.min(len2).min(4) {
        if s1[i] == s2[i] {
            prefix += 1;
        } else {
            break;
        }
    }
    (jaro + (prefix as f64) * 0.1 * (1.0 - jaro)).min(1.0)
}

fn sorted_tokens_string(norm: &str) -> String {
    let mut toks: Vec<&str> = norm.split_whitespace().collect();
    toks.sort_unstable();
    toks.join(" ")
}

fn phonetic_overlap_score(norm_a: &str, norm_b: &str) -> f64 {
    let set_a: HashSet<String> = norm_a
        .split_whitespace()
        .map(soundex_token)
        .filter(|s| !s.is_empty())
        .collect();
    let set_b: HashSet<String> = norm_b
        .split_whitespace()
        .map(soundex_token)
        .filter(|s| !s.is_empty())
        .collect();
    if set_a.is_empty() || set_b.is_empty() {
        return 0.0;
    }
    let inter = set_a.intersection(&set_b).count() as f64;
    let union = set_a.union(&set_b).count() as f64;
    inter / union
}

/// Composite Watchman similarity score combining full-string, token-sorted, and phonetic signals.
pub fn watchman_composite_score(query_norm: &str, candidate_norm: &str) -> f64 {
    if query_norm.is_empty() || candidate_norm.is_empty() {
        return 0.0;
    }
    let jw_full = jaro_winkler_similarity(query_norm, candidate_norm);
    let jw_sorted = jaro_winkler_similarity(
        &sorted_tokens_string(query_norm),
        &sorted_tokens_string(candidate_norm),
    );
    let phonetic = phonetic_overlap_score(query_norm, candidate_norm);

    if phonetic > 0.0 {
        (jw_full * 0.50 + jw_sorted * 0.35 + phonetic * 0.15).min(1.0)
    } else {
        // Pure Dari/Arabic names (no Latin Soundex): weight full + token-sorted cleanly
        (jw_full * 0.58 + jw_sorted * 0.42).min(1.0)
    }
}

/// In-memory synchronized OpenSanctions / Watchman screening engine with hot-updatable feed.
#[derive(Clone)]
pub struct WatchmanScreener {
    entities: Arc<RwLock<Vec<WatchlistEntity>>>,
}

impl Default for WatchmanScreener {
    fn default() -> Self {
        Self::with_baseline_registry()
    }
}

impl WatchmanScreener {
    pub fn with_baseline_registry() -> Self {
        let seed = vec![
            WatchlistEntity {
                entity_id: "UN-1988-001".into(),
                canonical_name: "Sirajuddin Haqqani".into(),
                aliases: vec![
                    "سراج الدین حقانی".into(),
                    "Haqqani Sirajuddin".into(),
                    "Siraj Haqani".into(),
                ],
                document_ids: vec!["UN-SANCTION-1988-001".into()],
                source: SanctionsListSource::Un1988,
                is_pep: true,
                risk_weight: 100,
            },
            WatchlistEntity {
                entity_id: "OFAC-SDN-7741".into(),
                canonical_name: "Haji Khairullah Haji Sattar".into(),
                aliases: vec![
                    "حاجی خیرالله حاجی ستار".into(),
                    "Khairullah Sattar Money Exchange".into(),
                ],
                document_ids: vec!["OFAC-7741".into()],
                source: SanctionsListSource::OfacSdn,
                is_pep: false,
                risk_weight: 100,
            },
            WatchlistEntity {
                entity_id: "FINTRACA-PEP-204".into(),
                canonical_name: "Mohammad Zahir Karimi".into(),
                aliases: vec!["محمد ظاهر کریمی".into(), "Muhammad Zahir Karimi".into()],
                document_ids: vec!["1395-0102-99104".into()],
                source: SanctionsListSource::FintracaDomesticPep,
                is_pep: true,
                risk_weight: 75,
            },
        ];
        Self {
            entities: Arc::new(RwLock::new(seed)),
        }
    }

    pub async fn upsert_entity(&self, entity: WatchlistEntity) {
        let mut guard = self.entities.write().await;
        if let Some(existing) = guard.iter_mut().find(|e| e.entity_id == entity.entity_id) {
            *existing = entity;
        } else {
            guard.push(entity);
        }
    }

    pub async fn screen_individual(
        &self,
        full_name: &str,
        document_id: Option<&str>,
    ) -> SanctionsScreeningResult {
        let query_norm = normalize_multilingual_name(full_name);
        let doc_clean = document_id
            .map(|d| d.trim().to_ascii_uppercase())
            .filter(|d| !d.is_empty());

        let guard = self.entities.read().await;
        let mut hits = Vec::new();

        for entity in guard.iter() {
            let mut best_score = 0.0_f64;
            let mut matched_name = entity.canonical_name.clone();
            let mut doc_hit = false;

            if let Some(ref q_doc) = doc_clean {
                if entity
                    .document_ids
                    .iter()
                    .any(|id| id.eq_ignore_ascii_case(q_doc))
                {
                    best_score = 1.0;
                    doc_hit = true;
                }
            }

            if !doc_hit {
                let canon_norm = normalize_multilingual_name(&entity.canonical_name);
                best_score = watchman_composite_score(&query_norm, &canon_norm);

                for alias in &entity.aliases {
                    let alias_norm = normalize_multilingual_name(alias);
                    let score = watchman_composite_score(&query_norm, &alias_norm);
                    if score > best_score {
                        best_score = score;
                        matched_name = alias.clone();
                    }
                }
            }

            if best_score >= 0.80 {
                hits.push(SanctionsMatchHit {
                    entity_id: entity.entity_id.clone(),
                    matched_name,
                    source: entity.source,
                    is_pep: entity.is_pep,
                    score: (best_score * 10_000.0).round() / 10_000.0,
                    matched_by_document_id: doc_hit,
                });
            }
        }

        hits.sort_by(|a, b| b.score.total_cmp(&a.score));
        let top_score = hits.first().map(|h| h.score).unwrap_or(0.0);
        let disposition = if top_score >= 0.92 {
            SanctionsDisposition::BlockAndFileStr
        } else if top_score >= 0.80 {
            SanctionsDisposition::EscalateToManualReview
        } else {
            SanctionsDisposition::Clear
        };

        SanctionsScreeningResult {
            normalized_query: query_norm,
            disposition,
            top_score,
            hits,
            screened_at: Utc::now(),
        }
    }
}

/// Ballerine-style KYC/AML Case Management lifecycle states.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum KycCaseStatus {
    AutoApproved,
    PendingManualReview,
    EscalatedToMlro,
    Approved,
    Rejected,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct KycCaseTransition {
    pub from_status: KycCaseStatus,
    pub to_status: KycCaseStatus,
    pub actor_admin_id: Uuid,
    pub note: String,
    pub timestamp: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct KycReviewCase {
    pub case_id: Uuid,
    pub user_id: Uuid,
    pub customer_name: String,
    pub document_ref_masked: String,
    pub requested_tier: u8,
    pub sanctions_score: f64,
    pub status: KycCaseStatus,
    pub maker_admin_id: Option<Uuid>,
    pub checker_admin_id: Option<Uuid>,
    pub sla_due_at: DateTime<Utc>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
    pub history: Vec<KycCaseTransition>,
}

/// Ballerine-style Case Manager with Maker-Checker dual control for MLRO escalations.
#[derive(Clone, Default)]
pub struct KycCaseManager {
    cases: Arc<RwLock<HashMap<Uuid, KycReviewCase>>>,
}

impl KycCaseManager {
    pub fn new() -> Self {
        Self::default()
    }

    pub async fn open_case(
        &self,
        user_id: Uuid,
        customer_name: String,
        document_ref_masked: String,
        requested_tier: u8,
        screening: &SanctionsScreeningResult,
    ) -> KycReviewCase {
        let now = Utc::now();
        let (status, sla_hours) = match screening.disposition {
            SanctionsDisposition::Clear if requested_tier <= 2 => (KycCaseStatus::AutoApproved, 24),
            SanctionsDisposition::Clear => (KycCaseStatus::PendingManualReview, 24),
            SanctionsDisposition::EscalateToManualReview => (KycCaseStatus::PendingManualReview, 12),
            SanctionsDisposition::BlockAndFileStr => (KycCaseStatus::EscalatedToMlro, 4),
        };

        let case = KycReviewCase {
            case_id: Uuid::now_v7(),
            user_id,
            customer_name,
            document_ref_masked,
            requested_tier,
            sanctions_score: screening.top_score,
            status,
            maker_admin_id: None,
            checker_admin_id: None,
            sla_due_at: now + Duration::hours(sla_hours),
            created_at: now,
            updated_at: now,
            history: Vec::new(),
        };
        self.cases.write().await.insert(case.case_id, case.clone());
        case
    }

    pub async fn list_cases(&self, status_filter: Option<KycCaseStatus>) -> Vec<KycReviewCase> {
        let guard = self.cases.read().await;
        let mut out: Vec<KycReviewCase> = guard
            .values()
            .filter(|c| status_filter.map(|s| c.status == s).unwrap_or(true))
            .cloned()
            .collect();
        out.sort_by(|a, b| b.created_at.cmp(&a.created_at));
        out
    }

    /// Applies an analyst or MLRO decision with strict Maker-Checker separation on high-risk cases.
    pub async fn decide_case(
        &self,
        case_id: Uuid,
        actor_admin_id: Uuid,
        target_status: KycCaseStatus,
        note: String,
    ) -> Result<KycReviewCase, &'static str> {
        let mut guard = self.cases.write().await;
        let case = guard
            .get_mut(&case_id)
            .ok_or("پرونده احراز هویت مورد نظر یافت نشد")?;

        // Maker-Checker guard: approving an MLRO-escalated case requires a distinct second officer
        if case.status == KycCaseStatus::EscalatedToMlro && target_status == KycCaseStatus::Approved
        {
            match case.maker_admin_id {
                None => {
                    case.maker_admin_id = Some(actor_admin_id);
                    case.history.push(KycCaseTransition {
                        from_status: case.status,
                        to_status: KycCaseStatus::EscalatedToMlro,
                        actor_admin_id,
                        note: format!("تایید مرحله اول (Maker): {note}"),
                        timestamp: Utc::now(),
                    });
                    case.updated_at = Utc::now();
                    return Ok(case.clone());
                }
                Some(maker) if maker == actor_admin_id => {
                    return Err(
                        "اصل کنترل دوگانه (Maker-Checker): افسر دوم متفاوت برای تایید نهایی MLRO الزامی است",
                    );
                }
                Some(_) => {
                    case.checker_admin_id = Some(actor_admin_id);
                }
            }
        }

        let prev = case.status;
        case.status = target_status;
        case.updated_at = Utc::now();
        case.history.push(KycCaseTransition {
            from_status: prev,
            to_status: target_status,
            actor_admin_id,
            note,
            timestamp: case.updated_at,
        });
        Ok(case.clone())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn watchman_detects_transliterated_and_dari_sanctions_hits() {
        let screener = WatchmanScreener::with_baseline_registry();

        // Phonetic transliteration variation (Muhammad vs Mohammad)
        let pep_res = screener
            .screen_individual("Muhammad Zaher Karimi", None)
            .await;
        assert!(pep_res.top_score >= 0.85);
        assert_ne!(pep_res.disposition, SanctionsDisposition::Clear);

        // Arabic Yeh/Kaf variant against Dari canonical alias
        let dari_res = screener
            .screen_individual("سراج الدين حقاني", None)
            .await;
        assert_eq!(dari_res.disposition, SanctionsDisposition::BlockAndFileStr);

        // Clean ordinary customer
        let clean = screener.screen_individual("احمد فرهاد نوری", None).await;
        assert_eq!(clean.disposition, SanctionsDisposition::Clear);
    }

    #[tokio::test]
    async fn ballerine_case_manager_enforces_maker_checker_on_mlro_override() {
        let screener = WatchmanScreener::with_baseline_registry();
        let manager = KycCaseManager::new();

        let hit = screener
            .screen_individual("Sirajuddin Haqqani", None)
            .await;
        let case = manager
            .open_case(Uuid::now_v7(), "Test Subject".into(), "1400-****-12".into(), 2, &hit)
            .await;
        assert_eq!(case.status, KycCaseStatus::EscalatedToMlro);

        let officer_1 = Uuid::now_v7();
        let officer_2 = Uuid::now_v7();

        // First approval records Maker and keeps EscalatedToMlro until Checker confirms
        let step1 = manager
            .decide_case(case.case_id, officer_1, KycCaseStatus::Approved, "False positive check".into())
            .await
            .unwrap();
        assert_eq!(step1.status, KycCaseStatus::EscalatedToMlro);
        assert_eq!(step1.maker_admin_id, Some(officer_1));

        // Same officer cannot act as Checker
        assert!(
            manager
                .decide_case(case.case_id, officer_1, KycCaseStatus::Approved, "Self approve".into())
                .await
                .is_err()
        );

        // Second distinct MLRO officer completes approval
        let step2 = manager
            .decide_case(case.case_id, officer_2, KycCaseStatus::Approved, "Confirmed false positive".into())
            .await
            .unwrap();
        assert_eq!(step2.status, KycCaseStatus::Approved);
        assert_eq!(step2.checker_admin_id, Some(officer_2));
    }
}
