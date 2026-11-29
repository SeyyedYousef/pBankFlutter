//! KYC Application Service: 8-Stage e-Tazkira/Passport Session Orchestrator & KMS Pre-Signed Vault Ticket.

use chrono::{DateTime, Duration, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::modules::kyc::domain::{
    ForensicEvidence, KycDocType, KycDomainError, KycStage, KycSubmission,
};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct KycUploadTicket {
    pub submission_id: Uuid,
    pub stage: KycStage,
    pub object_key: String,
    pub required_sha256_hex: String,
    pub kms_encryption_header: &'static str,
    pub expires_at: DateTime<Utc>,
}

pub struct KycApplicationService;

impl KycApplicationService {
    pub fn start_session(doc_type: KycDocType) -> (Uuid, KycSubmission) {
        (Uuid::now_v7(), KycSubmission::start(doc_type))
    }

    /// Validates on-device Rust FFI forensic report and issues a short-lived KMS-encrypted upload ticket.
    pub fn verify_and_issue_upload_ticket(
        submission_id: Uuid,
        submission: &mut KycSubmission,
        stage: KycStage,
        evidence: ForensicEvidence,
    ) -> Result<KycUploadTicket, KycDomainError> {
        let sha256_copy = evidence.sha256_hex.clone();
        submission.attach_evidence(stage, evidence)?;
        Ok(KycUploadTicket {
            submission_id,
            stage,
            object_key: format!("kyc-vault/{submission_id}/{stage:?}.enc"),
            required_sha256_hex: sha256_copy,
            kms_encryption_header: "aws:kms",
            expires_at: Utc::now() + Duration::minutes(10),
        })
    }
}
