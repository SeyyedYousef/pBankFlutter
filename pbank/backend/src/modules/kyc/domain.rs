//! Pure Hexagonal Domain: 8-Stage Forensic e-Tazkira & Passport KYC State Machine.
//!
//! Features:
//! - Automatic skipping of Stage 4 (`DocBack`) when the user selects `Passport`
//! - Resumable session state with exact SHA-256 forensic binding per uploaded capture
//! - Surgical single-stage rejection repair (user re-captures ONLY the rejected artifact)

use serde::{Deserialize, Serialize};
use thiserror::Error;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum KycDocType {
    ETazkira,
    PaperTazkira,
    Passport,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
pub enum KycStage {
    PersonalDetails = 1,
    DocumentTypeSelection = 2,
    DocFrontCapture = 3,
    DocBackCapture = 4,
    LiveSelfieCapture = 5,
    AddressAndProvince = 6,
    ConsentAndSignature = 7,
    ComplianceReview = 8,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum KycReviewStatus {
    InProgress,
    SubmittedUnderReview,
    ActionRequired,
    ApprovedTier2,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ForensicEvidence {
    pub sha256_hex: String,
    pub mean_luma: u16,
    pub laplacian_variance_x10: u32,
    pub glare_permille: u16,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct KycSubmission {
    pub doc_type: KycDocType,
    pub current_stage: KycStage,
    pub status: KycReviewStatus,
    pub front_evidence: Option<ForensicEvidence>,
    pub back_evidence: Option<ForensicEvidence>,
    pub selfie_evidence: Option<ForensicEvidence>,
    pub rejected_stage: Option<KycStage>,
    pub rejection_reason_dari: Option<String>,
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum KycDomainError {
    #[error("تصویر ارسال‌شده معیارهای کیفیت نوری و وضوح را ندارد")]
    ForensicGateFailed,
    #[error("هش SHA-256 معتبر نیست")]
    InvalidSha256Digest,
    #[error("پاسپورت نیازی به تصویر پشت سند ندارد")]
    PassportDoesNotRequireBack,
    #[error("پیش از ارسال نهایی تمام مراحل الزامی باید تکمیل شوند")]
    IncompleteStages,
}

impl KycSubmission {
    pub fn start(doc_type: KycDocType) -> Self {
        Self {
            doc_type,
            current_stage: KycStage::PersonalDetails,
            status: KycReviewStatus::InProgress,
            front_evidence: None,
            back_evidence: None,
            selfie_evidence: None,
            rejected_stage: None,
            rejection_reason_dari: None,
        }
    }

    /// Computes next stage, automatically skipping `DocBackCapture` for Passport holders.
    pub fn next_stage(&self) -> KycStage {
        match self.current_stage {
            KycStage::PersonalDetails => KycStage::DocumentTypeSelection,
            KycStage::DocumentTypeSelection => KycStage::DocFrontCapture,
            KycStage::DocFrontCapture => match self.doc_type {
                KycDocType::ETazkira | KycDocType::PaperTazkira => KycStage::DocBackCapture,
                KycDocType::Passport => KycStage::LiveSelfieCapture,
            },
            KycStage::DocBackCapture => KycStage::LiveSelfieCapture,
            KycStage::LiveSelfieCapture => KycStage::AddressAndProvince,
            KycStage::AddressAndProvince => KycStage::ConsentAndSignature,
            KycStage::ConsentAndSignature | KycStage::ComplianceReview => {
                KycStage::ComplianceReview
            }
        }
    }

    /// Attaches a forensically verified document or selfie capture.
    pub fn attach_evidence(
        &mut self,
        stage: KycStage,
        evidence: ForensicEvidence,
    ) -> Result<(), KycDomainError> {
        if evidence.sha256_hex.len() != 64
            || !evidence.sha256_hex.chars().all(|c| c.is_ascii_hexdigit())
        {
            return Err(KycDomainError::InvalidSha256Digest);
        }
        // Mirror native_core thresholds: luma [42, 228], laplacian >= 85.0 (x10 = 850), glare <= 8.5% (85 permille)
        if !(42..=228).contains(&evidence.mean_luma)
            || evidence.laplacian_variance_x10 < 850
            || evidence.glare_permille > 85
        {
            return Err(KycDomainError::ForensicGateFailed);
        }

        match stage {
            KycStage::DocFrontCapture => self.front_evidence = Some(evidence),
            KycStage::DocBackCapture => {
                if self.doc_type == KycDocType::Passport {
                    return Err(KycDomainError::PassportDoesNotRequireBack);
                }
                self.back_evidence = Some(evidence);
            }
            KycStage::LiveSelfieCapture => self.selfie_evidence = Some(evidence),
            _ => {}
        }

        // If repairing a surgical rejection on this exact stage, clear rejection marker
        if self.rejected_stage == Some(stage) {
            self.rejected_stage = None;
            self.rejection_reason_dari = None;
            self.status = KycReviewStatus::SubmittedUnderReview;
        } else {
            self.current_stage = self.next_stage();
        }
        Ok(())
    }

    /// Marks a single stage for surgical repair without forcing the user to restart KYC.
    pub fn request_surgical_repair(&mut self, stage: KycStage, reason_dari: String) {
        self.status = KycReviewStatus::ActionRequired;
        self.rejected_stage = Some(stage);
        self.rejection_reason_dari = Some(reason_dari);
        self.current_stage = stage;
    }

    pub fn submit_for_review(&mut self) -> Result<(), KycDomainError> {
        let back_ok = match self.doc_type {
            KycDocType::ETazkira | KycDocType::PaperTazkira => self.back_evidence.is_some(),
            KycDocType::Passport => true,
        };
        if self.front_evidence.is_none() || !back_ok || self.selfie_evidence.is_none() {
            return Err(KycDomainError::IncompleteStages);
        }
        self.current_stage = KycStage::ComplianceReview;
        self.status = KycReviewStatus::SubmittedUnderReview;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn valid_evidence() -> ForensicEvidence {
        ForensicEvidence {
            sha256_hex: "a".repeat(64),
            mean_luma: 130,
            laplacian_variance_x10: 1450,
            glare_permille: 12,
        }
    }

    #[test]
    fn passport_automatically_skips_doc_back_stage() {
        let mut kyc = KycSubmission::start(KycDocType::Passport);
        kyc.current_stage = KycStage::DocFrontCapture;
        kyc.attach_evidence(KycStage::DocFrontCapture, valid_evidence())
            .unwrap();
        assert_eq!(kyc.current_stage, KycStage::LiveSelfieCapture);
    }

    #[test]
    fn surgical_repair_resumes_only_rejected_stage() {
        let mut kyc = KycSubmission::start(KycDocType::ETazkira);
        kyc.attach_evidence(KycStage::DocFrontCapture, valid_evidence()).unwrap();
        kyc.attach_evidence(KycStage::DocBackCapture, valid_evidence()).unwrap();
        kyc.attach_evidence(KycStage::LiveSelfieCapture, valid_evidence()).unwrap();
        kyc.submit_for_review().unwrap();

        kyc.request_surgical_repair(
            KycStage::LiveSelfieCapture,
            "نور محیط سلفی کم بود؛ لطفاً دوباره در روشنایی بگیرید".into(),
        );
        assert_eq!(kyc.current_stage, KycStage::LiveSelfieCapture);
        assert_eq!(kyc.status, KycReviewStatus::ActionRequired);

        kyc.attach_evidence(KycStage::LiveSelfieCapture, valid_evidence()).unwrap();
        assert_eq!(kyc.status, KycReviewStatus::SubmittedUnderReview);
        assert!(kyc.front_evidence.is_some());
        assert!(kyc.back_evidence.is_some());
    }
}
