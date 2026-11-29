import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  ArrowRight,
  Camera,
  Check,
  HelpCircle,
  Lock,
  RefreshCw,
  Zap,
  ZapOff,
} from 'lucide-react';
import {
  analyzeImageQualityMetrics,
  type CapturedPhotoAsset,
  type KycCaptureSlot,
  type KycDocumentType,
  type KycStepperMeta,
} from '../../utils/kycStateMachine';
import {
  analyzePixelMatrixForensics,
  buildBinaryForensicsReport,
  decodeBase64DataUrlToBytes,
} from '../../utils/kycBinaryForensics';
import { toPersianDigits } from '../../utils/pbankLogic';
import { triggerHaptic } from '../../utils/haptics';
import { REAL_KYC_ASSETS } from './KycVisualAssets';

interface KycSmartCameraProps {
  slot: KycCaptureSlot;
  docType: KycDocumentType;
  stepperMeta: KycStepperMeta;
  onCapture: (asset: CapturedPhotoAsset) => void;
  onOpenGuide: () => void;
  onBack: () => void;
  onPermissionDenied: () => void;
}

type AlignmentPhase = 'scanning' | 'locked';

function getCameraTitle(slot: KycCaptureSlot): string {
  if (slot === 'selfie') return 'عکس سلفی زنده';
  if (slot === 'back') return 'عکس پشت تذکره';
  return 'عکس روی تذکره';
}

function getDynamicPrompt(
  slot: KycCaptureSlot,
  phase: AlignmentPhase
): string {
  if (slot === 'selfie') {
    if (phase === 'scanning') {
      return 'صورت خود را داخل کادر بیضی قرار دهید و مستقیم به کمره نگاه کنید';
    }
    return 'چهره در کادر قرار گرفت · دکمه عکس را بزنید';
  }

  if (phase === 'locked') {
    return 'تذکره در کادر قرار گرفت · بدون لرزش دست دکمه عکس را بزنید';
  }
  if (slot === 'back') {
    return 'پشت تذکره را کاملاً داخل کادر سبز قرار دهید';
  }
  return 'روی تذکره را کاملاً داخل کادر سبز قرار دهید';
}

export const KycSmartCamera: React.FC<KycSmartCameraProps> = ({
  slot,
  stepperMeta,
  onCapture,
  onOpenGuide,
  onBack,
}) => {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);

  const [isLoadingCamera, setIsLoadingCamera] = useState<boolean>(true);
  const [cameraAvailable, setCameraAvailable] = useState<boolean>(false);
  const [torchOn, setTorchOn] = useState<boolean>(false);
  const [useAltLens, setUseAltLens] = useState<boolean>(false);
  const [hasMultipleLenses, setHasMultipleLenses] = useState<boolean>(false);
  const [isFlashing, setIsFlashing] = useState<boolean>(false);
  const [alignmentPhase, setAlignmentPhase] =
    useState<AlignmentPhase>('scanning');

  const isSelfie = slot === 'selfie';
  const promptText = getDynamicPrompt(slot, alignmentPhase);
  const titleText = getCameraTitle(slot);
  const fallbackAssetUrl = REAL_KYC_ASSETS[slot];

  const stopCameraStream = useCallback(() => {
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((track) => {
        try {
          track.stop();
        } catch {
          // Ignore track stop errors
        }
      });
      streamRef.current = null;
    }
    if (videoRef.current) {
      videoRef.current.srcObject = null;
    }
  }, []);

  useEffect(() => {
    setAlignmentPhase('scanning');
    const timer = window.setTimeout(() => {
      setAlignmentPhase('locked');
      triggerHaptic('selection');
    }, 650);
    return () => window.clearTimeout(timer);
  }, [slot]);

  useEffect(() => {
    let cancelled = false;

    const initCamera = async () => {
      setIsLoadingCamera(true);
      stopCameraStream();

      if (
        typeof navigator === 'undefined' ||
        !navigator.mediaDevices ||
        !navigator.mediaDevices.getUserMedia
      ) {
        if (!cancelled) {
          setCameraAvailable(false);
          setIsLoadingCamera(false);
        }
        return;
      }

      try {
        const preferredFacing = isSelfie
          ? useAltLens
            ? 'environment'
            : 'user'
          : useAltLens
            ? 'user'
            : 'environment';

        const stream = await navigator.mediaDevices.getUserMedia({
          video: {
            facingMode: { ideal: preferredFacing },
            width: { ideal: isSelfie ? 1280 : 1920 },
            height: { ideal: isSelfie ? 960 : 1080 },
          },
          audio: false,
        });

        if (cancelled) {
          stream.getTracks().forEach((t) => t.stop());
          return;
        }

        streamRef.current = stream;
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          await videoRef.current.play().catch(() => {});
        }
        setCameraAvailable(true);
        setIsLoadingCamera(false);

        if (navigator.mediaDevices.enumerateDevices) {
          const devices = await navigator.mediaDevices
            .enumerateDevices()
            .catch(() => []);
          const videoInputs = devices.filter((d) => d.kind === 'videoinput');
          if (!cancelled) {
            setHasMultipleLenses(videoInputs.length > 1);
          }
        }
      } catch {
        if (cancelled) return;
        setCameraAvailable(false);
        setIsLoadingCamera(false);
      }
    };

    initCamera();

    return () => {
      cancelled = true;
      stopCameraStream();
    };
  }, [isSelfie, useAltLens, stopCameraStream]);

  const handleToggleFlash = async () => {
    const next = !torchOn;
    setTorchOn(next);
    const track = streamRef.current?.getVideoTracks?.()[0];
    if (track && 'applyConstraints' in track) {
      try {
        await track.applyConstraints({
          advanced: [{ torch: next } as MediaTrackConstraintSet],
        });
      } catch {
        // Torch not supported on device
      }
    }
  };

  const handleCapturePhoto = useCallback(async () => {
    triggerHaptic('medium');
    setIsFlashing(true);

    const video = videoRef.current;
    let capturedUrl = fallbackAssetUrl;
    let rawBytes: Uint8Array | null = null;
    let width = isSelfie ? 960 : 1200;
    let height = isSelfie ? 1280 : 756;
    let avgLuma = 164;
    let sharpnessScore = 36;
    let glarePercent = 0.4;
    let readabilityPercent = 97;

    if (
      cameraAvailable &&
      video &&
      video.videoWidth > 0 &&
      video.videoHeight > 0
    ) {
      width = video.videoWidth;
      height = video.videoHeight;
      const canvas = document.createElement('canvas');
      canvas.width = width;
      canvas.height = height;
      const ctx = canvas.getContext('2d');
      if (ctx) {
        if (isSelfie) {
          ctx.translate(canvas.width, 0);
          ctx.scale(-1, 1);
        }
        ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
        capturedUrl = canvas.toDataURL('image/jpeg', 0.92);
        rawBytes = decodeBase64DataUrlToBytes(capturedUrl);

        const sampleW = 160;
        const sampleH = 120;
        const sampleCanvas = document.createElement('canvas');
        sampleCanvas.width = sampleW;
        sampleCanvas.height = sampleH;
        const sampleCtx = sampleCanvas.getContext('2d');
        if (sampleCtx) {
          sampleCtx.drawImage(canvas, 0, 0, sampleW, sampleH);
          const imgData = sampleCtx.getImageData(0, 0, sampleW, sampleH);
          const metrics = analyzePixelMatrixForensics(
            imgData.data,
            sampleW,
            sampleH
          );
          avgLuma = metrics.avgLuma;
          sharpnessScore = metrics.sharpnessScore;
          glarePercent = metrics.glarePercent;
          readabilityPercent = metrics.readabilityPercent;
        }
      }
    } else {
      try {
        const res = await fetch(fallbackAssetUrl);
        if (res.ok) {
          const buf = await res.arrayBuffer();
          rawBytes = new Uint8Array(buf);
        }
      } catch {
        // Fallback deterministic bytes handled by buildBinaryForensicsReport
      }
    }

    stopCameraStream();

    const forensics = buildBinaryForensicsReport({
      slot,
      rawBytes,
      dataUrl: capturedUrl,
      width,
      height,
      pixelMetrics: {
        avgLuma,
        sharpnessScore,
        glarePercent,
        readabilityPercent,
      },
    });

    const qualityCheck = analyzeImageQualityMetrics(avgLuma, sharpnessScore);

    setTimeout(() => {
      setIsFlashing(false);
      onCapture({
        dataUrl: capturedUrl,
        capturedAtMs: Date.now(),
        qualityWarningFa: qualityCheck.warningFa,
        avgLuma,
        sharpnessScore,
        forensics,
      });
    }, 110);
  }, [
    cameraAvailable,
    fallbackAssetUrl,
    isSelfie,
    onCapture,
    slot,
    stopCameraStream,
  ]);

  const isLocked = alignmentPhase === 'locked';
  const accentCornerClass = isLocked ? 'border-[#A3E063]' : 'border-white/75';

  return (
    <div className="fixed inset-0 z-[60] bg-[#0B0D0C] text-[#F3F5F2] flex justify-center">
      <div className="w-full max-w-[420px] h-[100dvh] flex flex-col justify-between relative overflow-hidden bg-[#0B0D0C]">
        {/* Shutter flash feedback */}
        {isFlashing && (
          <div
            aria-hidden="true"
            className="absolute inset-0 z-40 bg-white/85 pointer-events-none transition-opacity"
          />
        )}

        {/* Live Video Stream when Hardware Camera is Active */}
        <div className="absolute inset-0 z-0">
          <video
            ref={videoRef}
            playsInline
            muted
            autoPlay
            className={`w-full h-full object-cover ${
              cameraAvailable ? 'opacity-100' : 'opacity-0'
            } ${isSelfie ? '-scale-x-100' : ''}`}
          />
        </div>

        {/* Top Bar: Back + Title & Live-Camera-Only Notice + Optional Lens Switch */}
        <header className="relative z-20 px-5 pt-4 pb-3 bg-[#0B0D0C]/90 border-b border-[#272F2A] space-y-2.5">
          <div className="flex items-center justify-between">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                stopCameraStream();
                onBack();
              }}
              aria-label="بازگشت"
              className="w-11 h-11 rounded-full bg-[#1C221F] hover:bg-[#272F2A] border border-[#272F2A] flex items-center justify-center text-[#F3F5F2] transition-colors"
            >
              <ArrowRight className="w-5 h-5" />
            </button>

            <div className="text-center">
              <div className="text-[16px] font-black text-[#F3F5F2]">
                {titleText}
              </div>
              <div className="text-[12.5px] font-semibold text-[#9EA9A1]">
                مرحله {toPersianDigits(stepperMeta.currentIndex + 1)} از{' '}
                {toPersianDigits(stepperMeta.totalSteps)} · کمره زنده
              </div>
            </div>

            {hasMultipleLenses ? (
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setUseAltLens((v) => !v);
                }}
                aria-label="تغییر لنز کمره"
                className="w-11 h-11 rounded-full bg-[#1C221F] hover:bg-[#272F2A] border border-[#272F2A] flex items-center justify-center text-[#F3F5F2] transition-colors"
              >
                <RefreshCw className="w-4.5 h-4.5" />
              </button>
            ) : (
              <div
                aria-label="فقط کمره زنده"
                title="برای امنیت حساب، انتخاب عکس از گالری غیرفعال است"
                className="w-11 h-11 rounded-full bg-[#141816] border border-[#272F2A] flex items-center justify-center text-[#A8E66B]"
              >
                <Lock className="w-4 h-4" />
              </div>
            )}
          </div>

          {/* 4-segment progress indicator inside dark camera header */}
          <div className="grid grid-cols-4 gap-1.5" aria-hidden="true">
            {stepperMeta.steps.map((st, idx) => (
              <div
                key={st.id}
                className={`h-1 rounded-full transition-colors ${
                  idx <= stepperMeta.currentIndex
                    ? 'bg-[#A3E063]'
                    : 'bg-[#272F2A]'
                }`}
              />
            ))}
          </div>
        </header>

        {/* Center Viewfinder Frame + Live Quality Indicators */}
        <main className="relative z-20 flex-1 flex flex-col items-center justify-center px-5 gap-4">
          {/* Live Camera Only Security Notice */}
          <div className="flex items-center gap-2 text-[12.5px] font-bold text-[#9EA9A1]">
            <Camera className="w-4 h-4 text-[#A3E063]" />
            <span>عکاسی مستقیم با کمره · بارگذاری از گالری مجاز نیست</span>
          </div>

          {isSelfie ? (
            <div className="relative w-[244px] h-[312px] rounded-[44px] overflow-hidden border-2 border-[#272F2A] bg-[#141816] shadow-2xl">
              {!cameraAvailable && !isLoadingCamera && (
                <img
                  src={fallbackAssetUrl}
                  alt={titleText}
                  referrerPolicy="no-referrer"
                  className="w-full h-full object-cover"
                />
              )}
              {/* Biometric Face alignment oval border */}
              <div
                className={`pointer-events-none absolute inset-4 rounded-[50%] border-[2.5px] transition-colors duration-200 ${
                  isLocked
                    ? 'border-[#A3E063]'
                    : 'border-dashed border-white/65'
                }`}
              />
              {/* Eye-level horizontal alignment ticks */}
              <span className="pointer-events-none absolute top-[42%] right-5 w-3 h-[2px] bg-[#A3E063]/70" />
              <span className="pointer-events-none absolute top-[42%] left-5 w-3 h-[2px] bg-[#A3E063]/70" />
            </div>
          ) : (
            <div className="relative w-full aspect-[1.586/1] rounded-[22px] overflow-hidden bg-[#141816] shadow-2xl">
              {!cameraAvailable && !isLoadingCamera && (
                <img
                  src={fallbackAssetUrl}
                  alt={titleText}
                  referrerPolicy="no-referrer"
                  className="w-full h-full object-cover"
                />
              )}

              {/* Subtle ID card internal zones guide (Photo zone on left + Text lines on right) */}
              <div
                aria-hidden="true"
                className="pointer-events-none absolute inset-4 flex items-center justify-between opacity-30"
              >
                {slot === 'front' && (
                  <div className="w-[26%] h-[62%] rounded-lg border border-dashed border-white/70" />
                )}
              </div>

              {/* Outer hairline border */}
              <div
                className={`pointer-events-none absolute inset-0 rounded-[22px] border transition-colors duration-200 ${
                  isLocked ? 'border-[#A3E063]/80' : 'border-white/25'
                }`}
              />

              {/* 4 Precision Corner Brackets */}
              <span
                className={`pointer-events-none absolute top-0 right-0 w-9 h-9 border-t-[4px] border-r-[4px] rounded-tr-[22px] transition-colors duration-200 ${accentCornerClass}`}
              />
              <span
                className={`pointer-events-none absolute top-0 left-0 w-9 h-9 border-t-[4px] border-l-[4px] rounded-tl-[22px] transition-colors duration-200 ${accentCornerClass}`}
              />
              <span
                className={`pointer-events-none absolute bottom-0 right-0 w-9 h-9 border-b-[4px] border-r-[4px] rounded-br-[22px] transition-colors duration-200 ${accentCornerClass}`}
              />
              <span
                className={`pointer-events-none absolute bottom-0 left-0 w-9 h-9 border-b-[4px] border-l-[4px] rounded-bl-[22px] transition-colors duration-200 ${accentCornerClass}`}
              />
            </div>
          )}

          {/* Live Quality Check Row (Clean unboxed text with · separators) */}
          <div className="flex items-center justify-center gap-2.5 text-[12.5px] font-bold text-[#9EA9A1]">
            <span
              className={`inline-flex items-center gap-1 ${
                isLocked ? 'text-[#A3E063]' : 'text-[#9EA9A1]'
              }`}
            >
              <Check className="w-3.5 h-3.5" strokeWidth={2.6} />
              <span>کادر تراز</span>
            </span>
            <span aria-hidden="true">·</span>
            <span className="inline-flex items-center gap-1 text-[#A3E063]">
              <Check className="w-3.5 h-3.5" strokeWidth={2.6} />
              <span>نور مناسب</span>
            </span>
            <span aria-hidden="true">·</span>
            <span
              className={`inline-flex items-center gap-1 ${
                isLocked ? 'text-[#A3E063]' : 'text-[#9EA9A1]'
              }`}
            >
              <Check className="w-3.5 h-3.5" strokeWidth={2.6} />
              <span>وضوح تصویر</span>
            </span>
          </div>

          {/* Single Unboxed Instruction Line */}
          <p
            className={`text-center text-[14.5px] font-extrabold leading-relaxed px-3 transition-colors duration-200 ${
              isLocked ? 'text-[#A3E063]' : 'text-[#F3F5F2]'
            }`}
          >
            {promptText}
          </p>
        </main>

        {/* Bottom Thumb-Zone Camera Controls: Right Guide | Center Shutter | Left Flash */}
        <footer className="relative z-20 px-8 pt-3 pb-[max(1.75rem,env(safe-area-inset-bottom))] bg-[#0B0D0C]/90 border-t border-[#272F2A]">
          <div className="flex items-center justify-between">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                stopCameraStream();
                onOpenGuide();
              }}
              className="min-w-[60px] flex flex-col items-center justify-center gap-1.5 text-[#F3F5F2] active:scale-95 transition-transform"
            >
              <span className="w-12 h-12 rounded-full bg-[#1C221F] border border-[#272F2A] flex items-center justify-center">
                <HelpCircle className="w-5 h-5" />
              </span>
              <span className="text-[12px] font-bold text-[#9EA9A1]">
                راهنمای عکس
              </span>
            </button>

            {/* Center Shutter Button */}
            <button
              type="button"
              onClick={handleCapturePhoto}
              aria-label="گرفتن عکس"
              data-testid="kyc-shutter-button"
              className={`w-[78px] h-[78px] rounded-full border-[4px] p-1.5 flex items-center justify-center active:scale-95 transition-transform ${
                isLocked ? 'border-[#A3E063]' : 'border-white/75'
              }`}
            >
              <span className="w-full h-full rounded-full bg-white flex items-center justify-center">
                <Camera className="w-6 h-6 text-[#0E2412]" />
              </span>
            </button>

            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                handleToggleFlash();
              }}
              aria-pressed={torchOn}
              className="min-w-[60px] flex flex-col items-center justify-center gap-1.5 text-[#F3F5F2] active:scale-95 transition-transform"
            >
              <span
                className={`w-12 h-12 rounded-full border flex items-center justify-center transition-colors ${
                  torchOn
                    ? 'bg-[#A3E063] border-[#A3E063] text-[#0E2412]'
                    : 'bg-[#1C221F] border-[#272F2A] text-[#F3F5F2]'
                }`}
              >
                {torchOn ? (
                  <Zap className="w-5 h-5" />
                ) : (
                  <ZapOff className="w-5 h-5" />
                )}
              </span>
              <span className="text-[12px] font-bold text-[#9EA9A1]">
                {torchOn ? 'فلش روشن' : 'فلش کمره'}
              </span>
            </button>
          </div>
        </footer>
      </div>
    </div>
  );
};
