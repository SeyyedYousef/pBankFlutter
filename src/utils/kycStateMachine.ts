import type { KycBinaryForensicsReport } from './kycBinaryForensics';

export type KycDocumentType = 'etazkira' | 'passport';

export type KycStatus = 'unverified' | 'pending' | 'verified' | 'rejected';

export type KycCaptureSlot = 'front' | 'back' | 'selfie';

export type KycStepId =
  | 'intro'
  | 'camera_permission'
  | 'front_guide'
  | 'front_capture'
  | 'front_review'
  | 'back_guide'
  | 'back_capture'
  | 'back_review'
  | 'selfie_guide'
  | 'selfie_capture'
  | 'selfie_review'
  | 'final_review'
  | 'post_submit';

export type CameraPermissionState = 'prompt' | 'granted' | 'denied';

export interface CapturedPhotoAsset {
  dataUrl: string;
  capturedAtMs: number;
  qualityWarningFa: string | null;
  avgLuma: number;
  sharpnessScore: number;
  forensics?: KycBinaryForensicsReport;
}

export interface KycExtractedIdentity {
  fullNameFa: string;
  fatherNameFa: string;
  documentNumber: string;
  birthDateFa: string;
}

export interface KycFlowState {
  step: KycStepId;
  briefingAcknowledged: boolean;
  supportTicketId: string;
  docType: KycDocumentType;
  cameraPermission: CameraPermissionState;
  photos: {
    front: CapturedPhotoAsset | null;
    back: CapturedPhotoAsset | null;
    selfie: CapturedPhotoAsset | null;
  };
  identity: KycExtractedIdentity;
  repairTarget: KycCaptureSlot | null;
  isSubmitting: boolean;
  uploadProgress: number;
  submitErrorFa: string | null;
  status: KycStatus;
  rejectionReasonFa: string | null;
  rejectionTarget: KycCaptureSlot | null;
}

export interface KycStepperItem {
  id: 'front' | 'back' | 'selfie' | 'confirm';
  labelFa: string;
}

export interface KycStepperMeta {
  visible: boolean;
  currentIndex: number; // 0-based active step
  totalSteps: number;
  currentLabelFa: string;
  steps: KycStepperItem[];
}

export interface ImageQualityAnalysis {
  isTooDark: boolean;
  isBlurry: boolean;
  warningFa: string | null;
}

export type KycAction =
  | { type: 'ACKNOWLEDGE_BRIEFING' }
  | { type: 'RETURN_TO_BRIEFING' }
  | { type: 'SELECT_DOC_TYPE'; docType: KycDocumentType }
  | { type: 'START_FLOW' }
  | { type: 'CAMERA_PERMISSION_GRANTED' }
  | { type: 'CAMERA_PERMISSION_DENIED' }
  | { type: 'RETRY_CAMERA_PERMISSION' }
  | { type: 'OPEN_CAPTURE'; slot: KycCaptureSlot }
  | { type: 'REOPEN_GUIDE'; slot: KycCaptureSlot }
  | { type: 'PHOTO_CAPTURED'; slot: KycCaptureSlot; asset: CapturedPhotoAsset }
  | { type: 'RETAKE_PHOTO'; slot: KycCaptureSlot }
  | { type: 'CONFIRM_PHOTO'; slot: KycCaptureSlot }
  | { type: 'EDIT_SINGLE_SLOT'; slot: KycCaptureSlot }
  | { type: 'UPDATE_IDENTITY'; patch: Partial<KycExtractedIdentity> }
  | { type: 'SUBMIT_START' }
  | { type: 'SUBMIT_PROGRESS'; progress: number }
  | { type: 'SUBMIT_NETWORK_ERROR'; errorFa: string }
  | { type: 'SUBMIT_SUCCESS' }
  | { type: 'SET_STATUS_VERIFIED' }
  | {
      type: 'SET_STATUS_REJECTED';
      reasonFa: string;
      target: KycCaptureSlot;
    }
  | { type: 'START_REPAIR_REJECTED' }
  | { type: 'GO_BACK' };

export const DEFAULT_EXTRACTED_IDENTITY: KycExtractedIdentity = {
  fullNameFa: 'یوسف معتمدی',
  fatherNameFa: 'محمد کریم',
  documentNumber: '1400-0402-98124',
  birthDateFa: '۲۴ ثور ۱۳۷۶',
};

export function createInitialKycState(params?: {
  initialStatus?: KycStatus;
  initialRejectionReasonFa?: string | null;
  initialRejectionTarget?: KycCaptureSlot | null;
  initialIdentity?: Partial<KycExtractedIdentity>;
  supportTicketId?: string;
}): KycFlowState {
  const status = params?.initialStatus ?? 'unverified';
  const startStep: KycStepId =
    status === 'unverified' ? 'intro' : 'post_submit';

  return {
    step: startStep,
    briefingAcknowledged: false,
    supportTicketId: params?.supportTicketId ?? 'PB-KYC-84920',
    docType: 'etazkira',
    cameraPermission: 'prompt',
    photos: {
      front: null,
      back: null,
      selfie: null,
    },
    identity: {
      ...DEFAULT_EXTRACTED_IDENTITY,
      ...(params?.initialIdentity || {}),
    },
    repairTarget: null,
    isSubmitting: false,
    uploadProgress: 0,
    submitErrorFa: null,
    status,
    rejectionReasonFa: params?.initialRejectionReasonFa ?? null,
    rejectionTarget: params?.initialRejectionTarget ?? null,
  };
}

export function analyzeImageQualityMetrics(
  avgLuma: number,
  sharpnessScore: number
): ImageQualityAnalysis {
  const isTooDark = avgLuma < 52;
  const isBlurry = sharpnessScore < 14;

  if (isTooDark && isBlurry) {
    return {
      isTooDark,
      isBlurry,
      warningFa:
        'نور محیط کم است و عکس کمی تار به نظر می‌رسد؛ برای تأیید سریع‌تر در نور بهتر دوباره عکاسی کنید.',
    };
  }
  if (isTooDark) {
    return {
      isTooDark,
      isBlurry,
      warningFa:
        'نور محیط کمی تاریک است؛ مطمئن شوید تمام نوشته‌های سند به وضوح دیده می‌شوند.',
    };
  }
  if (isBlurry) {
    return {
      isTooDark,
      isBlurry,
      warningFa:
        'عکس کمی تار به نظر می‌رسد؛ در صورت ناخوانا بودن نوشته‌ها، گزینه «عکاسی دوباره» را بزنید.',
    };
  }
  return {
    isTooDark: false,
    isBlurry: false,
    warningFa: null,
  };
}

export function getKycStepperMeta(
  step: KycStepId,
  docType: KycDocumentType
): KycStepperMeta {
  const steps: KycStepperItem[] =
    docType === 'passport'
      ? [
          { id: 'front', labelFa: 'صفحه پاسپورت' },
          { id: 'selfie', labelFa: 'عکس سلفی' },
          { id: 'confirm', labelFa: 'ارسال مدارک' },
        ]
      : [
          { id: 'front', labelFa: 'روی تذکره' },
          { id: 'back', labelFa: 'پشت تذکره' },
          { id: 'selfie', labelFa: 'عکس سلفی' },
          { id: 'confirm', labelFa: 'ارسال مدارک' },
        ];

  if (step === 'post_submit') {
    return {
      visible: false,
      currentIndex: steps.length - 1,
      totalSteps: steps.length,
      currentLabelFa: 'ارسال مدارک',
      steps,
    };
  }

  let activeId: KycStepperItem['id'] = 'front';
  if (
    step === 'intro' ||
    step === 'camera_permission' ||
    step === 'front_guide' ||
    step === 'front_capture' ||
    step === 'front_review'
  ) {
    activeId = 'front';
  } else if (
    step === 'back_guide' ||
    step === 'back_capture' ||
    step === 'back_review'
  ) {
    activeId = docType === 'passport' ? 'selfie' : 'back';
  } else if (
    step === 'selfie_guide' ||
    step === 'selfie_capture' ||
    step === 'selfie_review'
  ) {
    activeId = 'selfie';
  } else if (step === 'final_review') {
    activeId = 'confirm';
  }

  const currentIndex = Math.max(
    0,
    steps.findIndex((s) => s.id === activeId)
  );

  return {
    visible: true,
    currentIndex,
    totalSteps: steps.length,
    currentLabelFa: steps[currentIndex]?.labelFa ?? steps[0].labelFa,
    steps,
  };
}

function guideStepForSlot(slot: KycCaptureSlot): KycStepId {
  if (slot === 'front') return 'front_guide';
  if (slot === 'back') return 'back_guide';
  return 'selfie_guide';
}

function captureStepForSlot(slot: KycCaptureSlot): KycStepId {
  if (slot === 'front') return 'front_capture';
  if (slot === 'back') return 'back_capture';
  return 'selfie_capture';
}

function reviewStepForSlot(slot: KycCaptureSlot): KycStepId {
  if (slot === 'front') return 'front_review';
  if (slot === 'back') return 'back_review';
  return 'selfie_review';
}

export function kycReducer(
  state: KycFlowState,
  action: KycAction
): KycFlowState {
  switch (action.type) {
    case 'ACKNOWLEDGE_BRIEFING': {
      return {
        ...state,
        briefingAcknowledged: true,
      };
    }

    case 'RETURN_TO_BRIEFING': {
      return {
        ...state,
        briefingAcknowledged: false,
      };
    }

    case 'SELECT_DOC_TYPE': {
      const nextIdentity: KycExtractedIdentity =
        action.docType === 'passport'
          ? {
              ...state.identity,
              documentNumber:
                state.identity.documentNumber.startsWith('P')
                  ? state.identity.documentNumber
                  : 'P04829173',
            }
          : {
              ...state.identity,
              documentNumber:
                state.identity.documentNumber.startsWith('P')
                  ? '1400-0402-98124'
                  : state.identity.documentNumber,
            };
      return {
        ...state,
        docType: action.docType,
        identity: nextIdentity,
      };
    }

    case 'START_FLOW': {
      const targetSlot: KycCaptureSlot = state.repairTarget ?? 'front';
      if (state.cameraPermission === 'granted') {
        return {
          ...state,
          briefingAcknowledged: true,
          step: guideStepForSlot(targetSlot),
          submitErrorFa: null,
        };
      }
      return {
        ...state,
        briefingAcknowledged: true,
        step: 'camera_permission',
        submitErrorFa: null,
      };
    }

    case 'CAMERA_PERMISSION_GRANTED': {
      const targetSlot: KycCaptureSlot = state.repairTarget ?? 'front';
      return {
        ...state,
        briefingAcknowledged: true,
        cameraPermission: 'granted',
        step: guideStepForSlot(targetSlot),
      };
    }

    case 'CAMERA_PERMISSION_DENIED': {
      return {
        ...state,
        cameraPermission: 'denied',
        step: 'camera_permission',
      };
    }

    case 'RETRY_CAMERA_PERMISSION': {
      return {
        ...state,
        cameraPermission: 'prompt',
        step: 'camera_permission',
      };
    }

    case 'OPEN_CAPTURE': {
      return {
        ...state,
        step: captureStepForSlot(action.slot),
      };
    }

    case 'REOPEN_GUIDE': {
      return {
        ...state,
        step: guideStepForSlot(action.slot),
      };
    }

    case 'PHOTO_CAPTURED': {
      return {
        ...state,
        photos: {
          ...state.photos,
          [action.slot]: action.asset,
        },
        step: reviewStepForSlot(action.slot),
      };
    }

    case 'RETAKE_PHOTO': {
      return {
        ...state,
        step: captureStepForSlot(action.slot),
      };
    }

    case 'CONFIRM_PHOTO': {
      // Single-step edit or single-step rejection repair returns straight to final review!
      if (state.repairTarget === action.slot) {
        return {
          ...state,
          repairTarget: null,
          step: 'final_review',
        };
      }

      if (action.slot === 'front') {
        if (state.docType === 'passport') {
          return {
            ...state,
            step: 'selfie_guide',
          };
        }
        return {
          ...state,
          step: 'back_guide',
        };
      }

      if (action.slot === 'back') {
        return {
          ...state,
          step: 'selfie_guide',
        };
      }

      return {
        ...state,
        step: 'final_review',
      };
    }

    case 'EDIT_SINGLE_SLOT': {
      const nextStep =
        state.cameraPermission === 'granted'
          ? guideStepForSlot(action.slot)
          : 'camera_permission';
      return {
        ...state,
        repairTarget: action.slot,
        step: nextStep,
        submitErrorFa: null,
      };
    }

    case 'UPDATE_IDENTITY': {
      return {
        ...state,
        identity: {
          ...state.identity,
          ...action.patch,
        },
      };
    }

    case 'SUBMIT_START': {
      if (state.isSubmitting) return state;
      return {
        ...state,
        isSubmitting: true,
        uploadProgress: 12,
        submitErrorFa: null,
      };
    }

    case 'SUBMIT_PROGRESS': {
      if (!state.isSubmitting) return state;
      return {
        ...state,
        uploadProgress: Math.min(100, Math.max(0, action.progress)),
      };
    }

    case 'SUBMIT_NETWORK_ERROR': {
      return {
        ...state,
        isSubmitting: false,
        uploadProgress: 0,
        submitErrorFa: action.errorFa,
      };
    }

    case 'SUBMIT_SUCCESS': {
      return {
        ...state,
        isSubmitting: false,
        uploadProgress: 100,
        submitErrorFa: null,
        status: 'pending',
        rejectionReasonFa: null,
        rejectionTarget: null,
        step: 'post_submit',
      };
    }

    case 'SET_STATUS_VERIFIED': {
      return {
        ...state,
        status: 'verified',
        rejectionReasonFa: null,
        rejectionTarget: null,
        step: 'post_submit',
      };
    }

    case 'SET_STATUS_REJECTED': {
      return {
        ...state,
        status: 'rejected',
        rejectionReasonFa: action.reasonFa,
        rejectionTarget: action.target,
        step: 'post_submit',
      };
    }

    case 'START_REPAIR_REJECTED': {
      const target: KycCaptureSlot = state.rejectionTarget ?? 'front';
      const nextStep =
        state.cameraPermission === 'granted'
          ? guideStepForSlot(target)
          : 'camera_permission';
      return {
        ...state,
        repairTarget: target,
        submitErrorFa: null,
        step: nextStep,
      };
    }

    case 'GO_BACK': {
      if (state.isSubmitting) return state;

      // If user was repairing a single slot, going back from its guide returns to final_review or post_submit
      if (
        state.repairTarget &&
        (state.step === guideStepForSlot(state.repairTarget) ||
          state.step === 'camera_permission')
      ) {
        return {
          ...state,
          repairTarget: null,
          step: state.status === 'rejected' ? 'post_submit' : 'final_review',
        };
      }

      switch (state.step) {
        case 'camera_permission':
        case 'front_guide':
          return { ...state, step: 'intro', briefingAcknowledged: true };
        case 'front_capture':
          return { ...state, step: 'front_guide' };
        case 'front_review':
          return { ...state, step: 'front_capture' };
        case 'back_guide':
          return { ...state, step: 'front_review' };
        case 'back_capture':
          return { ...state, step: 'back_guide' };
        case 'back_review':
          return { ...state, step: 'back_capture' };
        case 'selfie_guide':
          return {
            ...state,
            step: state.docType === 'passport' ? 'front_review' : 'back_review',
          };
        case 'selfie_capture':
          return { ...state, step: 'selfie_guide' };
        case 'selfie_review':
          return { ...state, step: 'selfie_capture' };
        case 'final_review':
          return { ...state, step: 'selfie_review' };
        default:
          return state;
      }
    }

    default:
      return state;
  }
}
