import React from 'react';
import {
  AlertTriangle,
  ArrowRight,
  Check,
  RotateCcw,
} from 'lucide-react';
import type {
  CapturedPhotoAsset,
  KycCaptureSlot,
  KycDocumentType,
  KycStepperMeta,
} from '../../utils/kycStateMachine';
import { triggerHaptic } from '../../utils/haptics';
import { KycStepper } from './KycStepper';

interface KycCaptureReviewProps {
  slot: KycCaptureSlot;
  docType: KycDocumentType;
  asset: CapturedPhotoAsset;
  stepperMeta: KycStepperMeta;
  onConfirm: () => void;
  onRetake: () => void;
  onBack: () => void;
}

export const KycCaptureReview: React.FC<KycCaptureReviewProps> = ({
  slot,
  asset,
  stepperMeta,
  onConfirm,
  onRetake,
  onBack,
}) => {
  const isSelfie = slot === 'selfie';

  const headerTitle = isSelfie
    ? 'بررسی عکس سلفی'
    : slot === 'back'
      ? 'بررسی عکس پشت تذکره'
      : 'بررسی عکس روی تذکره';

  const reviewQuestion = isSelfie
    ? 'آیا صورت شما در عکس روشن و واضح است؟'
    : slot === 'back'
      ? 'آیا پشت تذکره کاملاً واضح دیده می‌شود؟'
      : 'آیا نوشته‌ها و عکس روی تذکره کاملاً خوانا است؟';

  const checkItems = isSelfie
    ? [
        'صورت کاملاً داخل کادر و روشن است',
        'عکس بدون تاری یا لرزش دست گرفته شده است',
      ]
    : slot === 'back'
      ? [
          'هر چهار گوشه پشت تذکره در عکس دیده می‌شود',
          'نوشته‌ها و بارکد پشت کارت بدون برق فلاش خوانا است',
        ]
      : [
          'هر چهار گوشه روی تذکره در عکس دیده می‌شود',
          'نام، عکس و شماره تذکره کاملاً واضح و خوانا است',
        ];

  return (
    <div className="fixed inset-0 z-[60] bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center">
      <div className="w-full max-w-[420px] min-h-[100dvh] max-h-[100dvh] flex flex-col bg-[#F4F5F3] dark:bg-[#0B0D0C] relative overflow-hidden">
        {/* Header + Stepper */}
        <header className="relative z-10 px-5 pt-4 pb-3.5 space-y-3 bg-white dark:bg-[#141816] border-b border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
          <div className="flex items-center justify-between">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onBack();
              }}
              aria-label="بازگشت"
              className="w-11 h-11 -mr-1.5 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] transition-colors"
            >
              <ArrowRight className="w-5 h-5" />
            </button>
            <h1 className="text-[16px] font-black text-[#111512] dark:text-[#F3F5F2]">
              {headerTitle}
            </h1>
            <div className="w-11" aria-hidden="true" />
          </div>

          <KycStepper meta={stepperMeta} />
        </header>

        {/* Preview Content */}
        <main className="relative z-10 flex-1 overflow-y-auto px-5 py-5 space-y-4">
          <div
            className={`mx-auto w-full overflow-hidden bg-white dark:bg-[#141816] border-2 border-[#215928]/25 dark:border-[#A8E66B]/35 ${
              isSelfie
                ? 'max-w-[216px] aspect-[3/4] rounded-[28px]'
                : 'aspect-[1.586/1] rounded-[20px]'
            }`}
          >
            <img
              src={asset.dataUrl}
              alt={headerTitle}
              referrerPolicy="no-referrer"
              className="w-full h-full object-cover"
            />
          </div>

          {asset.qualityWarningFa && (
            <div
              role="status"
              className="w-full rounded-[20px] bg-[#FEF4E4] dark:bg-amber-950/35 border border-[#925400]/25 p-3.5 flex items-start gap-2.5 text-right"
            >
              <AlertTriangle className="w-5 h-5 text-[#925400] dark:text-[#FBBF24] shrink-0 mt-0.5" />
              <p className="text-[13px] font-bold text-[#925400] dark:text-[#FBBF24] leading-relaxed">
                {asset.qualityWarningFa}
              </p>
            </div>
          )}

          {/* Simple Review Question + 2 Clear Visual Checkpoints */}
          <div className="space-y-3">
            <h2 className="text-[18px] font-black text-[#111512] dark:text-[#F3F5F2] text-center leading-snug">
              {reviewQuestion}
            </h2>

            <section className="pbank-surface-card rounded-[22px] px-4 py-1 divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
              {checkItems.map((item) => (
                <div
                  key={item}
                  className="py-3 flex items-center gap-3 text-[13.5px] font-bold text-[#111512] dark:text-[#F3F5F2]"
                >
                  <span className="w-5 h-5 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
                    <Check className="w-3 h-3" strokeWidth={2.8} />
                  </span>
                  <span>{item}</span>
                </div>
              ))}
            </section>
          </div>
        </main>

        {/* Bottom Thumb-Zone Actions */}
        <footer className="relative z-10 px-5 pt-3 pb-[max(1.25rem,env(safe-area-inset-bottom))] bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] space-y-2.5 shrink-0">
          <button
            type="button"
            onClick={() => {
              triggerHaptic('success');
              onConfirm();
            }}
            data-testid="kyc-confirm-photo-btn"
            className="pbank-btn-primary w-full min-h-[54px] rounded-full text-[15px] font-extrabold flex items-center justify-center gap-2"
          >
            <Check className="w-4.5 h-4.5" strokeWidth={2.6} />
            <span>بله، واضح است (ادامه)</span>
          </button>

          <button
            type="button"
            onClick={() => {
              triggerHaptic('light');
              onRetake();
            }}
            className="pbank-btn-secondary w-full min-h-[48px] rounded-full text-[14px] font-extrabold flex items-center justify-center gap-2"
          >
            <RotateCcw className="w-4 h-4" />
            <span>گرفتن دوباره با کمره</span>
          </button>
        </footer>
      </div>
    </div>
  );
};
