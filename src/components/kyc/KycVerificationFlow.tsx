import React, { useEffect, useReducer, useRef, useState } from 'react';
import {
  AlertCircle,
  ArrowRight,
  Camera,
  Check,
  CheckCircle2,
  Clock,
  CreditCard,
  Edit3,
  Headphones,
  Lock,
  RefreshCw,
  Send,
  ShieldCheck,
  UserCheck,
  WifiOff,
  X,
  Zap,
} from 'lucide-react';
import {
  createInitialKycState,
  getKycStepperMeta,
  kycReducer,
  type KycCaptureSlot,
  type KycDocumentType,
  type KycExtractedIdentity,
  type KycStatus,
} from '../../utils/kycStateMachine';
import { toPersianDigits } from '../../utils/pbankLogic';
import { triggerHaptic } from '../../utils/haptics';
import { KycStepper } from './KycStepper';
import {
  AfghanETazkiraBackIllustration,
  AfghanETazkiraFrontIllustration,
  AfghanSelfieGuideIllustration,
  DocumentDoDontRow,
  REAL_KYC_ASSETS,
  SelfieRulesGrid,
} from './KycVisualAssets';
import { KycSmartCamera } from './KycSmartCamera';
import { KycCaptureReview } from './KycCaptureReview';

interface KycVerificationFlowProps {
  isOpen: boolean;
  onClose: () => void;
  contextReason?: 'send_blocked' | 'manual';
  initialStatus: KycStatus;
  initialRejectionReasonFa?: string | null;
  initialRejectionTarget?: KycCaptureSlot | null;
  initialIdentity?: Partial<KycExtractedIdentity>;
  onSubmitted: (payload: {
    docType: KycDocumentType;
    identity: KycExtractedIdentity;
    ticketId: string;
  }) => void;
  onVerified: (payload: {
    identity: KycExtractedIdentity;
    continueToSend: boolean;
    ticketId: string;
  }) => void;
  onRejected: (payload: {
    reasonFa: string;
    target: KycCaptureSlot;
    ticketId: string;
  }) => void;
}

function getSlotLabelFa(slot: KycCaptureSlot): string {
  if (slot === 'front') return 'عکس روی تذکره';
  if (slot === 'back') return 'عکس پشت تذکره';
  return 'عکس سلفی زنده';
}

export const KycVerificationFlow: React.FC<KycVerificationFlowProps> = ({
  isOpen,
  onClose,
  contextReason = 'manual',
  initialStatus,
  initialRejectionReasonFa = null,
  initialRejectionTarget = null,
  initialIdentity,
  onSubmitted,
  onVerified,
  onRejected,
}) => {
  const [state, dispatch] = useReducer(
    kycReducer,
    {
      initialStatus,
      initialRejectionReasonFa,
      initialRejectionTarget,
      initialIdentity,
    },
    (init) => createInitialKycState(init)
  );

  const [isSupportDeskOpen, setIsSupportDeskOpen] = useState<boolean>(false);
  const [selectedRejectSlot, setSelectedRejectSlot] =
    useState<KycCaptureSlot>('front');

  const uploadTimerRef = useRef<number | null>(null);

  useEffect(() => {
    return () => {
      if (uploadTimerRef.current !== null) {
        window.clearInterval(uploadTimerRef.current);
      }
    };
  }, []);

  if (!isOpen) return null;

  const stepperMeta = getKycStepperMeta(state.step, state.docType);

  const handleAcknowledgeBriefing = () => {
    triggerHaptic('medium');
    dispatch({ type: 'ACKNOWLEDGE_BRIEFING' });
  };

  const handleStartStepOne = () => {
    triggerHaptic('medium');
    dispatch({ type: 'SELECT_DOC_TYPE', docType: 'etazkira' });
    dispatch({ type: 'START_FLOW' });
    dispatch({ type: 'CAMERA_PERMISSION_GRANTED' });
  };

  const handleSubmitVerification = () => {
    if (state.isSubmitting) return;

    if (typeof navigator !== 'undefined' && navigator.onLine === false) {
      triggerHaptic('error');
      dispatch({
        type: 'SUBMIT_NETWORK_ERROR',
        errorFa:
          'اتصال اینترنت قطع است. عکس‌های شما ذخیره شده؛ پس از وصل شدن اینترنت دوباره تلاش کنید.',
      });
      return;
    }

    triggerHaptic('heavy');
    dispatch({ type: 'SUBMIT_START' });
    let progress = 25;

    uploadTimerRef.current = window.setInterval(() => {
      progress += 25;
      if (progress >= 100) {
        if (uploadTimerRef.current !== null) {
          window.clearInterval(uploadTimerRef.current);
          uploadTimerRef.current = null;
        }
        dispatch({ type: 'SUBMIT_PROGRESS', progress: 100 });
        setTimeout(() => {
          triggerHaptic('success');
          dispatch({ type: 'SUBMIT_SUCCESS' });
          onSubmitted({
            docType: state.docType,
            identity: state.identity,
            ticketId: state.supportTicketId,
          });
        }, 180);
      } else {
        dispatch({ type: 'SUBMIT_PROGRESS', progress });
      }
    }, 140);
  };

  // =========================================================================
  // FULL-SCREEN LIVE CAMERA STAGES (Zero Gallery Upload Allowed)
  // =========================================================================
  if (
    state.step === 'front_capture' ||
    state.step === 'back_capture' ||
    state.step === 'selfie_capture'
  ) {
    const slot: KycCaptureSlot =
      state.step === 'front_capture'
        ? 'front'
        : state.step === 'back_capture'
          ? 'back'
          : 'selfie';

    return (
      <KycSmartCamera
        slot={slot}
        docType={state.docType}
        stepperMeta={stepperMeta}
        onCapture={(asset) =>
          dispatch({ type: 'PHOTO_CAPTURED', slot, asset })
        }
        onOpenGuide={() => dispatch({ type: 'REOPEN_GUIDE', slot })}
        onBack={() => dispatch({ type: 'GO_BACK' })}
        onPermissionDenied={() =>
          dispatch({ type: 'CAMERA_PERMISSION_GRANTED' })
        }
      />
    );
  }

  // =========================================================================
  // FULL-SCREEN CAPTURE REVIEW STAGES
  // =========================================================================
  if (
    state.step === 'front_review' ||
    state.step === 'back_review' ||
    state.step === 'selfie_review'
  ) {
    const slot: KycCaptureSlot =
      state.step === 'front_review'
        ? 'front'
        : state.step === 'back_review'
          ? 'back'
          : 'selfie';
    const asset = state.photos[slot];

    if (asset) {
      return (
        <KycCaptureReview
          slot={slot}
          docType={state.docType}
          asset={asset}
          stepperMeta={stepperMeta}
          onConfirm={() => dispatch({ type: 'CONFIRM_PHOTO', slot })}
          onRetake={() => dispatch({ type: 'RETAKE_PHOTO', slot })}
          onBack={() => dispatch({ type: 'GO_BACK' })}
        />
      );
    }
  }

  // =========================================================================
  // DEDICATED FULL-SCREEN STEP GUIDES (Real e-Tazkira Photos in Their Proper Step)
  // =========================================================================
  if (
    state.step === 'front_guide' ||
    state.step === 'back_guide' ||
    state.step === 'selfie_guide'
  ) {
    const slot: KycCaptureSlot =
      state.step === 'front_guide'
        ? 'front'
        : state.step === 'back_guide'
          ? 'back'
          : 'selfie';

    const headerTitle =
      slot === 'front'
        ? 'مرحله ۱: عکس روی تذکره'
        : slot === 'back'
          ? 'مرحله ۲: عکس پشت تذکره'
          : 'مرحله ۳: عکس سلفی زنده';

    const guideHeading =
      slot === 'front'
        ? 'عکاسی زنده از روی تذکره الکترونیکی'
        : slot === 'back'
          ? 'عکاسی زنده از پشت تذکره الکترونیکی'
          : 'گرفتن عکس سلفی زنده از صورت';

    const guideSubheading =
      slot === 'front'
        ? 'اصل تذکره خود را مثل نمونه زیر مقابل کمره بگذارید تا نام و شماره تذکره کاملاً واضح باشد:'
        : slot === 'back'
          ? 'تذکره را برگردانید و مثل نمونه زیر از پشت کارت با کمره عکس بگیرید:'
          : 'با کمره جلو یک عکس روشن از صورت خودتان بگیرید تا با عکس تذکره مطابقت داده شود:';

    const ctaText =
      slot === 'selfie'
        ? 'باز کردن کمره سلفی زنده'
        : 'باز کردن کمره و گرفتن عکس';

    return (
      <div className="fixed inset-0 z-[60] bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center">
        <div className="w-full max-w-[420px] min-h-[100dvh] max-h-[100dvh] flex flex-col bg-[#F4F5F3] dark:bg-[#0B0D0C] relative overflow-hidden">
          <header className="relative z-10 px-5 pt-4 pb-3.5 space-y-3 bg-white dark:bg-[#141816] border-b border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
            <div className="flex items-center justify-between">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  dispatch({ type: 'GO_BACK' });
                }}
                aria-label="بازگشت"
                className="w-11 h-11 -mr-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] transition-colors"
              >
                <ArrowRight className="w-5 h-5" />
              </button>
              <h1 className="text-[16px] font-black">{headerTitle}</h1>
              <button
                type="button"
                onClick={onClose}
                aria-label="بستن"
                className="w-11 h-11 -ml-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1] transition-colors"
              >
                <X className="w-5 h-5" />
              </button>
            </div>
            <KycStepper meta={stepperMeta} />
          </header>

          <main className="relative z-10 flex-1 overflow-y-auto px-5 py-4 space-y-3.5">
            <div className="space-y-1">
              <h2 className="text-[19px] font-black text-[#111512] dark:text-[#F3F5F2] leading-snug">
                {guideHeading}
              </h2>
              <p className="text-[13.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                {guideSubheading}
              </p>
            </div>

            {/* Real Redacted Specimen Shown in Its Proper Step */}
            <div className="pbank-surface-card rounded-[24px] p-3.5">
              {slot === 'front' && <AfghanETazkiraFrontIllustration />}
              {slot === 'back' && <AfghanETazkiraBackIllustration />}
              {slot === 'selfie' && <AfghanSelfieGuideIllustration />}
            </div>

            {/* Visual Quality Rules: 3-column visual cards for ID or 3-rule card for Selfie */}
            {slot === 'selfie' ? <SelfieRulesGrid /> : <DocumentDoDontRow />}

            {/* Live Capture Only Security Guarantee */}
            <div className="pbank-surface-card rounded-[18px] px-3.5 py-2.5 flex items-center gap-2.5 text-[12.5px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
              <Camera className="w-4 h-4 text-[#215928] dark:text-[#A8E66B] shrink-0" />
              <span>
                عکس باید همان لحظه با کمره گرفته شود (انتخاب از گالری غیرفعال است).
              </span>
            </div>
          </main>

          <footer className="relative z-10 px-5 pt-3 pb-[max(1.25rem,env(safe-area-inset-bottom))] bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
            <button
              type="button"
              data-testid="kyc-open-camera-btn"
              onClick={() => {
                triggerHaptic('medium');
                dispatch({ type: 'OPEN_CAPTURE', slot });
              }}
              className="pbank-btn-primary w-full min-h-[54px] rounded-full text-[15px] font-extrabold flex items-center justify-center gap-2"
            >
              <Camera className="w-4.5 h-4.5" />
              <span>{ctaText}</span>
            </button>
          </footer>
        </div>
      </div>
    );
  }

  // =========================================================================
  // STAGE 4: SIMPLE FINAL REVIEW & SEND TO SUPPORT (Zero Complex Forms!)
  // =========================================================================
  if (state.step === 'final_review') {
    const photoSlots: KycCaptureSlot[] = ['front', 'back', 'selfie'];
    const missingRequiredPhoto = photoSlots.some((s) => !state.photos[s]);

    return (
      <div className="fixed inset-0 z-[60] bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center">
        <div className="w-full max-w-[420px] min-h-[100dvh] max-h-[100dvh] flex flex-col bg-[#F4F5F3] dark:bg-[#0B0D0C] relative overflow-hidden">
          <header className="relative z-10 px-5 pt-4 pb-3.5 space-y-3 bg-white dark:bg-[#141816] border-b border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
            <div className="flex items-center justify-between">
              <button
                type="button"
                disabled={state.isSubmitting}
                onClick={() => {
                  triggerHaptic('light');
                  dispatch({ type: 'GO_BACK' });
                }}
                aria-label="بازگشت"
                className="w-11 h-11 -mr-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center disabled:opacity-40 transition-colors"
              >
                <ArrowRight className="w-5 h-5" />
              </button>
              <h1 className="text-[16px] font-black">بررسی و ارسال مدارک</h1>
              <button
                type="button"
                disabled={state.isSubmitting}
                onClick={onClose}
                aria-label="بستن"
                className="w-11 h-11 -ml-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1] disabled:opacity-40 transition-colors"
              >
                <X className="w-5 h-5" />
              </button>
            </div>
            <KycStepper meta={stepperMeta} />
          </header>

          <main className="relative z-10 flex-1 overflow-y-auto px-5 py-5 space-y-5">
            <div className="space-y-1.5">
              <h2 className="text-[20px] font-black text-[#111512] dark:text-[#F3F5F2]">
                ۳ عکس شما آماده ارسال است
              </h2>
              <p className="text-[14px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                اگر هر ۳ عکس واضح است، دکمه پایین را بزنید تا برای بررسی و تأیید به پشتیبانی پی‌بانک فرستاده شود.
              </p>
            </div>

            {/* Clean 3 Captured Photos Card */}
            <section className="pbank-surface-card rounded-[24px] px-4 py-1 divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
              {photoSlots.map((slot, index) => {
                const asset = state.photos[slot];
                const slotTitle = getSlotLabelFa(slot);
                return (
                  <div
                    key={slot}
                    className="py-3.5 flex items-center justify-between gap-2.5"
                  >
                    <div className="flex items-center gap-3 min-w-0">
                      <div className="w-15 h-11 rounded-xl overflow-hidden bg-[#ECEEEB] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] shrink-0 flex items-center justify-center">
                        {asset ? (
                          <img
                            src={asset.dataUrl}
                            alt={slotTitle}
                            referrerPolicy="no-referrer"
                            className="w-full h-full object-cover"
                          />
                        ) : (
                          <Camera className="w-4 h-4 text-[#66716A]" />
                        )}
                      </div>
                      <div className="min-w-0 space-y-0.5">
                        <div className="text-[14px] font-extrabold text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                          {toPersianDigits(index + 1)}. {slotTitle}
                        </div>
                        <div className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B]">
                          {asset ? 'ثبت با کمره زنده · آماده ارسال' : 'نیاز به گرفتن عکس'}
                        </div>
                      </div>
                    </div>

                    <button
                      type="button"
                      disabled={state.isSubmitting}
                      onClick={() => {
                        triggerHaptic('light');
                        dispatch({ type: 'EDIT_SINGLE_SLOT', slot });
                      }}
                      className="h-9 px-2.5 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] hover:bg-[#DCE0DA] dark:hover:bg-[#272F2A] text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] flex items-center gap-1.5 shrink-0 disabled:opacity-40 transition-colors whitespace-nowrap"
                    >
                      <Edit3 className="w-3.5 h-3.5" />
                      <span>عکاسی مجدد</span>
                    </button>
                  </div>
                );
              })}
            </section>

            {/* Upload Progress */}
            {state.isSubmitting && (
              <div className="pbank-surface-card rounded-[24px] p-4 space-y-2.5">
                <div className="flex items-center justify-between text-[13.5px] font-extrabold">
                  <span className="text-[#215928] dark:text-[#A8E66B]">
                    در حال ارسال امن مدارک به پشتیبانی…
                  </span>
                  <span
                    dir="ltr"
                    className="font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                  >
                    {toPersianDigits(state.uploadProgress)}٪
                  </span>
                </div>
                <div className="h-2 w-full rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] overflow-hidden">
                  <div
                    className="h-full rounded-full bg-[#215928] dark:bg-[#A8E66B] transition-all duration-150"
                    style={{ width: `${state.uploadProgress}%` }}
                  />
                </div>
              </div>
            )}

            {/* Network Error */}
            {state.submitErrorFa && (
              <div
                role="alert"
                className="rounded-[20px] bg-[#FEECEC] dark:bg-red-950/35 border border-[#B91C1C]/25 p-4 flex items-start gap-2.5"
              >
                <WifiOff className="w-5 h-5 text-[#B91C1C] dark:text-[#F87171] shrink-0 mt-0.5" />
                <p className="text-[13px] font-bold text-[#B91C1C] dark:text-[#F87171] leading-relaxed">
                  {state.submitErrorFa}
                </p>
              </div>
            )}

            <div className="flex items-center gap-2 px-1 text-[13px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
              <Lock className="w-4 h-4 shrink-0 text-[#215928] dark:text-[#A8E66B]" />
              <span>
                نام و مشخصات رسمی شما توسط پشتیبانی از روی تذکره الکترونیکی ثبت می‌شود.
              </span>
            </div>
          </main>

          <footer className="relative z-10 px-5 pt-3 pb-[max(1.25rem,env(safe-area-inset-bottom))] bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
            <button
              type="button"
              data-testid="kyc-submit-to-support-btn"
              disabled={state.isSubmitting || missingRequiredPhoto}
              onClick={handleSubmitVerification}
              className="pbank-btn-primary w-full min-h-[54px] rounded-full disabled:opacity-50 text-[15px] font-extrabold flex items-center justify-center gap-2"
            >
              {state.isSubmitting ? (
                <>
                  <RefreshCw className="w-4.5 h-4.5 animate-spin" />
                  <span>در حال ارسال…</span>
                </>
              ) : state.submitErrorFa ? (
                <>
                  <RefreshCw className="w-4.5 h-4.5" />
                  <span>تلاش دوباره</span>
                </>
              ) : (
                <>
                  <ShieldCheck className="w-4.5 h-4.5" />
                  <span>ارسال مدارک به پشتیبانی</span>
                </>
              )}
            </button>
          </footer>
        </div>
      </div>
    );
  }

  // =========================================================================
  // STAGE 5: POST-SUBMISSION (Sent to Support / Approved by Support / Rejected)
  // =========================================================================
  if (state.step === 'post_submit') {
    const repairSlot: KycCaptureSlot = state.rejectionTarget ?? 'front';
    const repairSlotLabel = getSlotLabelFa(repairSlot);

    return (
      <div className="fixed inset-0 z-[60] bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center">
        <div className="w-full max-w-[420px] min-h-[100dvh] max-h-[100dvh] flex flex-col bg-[#F4F5F3] dark:bg-[#0B0D0C] relative overflow-hidden">
          <header className="relative z-10 px-5 pt-4 pb-3.5 bg-white dark:bg-[#141816] border-b border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-between shrink-0">
            {state.status === 'pending' ? (
              <button
                type="button"
                data-testid="kyc-open-support-officer-desk"
                onClick={() => {
                  triggerHaptic('selection');
                  setIsSupportDeskOpen(true);
                }}
                className="h-9 px-3 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] text-[12px] font-extrabold text-[#215928] dark:text-[#A8E66B] flex items-center gap-1.5"
              >
                <Headphones className="w-3.5 h-3.5" />
                <span>تأیید پشتیبانی</span>
              </button>
            ) : (
              <div className="w-11" aria-hidden="true" />
            )}
            <h1 className="text-[16px] font-black">وضعیت احراز هویت</h1>
            <button
              type="button"
              onClick={onClose}
              aria-label="بستن"
              className="w-11 h-11 -ml-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1] transition-colors"
            >
              <X className="w-5 h-5" />
            </button>
          </header>

          <main className="relative z-10 flex-1 overflow-y-auto px-5 py-7 flex flex-col items-center justify-center">
            {/* 5A. PENDING — Simple & CalmTimeline, Zero Need to Message Support */}
            {state.status === 'pending' && (
              <div className="w-full space-y-5 text-center">
                <div className="w-16 h-16 rounded-2xl bg-[#FEF3C7] dark:bg-amber-950/45 text-[#92400E] dark:text-[#FBBF24] flex items-center justify-center mx-auto">
                  <Clock className="w-8 h-8" strokeWidth={2} />
                </div>

                <div className="space-y-1.5">
                  <h2 className="text-[22px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    مدارک شما ارسال شد
                  </h2>
                  <p className="text-[14px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-relaxed px-1">
                    در حال بررسی مدارک · نتیجه تا چند دقیقه دیگر اعلام می‌شود و نیازی به ارسال پیام به پشتیبانی نیست.
                  </p>
                </div>

                {/* 3-Step Visual Status Timeline */}
                <section className="pbank-surface-card rounded-[24px] px-5 py-2 divide-y divide-[#DCE0DA] dark:divide-[#272F2A] text-right">
                  <div className="py-3.5 flex items-center gap-3.5">
                    <span className="w-7 h-7 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
                      <Check className="w-4 h-4" strokeWidth={2.8} />
                    </span>
                    <div className="min-w-0 flex-1">
                      <div className="text-[14px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        ۱. دریافت ۳ عکس زنده تذکره و سلفی
                      </div>
                      <div className="text-[12.5px] font-medium text-[#215928] dark:text-[#A8E66B]">
                        انجام شد · کد پیگیری{' '}
                        <span dir="ltr" className="font-mono-tabular">
                          {state.supportTicketId}
                        </span>
                      </div>
                    </div>
                  </div>

                  <div className="py-3.5 flex items-center gap-3.5">
                    <span className="w-7 h-7 rounded-full bg-[#FEF3C7] dark:bg-amber-950/45 text-[#92400E] dark:text-[#FBBF24] flex items-center justify-center shrink-0">
                      <Clock className="w-4 h-4" strokeWidth={2.4} />
                    </span>
                    <div className="min-w-0 flex-1">
                      <div className="text-[14px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        ۲. تطبیق تذکره الکترونیکی توسط پشتیبانی
                      </div>
                      <div className="text-[12.5px] font-bold text-[#92400E] dark:text-[#FBBF24]">
                        در حال بررسی توسط کارشناس پشتیبانی
                      </div>
                    </div>
                  </div>

                  <div className="py-3.5 flex items-center gap-3.5 opacity-60">
                    <span className="w-7 h-7 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53] dark:text-[#9EA9A1] flex items-center justify-center shrink-0">
                      <ShieldCheck className="w-4 h-4" />
                    </span>
                    <div className="min-w-0 flex-1">
                      <div className="text-[14px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        ۳. فعال‌سازی خودکار ارسال پول و سقف ۵۰۰,۰۰۰ افغانی
                      </div>
                      <div className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
                        بلافاصله پس از تأیید پشتیبانی
                      </div>
                    </div>
                  </div>
                </section>
              </div>
            )}

            {/* 5B. VERIFIED BY SUPPORT */}
            {state.status === 'verified' && (
              <div className="w-full space-y-6 text-center">
                <div className="w-18 h-18 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center mx-auto">
                  <CheckCircle2 className="w-9 h-9" strokeWidth={2} />
                </div>

                <div className="space-y-2">
                  <h2 className="text-[22px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    هویت شما تأیید شد
                  </h2>
                  <p className="text-[14.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-relaxed px-2">
                    تمام خدمات حساب شامل ارسال پول، پرداخت بل برق و سقف روزانه ۵۰۰,۰۰۰ افغانی برای شما فعال است.
                  </p>
                </div>

                <div className="pbank-surface-card rounded-[24px] px-5 py-1 divide-y divide-[#DCE0DA] dark:divide-[#272F2A] text-right text-[14px]">
                  <div className="py-3.5 flex items-center justify-between">
                    <span className="text-[#505A53] dark:text-[#9EA9A1] font-medium">
                      نام ثبت‌شده
                    </span>
                    <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                      {state.identity.fullNameFa}
                    </span>
                  </div>
                  <div className="py-3.5 flex items-center justify-between">
                    <span className="text-[#505A53] dark:text-[#9EA9A1] font-medium">
                      سطح حساب
                    </span>
                    <span className="font-extrabold text-[#215928] dark:text-[#A8E66B]">
                      سطح ۲ · تأییدشده با تذکره الکترونیکی
                    </span>
                  </div>
                  <div className="py-3.5 flex items-center justify-between">
                    <span className="text-[#505A53] dark:text-[#9EA9A1] font-medium">
                      سقف روزانه حساب
                    </span>
                    <span className="font-extrabold text-[#215928] dark:text-[#A8E66B]">
                      ۵۰۰,۰۰۰ افغانی
                    </span>
                  </div>
                </div>
              </div>
            )}

            {/* 5C. REJECTED BY SUPPORT */}
            {state.status === 'rejected' && (
              <div className="w-full space-y-5 text-center">
                <div className="w-18 h-18 rounded-2xl bg-[#FEECEC] dark:bg-red-950/40 text-[#B91C1C] dark:text-[#F87171] flex items-center justify-center mx-auto">
                  <AlertCircle className="w-9 h-9" strokeWidth={1.9} />
                </div>

                <div className="space-y-1.5">
                  <h2 className="text-[21px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    نیاز به گرفتن دوباره یک عکس
                  </h2>
                  <p className="text-[14px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
                    بقیه مدارک شما درست است؛ فقط «{repairSlotLabel}» را دوباره با کمره بگیرید.
                  </p>
                </div>

                <div className="pbank-surface-card rounded-[24px] p-4 text-right space-y-1.5">
                  <div className="text-[12.5px] font-extrabold text-[#B91C1C] dark:text-[#F87171]">
                    توضیح پشتیبانی:
                  </div>
                  <p className="text-[14px] font-bold text-[#111512] dark:text-[#F3F5F2] leading-relaxed">
                    {state.rejectionReasonFa ||
                      'نوشته‌های تذکره واضح نیست. لطفاً تذکره را زیر نور کافی بگذارید و بدون لرزش دست دوباره عکس بگیرید.'}
                  </p>
                </div>
              </div>
            )}
          </main>

          <footer className="relative z-10 px-5 pt-3 pb-[max(1.25rem,env(safe-area-inset-bottom))] bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] space-y-2.5 shrink-0">
            {state.status === 'pending' && (
              <button
                type="button"
                onClick={onClose}
                className="pbank-btn-primary w-full min-h-[54px] rounded-full text-[15px] font-extrabold"
              >
                بازگشت به خانه
              </button>
            )}

            {state.status === 'verified' && (
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('success');
                  onClose();
                }}
                className="pbank-btn-primary w-full min-h-[54px] rounded-full text-[15px] font-extrabold"
              >
                {contextReason === 'send_blocked'
                  ? 'ادامه ارسال پول'
                  : 'بازگشت به خانه'}
              </button>
            )}

            {state.status === 'rejected' && (
              <>
                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('medium');
                    dispatch({ type: 'START_REPAIR_REJECTED' });
                  }}
                  className="pbank-btn-primary w-full min-h-[54px] rounded-full text-[15px] font-extrabold"
                >
                  عکاسی دوباره از {repairSlotLabel}
                </button>
                <button
                  type="button"
                  onClick={onClose}
                  className="pbank-btn-secondary w-full min-h-[48px] rounded-full text-[14px] font-extrabold"
                >
                  بازگشت
                </button>
              </>
            )}
          </footer>
        </div>

        {/* ================================================================= */}
        {/* SIMPLE SUPPORT APPROVAL SHEET (پنل ساده پشتیبانی برای تست تأیید)  */}
        {/* ================================================================= */}
        {isSupportDeskOpen && (
          <div
            role="dialog"
            aria-modal="true"
            aria-label="بررسی مدارک در پشتیبانی"
            onClick={() => setIsSupportDeskOpen(false)}
            className="fixed inset-0 z-[70] bg-[#0B0D0C]/70 backdrop-blur-sm flex items-end justify-center p-0 sm:p-4"
          >
            <div
              onClick={(e) => e.stopPropagation()}
              className="w-full max-w-[420px] bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] rounded-t-[28px] sm:rounded-[28px] px-5 pt-4 pb-6 space-y-4 shadow-2xl"
            >
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2.5">
                  <div className="w-10 h-10 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center">
                    <Headphones className="w-5 h-5" />
                  </div>
                  <div>
                    <div className="text-[15.5px] font-black">
                      بررسی مدارک توسط پشتیبانی
                    </div>
                    <div className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1]">
                      ۳ عکس زنده ارسالی کاربر
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => setIsSupportDeskOpen(false)}
                  aria-label="بستن"
                  className="w-10 h-10 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center"
                >
                  <X className="w-4.5 h-4.5" />
                </button>
              </div>

              <div className="grid grid-cols-3 gap-2">
                {(
                  [
                    {
                      slot: 'front' as const,
                      label: 'روی تذکره',
                      url:
                        state.photos.front?.dataUrl || REAL_KYC_ASSETS.front,
                    },
                    {
                      slot: 'back' as const,
                      label: 'پشت تذکره',
                      url: state.photos.back?.dataUrl || REAL_KYC_ASSETS.back,
                    },
                    {
                      slot: 'selfie' as const,
                      label: 'سلفی زنده',
                      url:
                        state.photos.selfie?.dataUrl || REAL_KYC_ASSETS.selfie,
                    },
                  ] as const
                ).map((item) => (
                  <div
                    key={item.slot}
                    className="rounded-2xl bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] p-2 space-y-1.5 text-center"
                  >
                    <div className="w-full aspect-[4/3] rounded-xl overflow-hidden bg-black">
                      <img
                        src={item.url}
                        alt={item.label}
                        referrerPolicy="no-referrer"
                        className="w-full h-full object-cover"
                      />
                    </div>
                    <div className="text-[11.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                      {item.label}
                    </div>
                  </div>
                ))}
              </div>

              <div className="space-y-1.5">
                <div className="text-[12.5px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                  اگر یکی از عکس‌ها واضح نیست، انتخاب کنید تا کاربر دوباره عکس بگیرد:
                </div>
                <div className="grid grid-cols-3 gap-1.5">
                  {(
                    [
                      { id: 'front', label: 'روی تذکره' },
                      { id: 'back', label: 'پشت تذکره' },
                      { id: 'selfie', label: 'سلفی زنده' },
                    ] as const
                  ).map((opt) => (
                    <button
                      key={opt.id}
                      type="button"
                      onClick={() => setSelectedRejectSlot(opt.id)}
                      className={`h-9 rounded-xl text-[12px] font-extrabold border transition-colors ${
                        selectedRejectSlot === opt.id
                          ? 'bg-[#FEECEC] dark:bg-red-950/40 border-[#B91C1C]/40 text-[#B91C1C] dark:text-[#F87171]'
                          : 'bg-[#F4F5F3] dark:bg-[#1C221F] border-[#DCE0DA] dark:border-[#272F2A] text-[#505A53] dark:text-[#9EA9A1]'
                      }`}
                    >
                      {opt.label}
                    </button>
                  ))}
                </div>
              </div>

              <div className="space-y-2 pt-1">
                <button
                  type="button"
                  data-testid="support-officer-approve-btn"
                  onClick={() => {
                    triggerHaptic('success');
                    setIsSupportDeskOpen(false);
                    dispatch({ type: 'SET_STATUS_VERIFIED' });
                    onVerified({
                      identity: state.identity,
                      continueToSend: contextReason === 'send_blocked',
                      ticketId: state.supportTicketId,
                    });
                  }}
                  className="pbank-btn-primary w-full min-h-[50px] rounded-full text-[14.5px] font-extrabold flex items-center justify-center gap-2"
                >
                  <CheckCircle2 className="w-4.5 h-4.5" />
                  <span>تأیید مدارک توسط پشتیبانی</span>
                </button>

                <button
                  type="button"
                  data-testid="support-officer-reject-btn"
                  onClick={() => {
                    triggerHaptic('warning');
                    setIsSupportDeskOpen(false);
                    const slotLabel = getSlotLabelFa(selectedRejectSlot);
                    const reasonFa = `تصویر «${slotLabel}» واضح نیست. لطفاً در نور کافی یک عکس روشن و بدون تاری بگیرید.`;
                    dispatch({
                      type: 'SET_STATUS_REJECTED',
                      reasonFa,
                      target: selectedRejectSlot,
                    });
                    onRejected({
                      reasonFa,
                      target: selectedRejectSlot,
                      ticketId: state.supportTicketId,
                    });
                  }}
                  className="w-full min-h-[46px] rounded-full bg-[#FEECEC] dark:bg-red-950/40 text-[#B91C1C] dark:text-[#F87171] text-[13.5px] font-extrabold"
                >
                  رد عکس و درخواست عکس جدید
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    );
  }

  // =========================================================================
  // STAGE 0A: PRE-KYC BRIEFING & TIER UPGRADE VALUE (Before Steps Appear)
  // =========================================================================
  if (state.step === 'intro' && !state.briefingAcknowledged) {
    const unlockedPerks = [
      {
        icon: Send,
        title: 'ارسال و پرداخت فوری پول',
        body: 'انتقال مستقیم پول به تمام حساب‌ها و مخاطبین پی‌بانک بدون کارمزد',
      },
      {
        icon: Zap,
        title: 'پرداخت بل برق و خرید کریدت',
        body: 'تسویه مستقیم بل برق برشنا و خرید کریدت تمام شبکه‌های موبایل افغانستان',
      },
      {
        icon: ShieldCheck,
        title: 'سقف روزانه ۵۰۰,۰۰۰ افغانی',
        body: 'ارتقای حساب از سطح ۱ به سطح ۲ رسمی همراه با نشان تأیید هویت',
      },
    ];

    return (
      <div className="fixed inset-0 z-[60] bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center">
        <div className="w-full max-w-[420px] min-h-[100dvh] max-h-[100dvh] flex flex-col bg-[#F4F5F3] dark:bg-[#0B0D0C] relative overflow-hidden">
          <header className="px-5 pt-4 pb-3 bg-white dark:bg-[#141816] border-b border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-between shrink-0">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onClose();
              }}
              aria-label="بازگشت"
              className="w-11 h-11 -mr-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] transition-colors"
            >
              <ArrowRight className="w-5 h-5" />
            </button>
            <h1 className="text-[16px] font-black">تأیید هویت حساب</h1>
            <button
              type="button"
              onClick={onClose}
              aria-label="بستن"
              className="w-11 h-11 -ml-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1] transition-colors"
            >
              <X className="w-5 h-5" />
            </button>
          </header>

          <main className="flex-1 overflow-y-auto px-5 pt-5 pb-6 space-y-5">
            {contextReason === 'send_blocked' && (
              <div className="rounded-[20px] bg-[#EAF6DF] dark:bg-[#A8E66B]/12 border border-[#215928]/20 dark:border-[#A8E66B]/25 px-4 py-3 flex items-center gap-3">
                <Lock className="w-5 h-5 text-[#215928] dark:text-[#A8E66B] shrink-0" />
                <span className="text-[13.5px] font-extrabold text-[#215928] dark:text-[#A8E66B] leading-relaxed">
                  شما در مرحله ۱ احراز هویت هستید · برای ارسال پول، تذکره الکترونیکی خود را تأیید کنید.
                </span>
              </div>
            )}

            {/* Platinum Metallic Tier Upgrade Hero Card */}
            <section className="pbank-platinum-card rounded-[24px] p-5 text-[#F3F5F2] space-y-4">
              <div className="flex items-center justify-between text-[12.5px] font-bold text-[#9EA9A1]">
                <span>سطح حساب · مرحله ۱ به مرحله ۲</span>
                <span className="text-[#A8E66B]">تذکره الکترونیکی</span>
              </div>

              <div className="space-y-1.5">
                <h2 className="text-[21px] font-black leading-snug text-white">
                  تأیید هویت با تذکره الکترونیکی
                </h2>
                <p className="text-[13.5px] font-medium text-[#9EA9A1] leading-relaxed">
                  برای امنیت موجودی شما و باز شدن تمام خدمات بانکی، اصل تذکره الکترونیکی خود را آماده کنید.
                </p>
              </div>

              <div className="pt-3 border-t border-white/10 grid grid-cols-2 gap-3">
                <div>
                  <div className="text-[12px] text-[#9EA9A1]">سقف روزانه فعلی</div>
                  <div className="text-[14.5px] font-extrabold text-white/80">
                    فقط دریافت پول
                  </div>
                </div>
                <div>
                  <div className="text-[12px] text-[#A8E66B]">پس از تأیید تذکره</div>
                  <div className="text-[15px] font-black text-[#A8E66B]">
                    ۵۰۰,۰۰۰ افغانی در روز
                  </div>
                </div>
              </div>
            </section>

            {/* What You Unlock Card */}
            <div className="space-y-2.5">
              <h3 className="text-[15.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2] px-1">
                با تأیید تذکره الکترونیکی چه دریافت می‌کنید؟
              </h3>

              <section className="pbank-surface-card rounded-[24px] px-4 py-1 divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
                {unlockedPerks.map((perk) => {
                  const IconComp = perk.icon;
                  return (
                    <div
                      key={perk.title}
                      className="py-3.5 flex items-start gap-3.5"
                    >
                      <div className="w-10 h-10 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0 mt-0.5">
                        <IconComp className="w-5 h-5" />
                      </div>
                      <div className="space-y-0.5 min-w-0">
                        <div className="text-[14.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                          {perk.title}
                        </div>
                        <p className="text-[13px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                          {perk.body}
                        </p>
                      </div>
                    </div>
                  );
                })}
              </section>
            </div>

            {/* Live Camera Security Rule */}
            <div className="flex items-center gap-2.5 px-1 text-[13px] font-semibold text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
              <Camera className="w-4 h-4 text-[#215928] dark:text-[#A8E66B] shrink-0" />
              <span>
                عکاسی فقط به صورت زنده با کمره موبایل انجام می‌شود و بارگذاری عکس از گالری غیرفعال است.
              </span>
            </div>
          </main>

          <footer className="px-5 pt-3 pb-[max(1.25rem,env(safe-area-inset-bottom))] bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
            <button
              type="button"
              data-testid="kyc-briefing-acknowledge-btn"
              onClick={handleAcknowledgeBriefing}
              className="pbank-btn-primary w-full h-[54px] rounded-full text-[15.5px] font-extrabold"
            >
              فهمیدم، ادامه
            </button>
          </footer>
        </div>
      </div>
    );
  }

  // =========================================================================
  // STAGE 0B: 3-STEP LIVE CAPTURE ROADMAP (After clicking «فهمیدم، ادامه»)
  // =========================================================================
  const roadmapSteps = [
    {
      num: '۱',
      icon: CreditCard,
      title: 'عکس زنده از روی تذکره الکترونیکی',
      desc: 'گرفتن عکس واضح از روی تذکره با کمره موبایل',
    },
    {
      num: '۲',
      icon: CreditCard,
      title: 'عکس زنده از پشت تذکره الکترونیکی',
      desc: 'گرفتن عکس واضح از پشت تذکره با کمره موبایل',
    },
    {
      num: '۳',
      icon: UserCheck,
      title: 'عکس سلفی زنده از صورت شما',
      desc: 'تطبیق چهره زنده با عکس روی تذکره الکترونیکی',
    },
  ];

  return (
    <div className="fixed inset-0 z-[60] bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center">
      <div className="w-full max-w-[420px] min-h-[100dvh] max-h-[100dvh] flex flex-col bg-[#F4F5F3] dark:bg-[#0B0D0C] relative overflow-hidden">
        <header className="relative z-10 px-5 pt-4 pb-3 bg-white dark:bg-[#141816] border-b border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
          <div className="flex items-center justify-between">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                dispatch({ type: 'RETURN_TO_BRIEFING' });
              }}
              aria-label="بازگشت به توضیحات"
              className="w-11 h-11 -mr-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] transition-colors"
            >
              <ArrowRight className="w-5 h-5" />
            </button>
            <h1 className="text-[16px] font-black">مراحل تأیید تذکره</h1>
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onClose();
              }}
              aria-label="بستن"
              className="w-11 h-11 -ml-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1] transition-colors"
            >
              <X className="w-5 h-5" />
            </button>
          </div>
        </header>

        <main className="relative z-10 flex-1 overflow-y-auto px-5 pt-5 pb-6 space-y-5">
          <div className="space-y-1.5">
            <h2 className="text-[22px] font-black leading-tight text-[#111512] dark:text-[#F3F5F2]">
              ۳ مرحله عکاسی زنده با کمره
            </h2>
            <p className="text-[14.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
              در هر مرحله، ابتدا نمونه واقعی عکس نمایش داده می‌شود و سپس کمره باز می‌شود:
            </p>
          </div>

          <section className="pbank-surface-card rounded-[24px] px-5 py-1 divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
            {roadmapSteps.map((st) => {
              const IconComp = st.icon;
              return (
                <div key={st.num} className="py-4 flex items-center gap-3.5">
                  <div className="w-11 h-11 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
                    <IconComp className="w-5 h-5" />
                  </div>
                  <div className="space-y-0.5 min-w-0">
                    <div className="text-[15px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                      {st.num}. {st.title}
                    </div>
                    <div className="text-[13px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
                      {st.desc}
                    </div>
                  </div>
                </div>
              );
            })}
          </section>

          <div className="pbank-surface-card rounded-[20px] p-4 flex items-start gap-3">
            <Lock className="w-5 h-5 text-[#215928] dark:text-[#A8E66B] shrink-0 mt-0.5" />
            <p className="text-[13px] font-semibold text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
              اطلاعات شما با رمزنگاری بانکی محافظت می‌شود و پس از ارسال، همکاران پشتیبانی پی‌بانک حساب شما را بررسی و فعال می‌کنند.
            </p>
          </div>
        </main>

        <footer className="relative z-10 px-5 pt-3 pb-[max(1.25rem,env(safe-area-inset-bottom))] bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
          <button
            type="button"
            data-testid="kyc-start-step1-btn"
            onClick={handleStartStepOne}
            className="pbank-btn-primary w-full h-[54px] rounded-full text-[15.5px] font-extrabold flex items-center justify-center gap-2"
          >
            <Camera className="w-4.5 h-4.5" />
            <span>شروع عکاسی از تذکره</span>
          </button>
        </footer>
      </div>
    </div>
  );
};
