/// Pure Dart Domain State Machine for 8-Stage Forensic e-Tazkira & Passport KYC.
/// Automatically skips Stage 4 (`docBack`) for Passport holders and supports surgical single-stage repair.
enum KycDocumentKind { eTazkira, passport }

enum KycStage {
  personalDetails,
  documentType,
  docFront,
  docBack,
  liveSelfie,
  addressProvince,
  consentSignature,
  complianceReview,
}

class KycFlowState {
  const KycFlowState({
    required this.docKind,
    required this.currentStage,
    this.frontSha256,
    this.backSha256,
    this.selfieSha256,
    this.rejectedStage,
    this.rejectionReasonDari,
  });

  final KycDocumentKind docKind;
  final KycStage currentStage;
  final String? frontSha256;
  final String? backSha256;
  final String? selfieSha256;
  final KycStage? rejectedStage;
  final String? rejectionReasonDari;

  KycStage nextStage() {
    switch (currentStage) {
      case KycStage.personalDetails:
        return KycStage.documentType;
      case KycStage.documentType:
        return KycStage.docFront;
      case KycStage.docFront:
        return docKind == KycDocumentKind.passport ? KycStage.liveSelfie : KycStage.docBack;
      case KycStage.docBack:
        return KycStage.liveSelfie;
      case KycStage.liveSelfie:
        return KycStage.addressProvince;
      case KycStage.addressProvince:
        return KycStage.consentSignature;
      case KycStage.consentSignature:
      case KycStage.complianceReview:
        return KycStage.complianceReview;
    }
  }

  /// Surgical repair: returns user directly to the single rejected artifact stage without resetting prior uploads.
  KycFlowState withSurgicalRejection(KycStage stage, String reasonDari) {
    return KycFlowState(
      docKind: docKind,
      currentStage: stage,
      frontSha256: frontSha256,
      backSha256: backSha256,
      selfieSha256: selfieSha256,
      rejectedStage: stage,
      rejectionReasonDari: reasonDari,
    );
  }
}
