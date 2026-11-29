import React, { useState, useEffect, useRef } from 'react';
import {
  QrCode,
  Eye,
  EyeOff,
  Copy,
  Check,
  Lock,
  Unlock,
  RotateCw,
  KeyRound,
  AlertTriangle,
  Truck,
  Wifi,
  Landmark,
  ChevronDown,
  ChevronUp,
  ChevronLeft,
  X,
  Delete,
  CheckCircle2,
  Sparkles,
  RefreshCw,
  HelpCircle,
  ShieldCheck,
} from 'lucide-react';
import { toPersianDigits } from '../utils/pbankLogic';
import { triggerHaptic } from '../utils/haptics';
import {
  validateWhiteCardQrOrSerial,
  validatePhysicalCardPin,
  getWhiteCardLimitsByTier,
  formatVerticalFourByFourPan,
  type FactoryCardColorCode,
} from '../utils/whiteCardUtils';

export interface WhiteCardSectionProps {
  firstName: string;
  lastName: string;
  username: string;
  ibanNumber: string;
  isKycVerified: boolean;
  kycTier: 1 | 2 | 3;
  onNavigateToKyc: () => void;
}

type QrWizardStep = 'closed' | 'scan' | 'confirm_pair' | 'set_pin' | 'success';
type NeobankSubTab = 'controls' | 'limits';

export const WhiteCardSection: React.FC<WhiteCardSectionProps> = ({
  firstName,
  lastName,
  username,
  ibanNumber,
  isKycVerified,
  kycTier,
  onNavigateToKyc,
}) => {
  // CRITICAL REQUIREMENT: Initially the user has NO linked card ("یعنی اول اصلا کارت نداره")
  // They purchase a physical card in their chosen color, scan its QR code, and it unlocks here in that exact color!
  const [isCardLinked, setIsCardLinked] = useState<boolean>(false);
  const [isCardFlipped, setIsCardFlipped] = useState<boolean>(false);
  const [showSensitiveInfo, setShowSensitiveInfo] = useState<boolean>(false);
  const [cardFrozen, setCardFrozen] = useState<boolean>(false);
  const [activeSubTab, setActiveSubTab] = useState<NeobankSubTab>('controls');

  // Factory-assigned card attributes (populated automatically when the user scans their purchased card's QR/serial)
  const [cardColor, setCardColor] = useState<FactoryCardColorCode>('pistachio');
  const [cardColorNameFa, setCardColorNameFa] = useState<string>(
    'پسته‌ای پیشگام (تعیین‌شده از کد کارت)'
  );
  const [cardSerial, setCardSerial] = useState<string>('PB-PST-9040');
  const [cardNumber, setCardNumber] = useState<string>('9704291048219040');
  const [cardExpiry, setCardExpiry] = useState<string>('09/30');
  const [cardCvv2, setCardCvv2] = useState<string>('842');

  // Neobank Security Switches
  const [onlineNfcEnabled, setOnlineNfcEnabled] = useState<boolean>(true);
  const [atmWithdrawalEnabled, setAtmWithdrawalEnabled] = useState<boolean>(true);
  const [onlineDailyLimitStep, setOnlineDailyLimitStep] = useState<25 | 50 | 100 | 150>(100);

  // Clipboard & Feedback
  const [copiedCard, setCopiedCard] = useState<boolean>(false);
  const [copiedIban, setCopiedIban] = useState<boolean>(false);
  const [copiedCvv, setCopiedCvv] = useState<boolean>(false);
  const [copiedOtp, setCopiedOtp] = useState<boolean>(false);
  const [statusBanner, setStatusBanner] = useState<string>('');

  // 60-Second Dynamic Purchase Code (کد تأیید خرید آنلاین)
  const [dynamicOtp, setDynamicOtp] = useState<string>('');
  const [dynamicOtpSeconds, setDynamicOtpSeconds] = useState<number>(0);

  // Modals & Drawers
  const [showCardDetailsSheet, setShowCardDetailsSheet] = useState<boolean>(false);
  const [showHowItWorksSheet, setShowHowItWorksSheet] = useState<boolean>(false);
  const [showPinChangeSheet, setShowPinChangeSheet] = useState<boolean>(false);
  const [changePinInput, setChangePinInput] = useState<string>('');
  const [changePinError, setChangePinError] = useState<string>('');

  const [showGetCardSheet, setShowGetCardSheet] = useState<boolean>(false);
  const [deliveryMethod, setDeliveryMethod] = useState<'booth' | 'courier'>('booth');
  const [selectedCity, setSelectedCity] = useState<string>('کابل · شعبه مرکزی شهر نو');
  const [courierAddress, setCourierAddress] = useState<string>('');
  const [courierOrderedCode, setCourierOrderedCode] = useState<string>('');

  const [showReplaceSheet, setShowReplaceSheet] = useState<boolean>(false);

  // QR Scanner & Wallet Pairing Wizard
  const [qrWizardStep, setQrWizardStep] = useState<QrWizardStep>('closed');
  const [manualSerialInput, setManualSerialInput] = useState<string>('');
  const [showManualSerialBox, setShowManualSerialBox] = useState<boolean>(false);
  const [qrScanError, setQrScanError] = useState<string>('');
  const [cameraActive, setCameraActive] = useState<boolean>(false);
  const [cameraNotice, setCameraNotice] = useState<string>('');
  const [pendingCardData, setPendingCardData] = useState<{
    serial: string;
    cardNumber: string;
    expiry: string;
    cvv2: string;
    colorCode: FactoryCardColorCode;
    colorNameFa: string;
  } | null>(null);
  const [wizardPinInput, setWizardPinInput] = useState<string>('');
  const [wizardPinError, setWizardPinError] = useState<string>('');
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const mediaStreamRef = useRef<MediaStream | null>(null);

  const tierLimits = getWhiteCardLimitsByTier(kycTier);

  // 60-second countdown for Dynamic Purchase Verification Code
  useEffect(() => {
    if (dynamicOtpSeconds <= 0) return;
    const timer = setInterval(() => {
      setDynamicOtpSeconds((prev) => {
        if (prev <= 1) {
          setDynamicOtp('');
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => clearInterval(timer);
  }, [dynamicOtpSeconds]);

  // WebRTC Camera stream management when QR Wizard is open
  useEffect(() => {
    let cancelled = false;
    async function startCamera() {
      if (qrWizardStep !== 'scan') {
        if (mediaStreamRef.current) {
          mediaStreamRef.current.getTracks().forEach((t) => t.stop());
          mediaStreamRef.current = null;
        }
        setCameraActive(false);
        return;
      }

      setCameraNotice('');
      if (
        typeof navigator !== 'undefined' &&
        navigator.mediaDevices &&
        typeof navigator.mediaDevices.getUserMedia === 'function'
      ) {
        try {
          const stream = await navigator.mediaDevices.getUserMedia({
            video: { facingMode: 'environment' },
            audio: false,
          });
          if (cancelled) {
            stream.getTracks().forEach((t) => t.stop());
            return;
          }
          mediaStreamRef.current = stream;
          setCameraActive(true);
          if (videoRef.current) {
            videoRef.current.srcObject = stream;
          }
        } catch {
          if (!cancelled) {
            setCameraActive(false);
            setCameraNotice(
              'کمره در این مرورگر فعال نیست؛ کد QR کارت خریداری‌شده را با دکمه‌های زیر اسکن کنید یا سریال پشت کارت را وارد نمایید.'
            );
          }
        }
      } else {
        setCameraActive(false);
        setCameraNotice(
          'کد QR پشت کارت خریداری‌شده را با دکمه زیر اسکن کنید یا کد سریال کارت را دستی وارد نمایید.'
        );
      }
    }

    startCamera();
    return () => {
      cancelled = true;
      if (mediaStreamRef.current) {
        mediaStreamRef.current.getTracks().forEach((t) => t.stop());
        mediaStreamRef.current = null;
      }
    };
  }, [qrWizardStep]);

  const format16CardGroupsHorizontal = (num: string, mask: boolean) => {
    const clean = num.replace(/\D/g, '').padEnd(16, '0').slice(0, 16);
    if (mask) {
      return `${clean.slice(0, 4)}  ••••  ••••  ${clean.slice(12, 16)}`;
    }
    return `${clean.slice(0, 4)}  ${clean.slice(4, 8)}  ${clean.slice(8, 12)}  ${clean.slice(12, 16)}`;
  };

  const handleCopyCardNumber = () => {
    triggerHaptic('success');
    if (navigator.clipboard) {
      navigator.clipboard.writeText(cardNumber).catch(() => {});
    }
    setCopiedCard(true);
    setTimeout(() => setCopiedCard(false), 2000);
  };

  const handleCopyIbanNumber = () => {
    triggerHaptic('success');
    const raw = ibanNumber.replace(/\s+/g, '');
    if (navigator.clipboard) {
      navigator.clipboard.writeText(raw).catch(() => {});
    }
    setCopiedIban(true);
    setTimeout(() => setCopiedIban(false), 2000);
  };

  const handleCopyCvv = () => {
    triggerHaptic('success');
    if (navigator.clipboard) {
      navigator.clipboard.writeText(cardCvv2).catch(() => {});
    }
    setCopiedCvv(true);
    setTimeout(() => setCopiedCvv(false), 2000);
  };

  const handleGenerateDynamicOtp = () => {
    triggerHaptic('medium');
    if (!isCardLinked) {
      openQrScannerWizard();
      return;
    }
    if (cardFrozen) {
      setStatusBanner('کارت شما قفل موقت است. ابتدا قفل کارت را باز کنید.');
      setTimeout(() => setStatusBanner(''), 3000);
      return;
    }
    const randomSix = String(Math.floor(100000 + Math.random() * 900000));
    setDynamicOtp(randomSix);
    setDynamicOtpSeconds(60);
    if (navigator.clipboard) {
      navigator.clipboard.writeText(randomSix).catch(() => {});
    }
    setCopiedOtp(true);
    setTimeout(() => setCopiedOtp(false), 2000);
  };

  const openQrScannerWizard = () => {
    triggerHaptic('medium');
    setQrScanError('');
    setManualSerialInput('');
    setShowManualSerialBox(false);
    setQrWizardStep('scan');
  };

  const handleProcessQrPayload = (rawPayload: string) => {
    triggerHaptic('medium');
    setQrScanError('');
    const result = validateWhiteCardQrOrSerial(rawPayload);
    if (!result.valid || !result.serial || !result.cardNumber) {
      triggerHaptic('error');
      setQrScanError(result.errorFa || 'کد اسکن‌شده معتبر نیست.');
      return;
    }
    triggerHaptic('success');
    setPendingCardData({
      serial: result.serial,
      cardNumber: result.cardNumber,
      expiry: result.expiry || '09/30',
      cvv2: result.cvv2 || '842',
      colorCode: result.colorCode || 'pistachio',
      colorNameFa: result.colorNameFa || 'پسته‌ای پیشگام (تعیین‌شده از کد کارت)',
    });
    setWizardPinInput('');
    setWizardPinError('');
    setQrWizardStep('confirm_pair');
  };

  const handleCompleteCardActivation = () => {
    const check = validatePhysicalCardPin(wizardPinInput);
    if (!check.valid) {
      triggerHaptic('error');
      setWizardPinError(check.errorFa || 'رمز واردشده معتبر نیست.');
      return;
    }
    triggerHaptic('success');
    if (pendingCardData) {
      setCardSerial(pendingCardData.serial);
      setCardNumber(pendingCardData.cardNumber);
      setCardExpiry(pendingCardData.expiry);
      setCardCvv2(pendingCardData.cvv2);
      setCardColor(pendingCardData.colorCode);
      setCardColorNameFa(pendingCardData.colorNameFa);
    }
    setIsCardLinked(true);
    setIsCardFlipped(false);
    setCardFrozen(false);
    setQrWizardStep('success');
  };

  // Factory-assigned Color Themes (Decoded automatically from the purchased card's QR/Serial code!)
  const themeStyles: Record<
    FactoryCardColorCode,
    {
      nameFa: string;
      frontSurface: string;
      backSurface: string;
      primaryText: string;
      secondaryText: string;
      logoDot: string;
      borderRing: string;
      shadow: string;
      badgeBg: string;
    }
  > = {
    pistachio: {
      nameFa: 'پسته‌ای پیشگام',
      frontSurface: 'bg-gradient-to-b from-[#AEEB73] via-[#9BE15D] to-[#80CB3D]',
      backSurface: 'bg-gradient-to-b from-[#A5E668] via-[#92D854] to-[#7AC43A]',
      primaryText: 'text-[#0B1D0E]',
      secondaryText: 'text-[#1B3B20]',
      logoDot: 'bg-[#0B1D0E]',
      borderRing: 'ring-1 ring-[#0B1D0E]/12 dark:ring-white/25',
      shadow:
        'shadow-[0_24px_50px_-12px_rgba(114,190,48,0.42),0_8px_20px_-4px_rgba(15,23,18,0.12)] dark:shadow-[0_28px_56px_-12px_rgba(155,225,93,0.28)]',
      badgeBg: 'bg-[#0B1D0E]/10 text-[#0B1D0E]',
    },
    lapis: {
      nameFa: 'آبی لاجوردی',
      frontSurface: 'bg-gradient-to-b from-[#3B82F6] via-[#2563EB] to-[#1D4ED8]',
      backSurface: 'bg-gradient-to-b from-[#3579F4] via-[#225BE0] to-[#1A46C8]',
      primaryText: 'text-[#FFFFFF]',
      secondaryText: 'text-[#DBEAFE]',
      logoDot: 'bg-[#A8E66B]',
      borderRing: 'ring-1 ring-white/20',
      shadow:
        'shadow-[0_24px_50px_-12px_rgba(37,99,235,0.45),0_8px_20px_-4px_rgba(15,23,18,0.15)]',
      badgeBg: 'bg-white/15 text-white',
    },
    obsidian: {
      nameFa: 'مشکی ابسیدین',
      frontSurface: 'bg-gradient-to-b from-[#222824] via-[#151917] to-[#0C0F0D]',
      backSurface: 'bg-gradient-to-b from-[#1E2420] via-[#131715] to-[#0B0E0C]',
      primaryText: 'text-[#F3F5F2]',
      secondaryText: 'text-[#A8E66B]',
      logoDot: 'bg-[#A8E66B]',
      borderRing: 'ring-1 ring-white/15',
      shadow:
        'shadow-[0_24px_50px_-12px_rgba(0,0,0,0.48),0_6px_16px_-2px_rgba(0,0,0,0.22)]',
      badgeBg: 'bg-white/12 text-[#A8E66B]',
    },
    white: {
      nameFa: 'سفید صدفی',
      frontSurface: 'bg-gradient-to-b from-[#FFFFFF] via-[#F9FBF8] to-[#ECEFE9]',
      backSurface: 'bg-gradient-to-b from-[#FAFBF9] via-[#F2F5F0] to-[#E5E9E2]',
      primaryText: 'text-[#111512]',
      secondaryText: 'text-[#505A53]',
      logoDot: 'bg-[#215928]',
      borderRing: 'ring-1 ring-black/[0.09] dark:ring-white/20',
      shadow:
        'shadow-[0_24px_48px_-12px_rgba(15,23,18,0.18),0_4px_12px_-2px_rgba(15,23,18,0.07)] dark:shadow-[0_28px_56px_-12px_rgba(0,0,0,0.75)]',
      badgeBg: 'bg-black/[0.07] text-[#111512]',
    },
  };

  const currentTheme = themeStyles[cardColor];
  const verticalPanRows = formatVerticalFourByFourPan(cardNumber, !showSensitiveInfo);

  return (
    <div className="space-y-5 pb-10">
      {/* ========================================================================
          1. HERO STAGE:
             - BEFORE SCANNING (`!isCardLinked`): Shows Unlinked Card Frame & QR Onboarding!
             - AFTER SCANNING (`isCardLinked`): Unlocks the Exact BluBank Vertical Card
               in the Factory Color encoded by the scanned QR Code!
         ======================================================================== */}
      {!isCardLinked ? (
        <div className="pt-1 flex flex-col items-center">
          {/* Status Kicker: No Card Linked Yet */}
          <div className="mb-3 flex items-center gap-2 text-[12.5px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
            <span>وضعیت کارت فیزیکی:</span>
            <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
              هنوز کارتی اسکن و متصل نشده است
            </span>
          </div>

          {/* UNLINKED VERTICAL CARD SILHOUETTE (224px × 354px — Tappable to Open QR Scanner) */}
          <button
            type="button"
            onClick={openQrScannerWizard}
            aria-label="اسکن کد QR پشت کارت خریداری‌شده برای باز شدن کارت"
            className="group relative w-[224px] h-[354px] rounded-[22px] bg-gradient-to-b from-white/90 via-[#F4F6F2] to-[#E9EDE6] dark:from-[#171C19] dark:via-[#131715] dark:to-[#0E110F] border-2 border-dashed border-[#215928]/35 dark:border-[#A8E66B]/40 shadow-[0_18px_40px_-12px_rgba(15,23,18,0.1)] p-5 flex flex-col items-center justify-between text-center transition-all active:scale-[0.985]"
          >
            {/* Top-Center Ghost EMV Chip Silhouette */}
            <div className="w-[40px] h-[48px] rounded-[7px] border border-[#215928]/25 dark:border-[#A8E66B]/25 bg-[#EAF6DF]/50 dark:bg-[#A8E66B]/10 flex items-center justify-center">
              <div className="w-5 h-6 rounded-[3px] border border-[#215928]/25 dark:border-[#A8E66B]/25" />
            </div>

            {/* Center QR Scan Callout */}
            <div className="my-auto space-y-2.5 flex flex-col items-center">
              <div className="w-15 h-15 rounded-2xl bg-[#111512] dark:bg-[#A8E66B] text-[#A8E66B] dark:text-[#0B1F0E] flex items-center justify-center shadow-md group-hover:scale-105 transition-transform">
                <QrCode className="w-8 h-8" />
              </div>
              <div className="space-y-1">
                <div className="text-[14px] font-black text-[#111512] dark:text-[#F3F5F2]">
                  اسکن کد QR پشت کارت
                </div>
                <p className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                  کارت فیزیکی را به رنگ دلخواه بخرید و کد QR پشت آن را اسکن کنید تا کارت شما در اینجا باز شود
                </p>
              </div>
            </div>

            {/* Bottom AfPay & PBank Silhouette Footer */}
            <div className="w-full pt-2.5 border-t border-black/[0.07] dark:border-white/10 flex items-center justify-between text-[12px] font-extrabold text-[#505A53] dark:text-[#9EA9A1]" dir="ltr">
              <span>PBank.</span>
              <span>AfPay · APS</span>
            </div>
          </button>

          {/* Primary & Secondary Onboarding Actions Below Unlinked Frame */}
          <div className="w-full max-w-[360px] space-y-2.5 mt-4">
            <button
              type="button"
              onClick={openQrScannerWizard}
              className="w-full h-12 rounded-full pbank-btn-primary text-[13.5px] font-black flex items-center justify-center gap-2"
            >
              <QrCode className="w-4.5 h-4.5" />
              <span>کارت را خریدم · اسکن کد QR و باز کردن کارت</span>
            </button>

            <div className="grid grid-cols-2 gap-2">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setCourierOrderedCode('');
                  setShowGetCardSheet(true);
                }}
                className="h-10.5 rounded-full pbank-btn-secondary text-[12px] font-extrabold flex items-center justify-center gap-1.5 whitespace-nowrap"
              >
                <Truck className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
                <span>سفارش یا خرید کارت</span>
              </button>

              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setShowHowItWorksSheet(true);
                }}
                className="h-10.5 rounded-full pbank-btn-secondary text-[12px] font-extrabold flex items-center justify-center gap-1.5 whitespace-nowrap"
              >
                <HelpCircle className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
                <span>نحوه کار و قوانین</span>
              </button>
            </div>
          </div>

          {statusBanner && (
            <div className="w-full mt-3 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/15 px-4 py-2.5 text-[12.5px] font-bold text-[#215928] dark:text-[#A8E66B] text-center">
              {statusBanner}
            </div>
          )}
        </div>
      ) : (
        /* ======================================================================
           UNLOCKED STATE (After scanning QR code of purchased card):
           - Color is determined strictly by the scanned card's QR/serial code!
           - Front & Back match the exact vertical BluBank card layout!
           ====================================================================== */
        <div className="pt-1 flex flex-col items-center">
          {/* Read-Only Factory Metadata Line (NO manual color switcher — color came from QR code!) */}
          <div className="mb-3.5 flex items-center gap-2 text-[12px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
            <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
              رنگ کارت: {currentTheme.nameFa}
            </span>
            <span aria-hidden="true">·</span>
            <span className="font-mono-tabular font-black text-[#215928] dark:text-[#A8E66B]" dir="ltr">
              {cardSerial}
            </span>
            <span aria-hidden="true">·</span>
            <span className="font-mono-tabular font-extrabold" dir="ltr">
              AfPay
            </span>
          </div>

          {/* ==================================================================
              THE ICONIC BLUBANK-STYLE VERTICAL CARD (224px × 354px)
              - FRONT: Top-Center EMV Chip, Middle Slogan ("For Pioneers, / برای پیشگامان"),
                Bottom "PBank." wordmark + NFC Waves
              - BACK: Exact BluBank Vertical Back!
                * Full-height Vertical Black Magnetic Stripe along Left edge
                * Right panel top: Compact QR code + Serial + Cardholder name
                * Right panel middle-left (right next to magnetic stripe!):
                  16-digit AfPay Card Number printed in 4 vertical rows of 4 digits (۴ تایی زیر هم!)
                  with EXP & CVV2 beside/below it
                * Right panel bottom: AfPay (شبکه ملی پرداخت افغانستان) & APS logo mark
             ================================================================== */}
          <div
            onClick={() => {
              triggerHaptic('selection');
              setIsCardFlipped((v) => !v);
            }}
            role="button"
            tabIndex={0}
            aria-label="کارت عمودی پی‌بانک — برای چرخش بین روی کارت و پشت کارت کلیک کنید"
            onKeyDown={(e) => {
              if (e.key === 'Enter' || e.key === ' ') {
                e.preventDefault();
                setIsCardFlipped((v) => !v);
              }
            }}
            className="relative w-[224px] h-[354px] rounded-[22px] cursor-pointer select-none transition-all duration-300 active:scale-[0.985]"
          >
            {!isCardFlipped ? (
              /* ==============================================================
                 FRONT OF THE VERTICAL CARD (نمای روی کارت)
                 ============================================================== */
              <div
                className={`w-full h-full rounded-[22px] ${currentTheme.frontSurface} ${currentTheme.primaryText} ${currentTheme.borderRing} ${currentTheme.shadow} p-6 flex flex-col items-center justify-between relative overflow-hidden`}
                dir="ltr"
              >
                <div className="pointer-events-none absolute -top-24 -left-20 w-60 h-60 rounded-full bg-white/30 blur-2xl" />
                <div className="pointer-events-none absolute inset-0 rounded-[22px] ring-1 ring-inset ring-white/35" />

                {/* 1. TOP-CENTER: Metallic EMV Smart Chip */}
                <div className="relative z-10 pt-2 flex flex-col items-center">
                  <svg
                    viewBox="0 0 42 50"
                    className="w-[42px] h-[50px] drop-shadow-[0_1px_2px_rgba(0,0,0,0.14)]"
                    fill="none"
                  >
                    <defs>
                      <linearGradient
                        id="bluStyleChipGrad"
                        x1="0"
                        y1="0"
                        x2="42"
                        y2="50"
                        gradientUnits="userSpaceOnUse"
                      >
                        <stop offset="0%" stopColor="#F5F7F5" />
                        <stop offset="45%" stopColor="#DCE2DD" />
                        <stop offset="100%" stopColor="#AEB8B0" />
                      </linearGradient>
                    </defs>
                    <rect
                      x="1"
                      y="1"
                      width="40"
                      height="48"
                      rx="7"
                      fill="url(#bluStyleChipGrad)"
                      stroke="#7D8880"
                      strokeWidth="1.1"
                    />
                    <path
                      d="M14 1V49M28 1V49M1 17H14M28 17H41M1 33H14M28 33H41"
                      stroke="#636E66"
                      strokeOpacity="0.6"
                      strokeWidth="1"
                    />
                    <rect
                      x="14"
                      y="12"
                      width="14"
                      height="26"
                      rx="3.5"
                      stroke="#636E66"
                      strokeOpacity="0.6"
                      strokeWidth="1"
                    />
                  </svg>
                </div>

                {/* 2. CENTER: Signature Motto "For Pioneers," / "برای پیشگامان" */}
                <div className="relative z-10 my-auto text-center space-y-1 px-2">
                  <div className="text-[15px] font-black tracking-[0.06em] leading-tight">
                    For Pioneers,
                  </div>
                  <div
                    className={`text-[13.5px] font-extrabold ${currentTheme.secondaryText} leading-snug`}
                    dir="rtl"
                  >
                    برای پیشگامان
                  </div>
                </div>

                {/* 3. BOTTOM: Minimalist "PBank." Wordmark + Contactless NFC Symbol */}
                <div className="relative z-10 w-full flex items-end justify-between pt-2">
                  <div className="flex items-baseline">
                    <span className="text-[26px] font-black tracking-tighter leading-none">
                      PBank
                    </span>
                    <span
                      className={`w-2 h-2 rounded-full ${currentTheme.logoDot} ml-0.5 mb-0.5`}
                    />
                  </div>

                  <svg
                    viewBox="0 0 24 24"
                    className={`w-5.5 h-5.5 ${currentTheme.secondaryText} opacity-85 mb-0.5`}
                    fill="none"
                  >
                    <path
                      d="M8.5 14.5C9.8 13.2 9.8 10.8 8.5 9.5M11.5 17C14.2 14.3 14.2 9.7 11.5 7M14.5 19.5C18.6 15.4 18.6 8.6 14.5 4.5"
                      stroke="currentColor"
                      strokeWidth="2"
                      strokeLinecap="round"
                    />
                  </svg>
                </div>

                {cardFrozen && (
                  <div className="absolute inset-0 z-20 bg-[#0B140E]/75 backdrop-blur-[5px] flex flex-col items-center justify-center p-5 text-center text-white">
                    <div className="w-11 h-11 rounded-full bg-white/15 border border-white/25 flex items-center justify-center mb-2.5">
                      <Lock className="w-5 h-5 text-[#A8E66B]" />
                    </div>
                    <div className="text-[14px] font-black">کارت قفل موقت است</div>
                    <div className="text-[12px] text-white/80 mt-1">
                      برای باز کردن، روی «باز کردن قفل» بزنید
                    </div>
                  </div>
                )}
              </div>
            ) : (
              /* ==============================================================
                 BACK OF THE VERTICAL CARD (نمای پشت کارت — دقیقاً مطابق پشت کارت بلوبانک!)
                 - Left Edge: Full-height Vertical Black Magnetic Stripe
                 - Next to Magnetic Stripe:
                   * Top: Cardholder Name + Pairing QR Code & Serial
                   * Middle-Left (beside magnetic stripe): 4-Row Vertical Stacked Card Number (۴ تایی زیر هم!)
                     9704
                     2910
                     4821
                     9040
                   * Middle-Right: EXP 09/30 & CVV2 842 stacked cleanly
                   * Bottom: AfPay (شبکه ملی پرداخت افغانستان) & PBank badge
                 ============================================================== */
              <div
                className={`w-full h-full rounded-[22px] ${currentTheme.backSurface} ${currentTheme.primaryText} ${currentTheme.borderRing} ${currentTheme.shadow} relative overflow-hidden`}
                dir="ltr"
              >
                <div className="pointer-events-none absolute inset-0 rounded-[22px] ring-1 ring-inset ring-white/25" />

                {/* 1. FULL-HEIGHT VERTICAL MAGNETIC STRIPE ON LEFT EDGE (Exact BluCard Back) */}
                <div className="absolute top-0 bottom-0 left-3.5 w-[34px] bg-gradient-to-r from-[#111512] via-[#222824] to-[#111512]" />

                {/* 2. BACK CONTENT AREA (Right of the vertical magnetic stripe) */}
                <div className="absolute top-0 bottom-0 left-[58px] right-0 py-4.5 pr-4 pl-1 flex flex-col justify-between">
                  {/* TOP ROW: Cardholder Name on Left + Pairing QR Code on Right */}
                  <div className="flex items-start justify-between gap-2">
                    <div className="space-y-1 text-left pt-0.5 min-w-0">
                      <div className="text-[12.5px] font-black tracking-tight truncate">
                        {`${firstName} ${lastName}`.trim() === username
                          ? `@${username}`
                          : `${firstName} ${lastName}`}
                      </div>
                      <div className={`text-[12px] font-mono-tabular font-extrabold ${currentTheme.secondaryText}`}>
                        {cardSerial}
                      </div>
                      <div className={`text-[12px] font-bold ${currentTheme.secondaryText}`}>
                        For Pioneers
                      </div>
                    </div>

                    {/* Crisp QR Code in Top-Right Corner */}
                    <div className="p-1 rounded-xl bg-white shadow-xs ring-1 ring-black/10 shrink-0">
                      <svg viewBox="0 0 36 36" className="w-12 h-12" fill="#111512">
                        <path d="M2 2h10v10H2V2zm2 2v6h6V4H4zm2 2h2v2H6V6zm18-4h10v10H24V2zm2 2v6h6V4h-6zm2 2h2v2h-2V6zM2 24h10v10H2V24zm2 2v6h6v-6H4zm2 2h2v2H6v-2z" />
                        <rect x="15" y="4" width="3" height="3" />
                        <rect x="19" y="7" width="3" height="3" />
                        <rect x="14" y="12" width="4" height="4" />
                        <rect x="20" y="14" width="3" height="3" />
                        <rect x="4" y="15" width="4" height="3" />
                        <rect x="10" y="18" width="3" height="4" />
                        <rect x="16" y="18" width="4" height="4" />
                        <rect x="25" y="16" width="4" height="3" />
                        <rect x="30" y="20" width="4" height="4" />
                        <rect x="15" y="25" width="3" height="4" />
                        <rect x="21" y="24" width="4" height="4" />
                        <rect x="27" y="26" width="5" height="3" />
                        <rect x="23" y="30" width="4" height="4" />
                        <rect x="30" y="31" width="3" height="3" />
                      </svg>
                    </div>
                  </div>

                  {/* MIDDLE SECTION: Authentic BluBank 4×4 Vertical Column Card Number (۴ تایی زیر هم!)
                      right alongside the vertical magnetic stripe, with EXP & CVV2 to its right */}
                  <div className="my-auto py-2 flex items-end justify-between gap-3">
                    {/* 4-Row Vertical Stacked 16-Digit Card Number (۴ تایی زیر هم کنار نوار مغناطیسی) */}
                    <div className="space-y-0.5 text-left font-mono-tabular">
                      {verticalPanRows.map((rowDigits, idx) => (
                        <div
                          key={idx}
                          className="text-[16px] font-black tracking-[0.14em] leading-[1.28]"
                        >
                          {rowDigits}
                        </div>
                      ))}
                    </div>

                    {/* EXP & CVV2 Stacked Cleanly Next to the 4×4 Column */}
                    <div className="space-y-2 text-right font-mono-tabular pb-0.5">
                      <div>
                        <div className={`text-[12px] font-bold ${currentTheme.secondaryText} leading-none`}>
                          EXP
                        </div>
                        <div className="text-[13px] font-black mt-0.5">
                          {cardExpiry}
                        </div>
                      </div>
                      <div>
                        <div className={`text-[12px] font-bold ${currentTheme.secondaryText} leading-none`}>
                          CVV2
                        </div>
                        <div className="text-[13px] font-black mt-0.5">
                          {showSensitiveInfo ? cardCvv2 : '•••'}
                        </div>
                      </div>
                    </div>
                  </div>

                  {/* BOTTOM SECTION: National AfPay Switch Logo & DAB / PBank Mark */}
                  <div className="pt-2 border-t border-current/15 flex items-center justify-between">
                    <span className="text-[13px] font-black tracking-tight">
                      PBank.
                    </span>
                    <div className="flex items-center gap-1.5">
                      <span
                        className={`px-2 py-0.5 rounded-md text-[12px] font-mono-tabular font-black ${currentTheme.badgeBg}`}
                      >
                        AfPay
                      </span>
                      <span className="text-[12px] font-mono-tabular font-bold">
                        AFN
                      </span>
                    </div>
                  </div>
                </div>
              </div>
            )}
          </div>

          {/* Flip Caption Button Below Card */}
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setIsCardFlipped((v) => !v);
            }}
            className="mt-3 min-h-[36px] px-3.5 rounded-full text-[12px] font-extrabold text-[#215928] dark:text-[#A8E66B] inline-flex items-center gap-1.5 active:scale-95 transition-transform"
          >
            <RotateCw className="w-3.5 h-3.5" />
            <span>
              {isCardFlipped
                ? 'چرخش به روی کارت'
                : 'چرخش به پشت کارت (شماره ۴×۴ عمودی و QR)'}
            </span>
          </button>

          {/* 4 Circular Neobank Quick Actions (Only when card is unlocked) */}
          <div className="w-full max-w-[360px] grid grid-cols-4 gap-2 mt-3">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('selection');
                setShowSensitiveInfo(true);
                setIsCardFlipped(true);
                setShowCardDetailsSheet(true);
              }}
              className="flex flex-col items-center gap-1.5 py-1 active:scale-95 transition-transform"
            >
              <div className="w-12 h-12 rounded-full bg-white dark:bg-[#161B18] text-[#111512] dark:text-[#F3F5F2] border border-[#E2E6E0] dark:border-[#242C27] shadow-2xs flex items-center justify-center">
                <Eye className="w-5 h-5" />
              </div>
              <span className="text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                اطلاعات کارت
              </span>
            </button>

            <button
              type="button"
              onClick={handleGenerateDynamicOtp}
              className="flex flex-col items-center gap-1.5 py-1 active:scale-95 transition-transform"
            >
              <div className="w-12 h-12 rounded-full bg-white dark:bg-[#161B18] text-[#215928] dark:text-[#A8E66B] border border-[#E2E6E0] dark:border-[#242C27] shadow-2xs flex items-center justify-center">
                <Sparkles className="w-5 h-5" />
              </div>
              <span className="text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                کد تأیید خرید
              </span>
            </button>

            <button
              type="button"
              onClick={() => {
                triggerHaptic('medium');
                setCardFrozen((v) => !v);
              }}
              className="flex flex-col items-center gap-1.5 py-1 active:scale-95 transition-transform"
            >
              <div
                className={`w-12 h-12 rounded-full shadow-2xs flex items-center justify-center transition-colors ${
                  cardFrozen
                    ? 'bg-[#EF4444] text-white'
                    : 'bg-white dark:bg-[#161B18] text-[#111512] dark:text-[#F3F5F2] border border-[#E2E6E0] dark:border-[#242C27]'
                }`}
              >
                {cardFrozen ? (
                  <Unlock className="w-5 h-5" />
                ) : (
                  <Lock className="w-5 h-5" />
                )}
              </div>
              <span className="text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                {cardFrozen ? 'باز کردن قفل' : 'قفل موقت'}
              </span>
            </button>

            <button
              type="button"
              onClick={openQrScannerWizard}
              className="flex flex-col items-center gap-1.5 py-1 active:scale-95 transition-transform"
            >
              <div className="w-12 h-12 rounded-full bg-[#111512] dark:bg-[#A8E66B] text-[#A8E66B] dark:text-[#0B1F0E] shadow-2xs flex items-center justify-center">
                <QrCode className="w-5 h-5" />
              </div>
              <span className="text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                تعویض با QR
              </span>
            </button>
          </div>

          {dynamicOtp && (
            <div className="w-full mt-4 pbank-surface-card rounded-[22px] p-3.5 flex items-center justify-between gap-3 border border-[#215928]/25 dark:border-[#A8E66B]/30">
              <div className="space-y-0.5">
                <div className="text-[12px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                  کد تأیید خرید اینترنتی ({toPersianDigits(dynamicOtpSeconds)} ثانیه اعتبار)
                </div>
                <div
                  className="text-[20px] font-mono-tabular font-black tracking-[0.2em] text-[#111512] dark:text-[#F3F5F2]"
                  dir="ltr"
                >
                  {dynamicOtp}
                </div>
              </div>
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  if (navigator.clipboard) {
                    navigator.clipboard.writeText(dynamicOtp).catch(() => {});
                  }
                  setCopiedOtp(true);
                  setTimeout(() => setCopiedOtp(false), 1800);
                }}
                className="h-10 px-4 rounded-full bg-[#111512] dark:bg-[#A8E66B] text-white dark:text-[#0B1F0E] text-[12px] font-extrabold whitespace-nowrap"
              >
                {copiedOtp ? 'کپی شد ✓' : 'کپی کد'}
              </button>
            </div>
          )}

          {statusBanner && (
            <div className="w-full mt-3 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/15 px-4 py-2.5 text-[12.5px] font-bold text-[#215928] dark:text-[#A8E66B] text-center">
              {statusBanner}
            </div>
          )}
        </div>
      )}

      {/* ========================================================================
          2. 2-TAB SEGMENTED SWITCHER:
             Tab 1: مدیریت کارت و شبکه AfPay
             Tab 2: سقف تراکنش‌ها (قانون د افغانستان بانک)
         ======================================================================== */}
      <div className="grid grid-cols-2 gap-1.5 p-1 rounded-2xl bg-[#E8ECE6] dark:bg-[#161B18]">
        <button
          type="button"
          onClick={() => {
            triggerHaptic('selection');
            setActiveSubTab('controls');
          }}
          className={`h-10 rounded-xl text-[12.5px] font-black transition-all whitespace-nowrap ${
            activeSubTab === 'controls'
              ? 'bg-white dark:bg-[#242C27] text-[#111512] dark:text-[#A8E66B] shadow-2xs'
              : 'text-[#505A53] dark:text-[#9EA9A1]'
          }`}
        >
          مدیریت کارت و AfPay
        </button>
        <button
          type="button"
          onClick={() => {
            triggerHaptic('selection');
            setActiveSubTab('limits');
          }}
          className={`h-10 rounded-xl text-[12.5px] font-black transition-all whitespace-nowrap ${
            activeSubTab === 'limits'
              ? 'bg-white dark:bg-[#242C27] text-[#111512] dark:text-[#A8E66B] shadow-2xs'
              : 'text-[#505A53] dark:text-[#9EA9A1]'
          }`}
        >
          سقف‌های قانونی (DAB)
        </button>
      </div>

      {activeSubTab === 'controls' ? (
        /* ======================================================================
           TAB 1: CARD MANAGEMENT, QR ACTIVATION & AFPAY NETWORK TRANSPARENCY
           ====================================================================== */
        <div className="space-y-4">
          {!isKycVerified && (
            <div className="pbank-surface-card rounded-[22px] p-4 flex items-center justify-between gap-3 border border-amber-500/30">
              <div className="flex items-start gap-2.5 min-w-0">
                <AlertTriangle className="w-5 h-5 text-amber-600 dark:text-amber-400 shrink-0 mt-0.5" />
                <div className="space-y-0.5 min-w-0">
                  <div className="text-[13px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    الزام قانونی د افغانستان بانک (تذکره الکترونیکی)
                  </div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                    برای برداشت نقدی از خودپردازهای شبکه ملی AfPay تا ۵۰,۰۰۰ افغانی در روز، تذکره خود را تأیید کنید.
                  </div>
                </div>
              </div>
              <button
                type="button"
                onClick={onNavigateToKyc}
                className="h-9 px-3.5 rounded-full bg-amber-500 text-[#0B0D0C] text-[12px] font-black whitespace-nowrap shrink-0"
              >
                تأیید تذکره
              </button>
            </div>
          )}

          {/* Clean Neobank Divided Menu Rows */}
          <div className="pbank-surface-card rounded-[24px] overflow-hidden divide-y divide-[#E6EAE4] dark:divide-[#242B27]">
            {/* Row 1: Scan QR to Unlock / Pair Purchased Physical Card */}
            <button
              type="button"
              onClick={openQrScannerWizard}
              className="w-full px-4.5 py-3.5 flex items-center justify-between gap-3 text-right hover:bg-black/[0.015] dark:hover:bg-white/[0.02] transition-colors"
            >
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-10 h-10 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/15 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
                  <QrCode className="w-5 h-5" />
                </div>
                <div className="space-y-0.5 min-w-0">
                  <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    {isCardLinked
                      ? 'اسکن و جایگزینی با کارت جدید'
                      : 'اسکن کد QR پشت کارت خریداری‌شده'}
                  </div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate">
                    {isCardLinked
                      ? `کارت فعال: ${cardSerial} (${currentTheme.nameFa})`
                      : 'تشخیص خودکار رنگ کارت و اتصال به کیف پول با اسکن QR'}
                  </div>
                </div>
              </div>
              <ChevronLeft className="w-4.5 h-4.5 text-[#7A847D] shrink-0" />
            </button>

            {/* Row 2: How Pre-Manufactured QR Card & AfPay Network Works */}
            <button
              type="button"
              onClick={() => {
                triggerHaptic('selection');
                setShowHowItWorksSheet(true);
              }}
              className="w-full px-4.5 py-3.5 flex items-center justify-between gap-3 text-right hover:bg-black/[0.015] dark:hover:bg-white/[0.02] transition-colors"
            >
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-10 h-10 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/15 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
                  <HelpCircle className="w-5 h-5" />
                </div>
                <div className="space-y-0.5 min-w-0">
                  <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    راهنمای شبکه ملی AfPay، کد رنگ و موارد لبه
                  </div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate">
                    نحوه تشخیص رنگ از کد QR، سوئیچ APS و قوانین د افغانستان بانک
                  </div>
                </div>
              </div>
              <ChevronLeft className="w-4.5 h-4.5 text-[#7A847D] shrink-0" />
            </button>

            {/* Row 3: Change 4-Digit ATM/POS PIN */}
            <button
              type="button"
              onClick={() => {
                triggerHaptic('selection');
                if (!isCardLinked) {
                  openQrScannerWizard();
                  return;
                }
                setChangePinInput('');
                setChangePinError('');
                setShowPinChangeSheet(true);
              }}
              className="w-full px-4.5 py-3.5 flex items-center justify-between gap-3 text-right hover:bg-black/[0.015] dark:hover:bg-white/[0.02] transition-colors"
            >
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-10 h-10 rounded-2xl bg-[#F4F5F3] dark:bg-[#1E2420] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shrink-0">
                  <KeyRound className="w-5 h-5" />
                </div>
                <div className="space-y-0.5 min-w-0">
                  <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    تغییر رمز اول کارت (۴ رقمی)
                  </div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate">
                    رمز خودپردازهای عضو شبکه ملی AfPay و کارت‌خوان‌ها
                  </div>
                </div>
              </div>
              <ChevronLeft className="w-4.5 h-4.5 text-[#7A847D] shrink-0" />
            </button>

            {/* Row 4: Order / Pickup Physical Card */}
            <button
              type="button"
              onClick={() => {
                triggerHaptic('selection');
                setCourierOrderedCode('');
                setShowGetCardSheet(true);
              }}
              className="w-full px-4.5 py-3.5 flex items-center justify-between gap-3 text-right hover:bg-black/[0.015] dark:hover:bg-white/[0.02] transition-colors"
            >
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-10 h-10 rounded-2xl bg-[#F4F5F3] dark:bg-[#1E2420] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shrink-0">
                  <Truck className="w-5 h-5" />
                </div>
                <div className="space-y-0.5 min-w-0">
                  <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    خرید یا سفارش کارت فیزیکی پی‌بانک
                  </div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate">
                    تهیه حضوری به رنگ دلخواه از نمایندگی‌ها یا ارسال با پیک
                  </div>
                </div>
              </div>
              <ChevronLeft className="w-4.5 h-4.5 text-[#7A847D] shrink-0" />
            </button>

            {/* Row 5: AfPay National ATM Cash Withdrawal Toggle */}
            <div className="px-4.5 py-3.5 flex items-center justify-between gap-3">
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-10 h-10 rounded-2xl bg-[#F4F5F3] dark:bg-[#1E2420] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shrink-0">
                  <Landmark className="w-5 h-5" />
                </div>
                <div className="space-y-0.5 min-w-0">
                  <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    برداشت از خودپردازهای شبکه ملی AfPay
                  </div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                    قابل استفاده در تمام خودپردازهای عضو سوئیچ APS
                  </div>
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={atmWithdrawalEnabled}
                aria-label="برداشت از خودپردازهای شبکه ملی AfPay"
                onClick={() => {
                  triggerHaptic('selection');
                  setAtmWithdrawalEnabled((v) => !v);
                }}
                className={`w-11 h-6.5 rounded-full p-0.5 transition-colors shrink-0 ${
                  atmWithdrawalEnabled
                    ? 'bg-[#215928] dark:bg-[#A8E66B]'
                    : 'bg-[#D0D5CE] dark:bg-[#2C352F]'
                }`}
              >
                <div
                  className={`w-5.5 h-5.5 rounded-full bg-white dark:bg-[#0B1F0E] transition-transform ${
                    atmWithdrawalEnabled ? '-translate-x-4.5' : 'translate-x-0'
                  }`}
                />
              </button>
            </div>

            {/* Row 6: POS & Contactless NFC Purchase Switch */}
            <div className="px-4.5 py-3.5 flex items-center justify-between gap-3">
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-10 h-10 rounded-2xl bg-[#F4F5F3] dark:bg-[#1E2420] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shrink-0">
                  <Wifi className="w-5 h-5" />
                </div>
                <div className="space-y-0.5 min-w-0">
                  <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    خرید فروشگاهی (POS) و پرداخت بی‌سیم (NFC)
                  </div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                    ۰ افغانی کارمزد در تمام کارت‌خوان‌های فروشگاهی افغانستان
                  </div>
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={onlineNfcEnabled}
                aria-label="خرید فروشگاهی و پرداخت بی‌سیم"
                onClick={() => {
                  triggerHaptic('selection');
                  setOnlineNfcEnabled((v) => !v);
                }}
                className={`w-11 h-6.5 rounded-full p-0.5 transition-colors shrink-0 ${
                  onlineNfcEnabled
                    ? 'bg-[#215928] dark:bg-[#A8E66B]'
                    : 'bg-[#D0D5CE] dark:bg-[#2C352F]'
                }`}
              >
                <div
                  className={`w-5.5 h-5.5 rounded-full bg-white dark:bg-[#0B1F0E] transition-transform ${
                    onlineNfcEnabled ? '-translate-x-4.5' : 'translate-x-0'
                  }`}
                />
              </button>
            </div>

            {/* Row 7: Lost Card / Unlink or Replace */}
            {isCardLinked && (
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setShowReplaceSheet(true);
                }}
                className="w-full px-4.5 py-3.5 flex items-center justify-between gap-3 text-right hover:bg-black/[0.015] dark:hover:bg-white/[0.02] transition-colors"
              >
                <div className="flex items-center gap-3 min-w-0">
                  <div className="w-10 h-10 rounded-2xl bg-[#EF4444]/10 text-[#EF4444] flex items-center justify-center shrink-0">
                    <RefreshCw className="w-5 h-5" />
                  </div>
                  <div className="space-y-0.5 min-w-0">
                    <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                      اعلام مفقودی، سوزاندن یا تعویض کارت
                    </div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate">
                      ابطال فوری کارت فعلی و اسکن کارت جدید بدون تغییر موجودی
                    </div>
                  </div>
                </div>
                <ChevronLeft className="w-4.5 h-4.5 text-[#EF4444] shrink-0" />
              </button>
            )}
          </div>
        </div>
      ) : (
        /* ======================================================================
           TAB 2: DA AFGHANISTAN BANK (د افغانستان بانک - DAB) & AFPAY LIMITS
           ====================================================================== */
        <div className="pbank-surface-card rounded-[24px] p-5 space-y-5">
          <div className="space-y-1.5">
            <div className="flex items-center justify-between gap-2">
              <h3 className="text-[14px] font-black text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                سقف‌های قانونی (د افغانستان بانک)
              </h3>
              {!isKycVerified && (
                <button
                  type="button"
                  onClick={onNavigateToKyc}
                  className="h-8 px-3 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/15 text-[#215928] dark:text-[#A8E66B] text-[12px] font-black whitespace-nowrap shrink-0"
                >
                  ارتقا به سطح ۲
                </button>
              )}
            </div>
            <p className="text-[12px] text-[#215928] dark:text-[#A8E66B] font-extrabold">
              {tierLimits.titleFa}
            </p>
            <p className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
              {tierLimits.regulationNoteFa}
            </p>
          </div>

          {/* 5 Official DAB & AfPay Statutory Progress Meters */}
          <div className="space-y-4">
            {/* 1. Daily ATM Cash Withdrawal (AfPay Switch) */}
            <div className="space-y-1.5">
              <div className="flex items-center justify-between text-[12.5px]">
                <span className="font-bold text-[#505A53] dark:text-[#9EA9A1]">
                  برداشت نقدی روزانه از خودپرداز (ATM شبکه AfPay)
                </span>
                <span className="font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]">
                  {toPersianDigits('۰')} از {toPersianDigits(tierLimits.dailyAtmCashAfn.toLocaleString())} افغانی
                </span>
              </div>
              <div className="h-2 rounded-full bg-[#ECEEEB] dark:bg-[#232A26] overflow-hidden">
                <div className="h-full w-[3%] rounded-full bg-[#215928] dark:bg-[#A8E66B]" />
              </div>
            </div>

            {/* 2. Weekly ATM Cash Withdrawal (DAB Liquidity Directive: 150,000 AFN / week for individuals) */}
            <div className="space-y-1.5">
              <div className="flex items-center justify-between text-[12.5px]">
                <span className="font-bold text-[#505A53] dark:text-[#9EA9A1]">
                  سقف برداشت نقدی هفتگی (بخشنامه نقدینگی د افغانستان بانک)
                </span>
                <span className="font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]">
                  {toPersianDigits('۱۵,۰۰۰')} از {toPersianDigits(tierLimits.weeklyAtmCashAfn.toLocaleString())} افغانی
                </span>
              </div>
              <div className="h-2 rounded-full bg-[#ECEEEB] dark:bg-[#232A26] overflow-hidden">
                <div className="h-full w-[12%] rounded-full bg-[#215928] dark:bg-[#A8E66B]" />
              </div>
            </div>

            {/* 3. Daily POS Retail Purchase (AfPay Merchant Switch) */}
            <div className="space-y-1.5">
              <div className="flex items-center justify-between text-[12.5px]">
                <span className="font-bold text-[#505A53] dark:text-[#9EA9A1]">
                  خرید روزانه از پایانه‌های فروشگاهی (POS شبکه AfPay)
                </span>
                <span className="font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]">
                  {toPersianDigits('۴,۲۰۰')} از {toPersianDigits(tierLimits.dailyPosPurchaseAfn.toLocaleString())} افغانی
                </span>
              </div>
              <div className="h-2 rounded-full bg-[#ECEEEB] dark:bg-[#232A26] overflow-hidden">
                <div className="h-full w-[8%] rounded-full bg-[#215928] dark:bg-[#A8E66B]" />
              </div>
            </div>

            {/* 4. Daily P2P & APS Transfer */}
            <div className="space-y-1.5">
              <div className="flex items-center justify-between text-[12.5px]">
                <span className="font-bold text-[#505A53] dark:text-[#9EA9A1]">
                  انتقال پول روزانه (داخلی و سوئیچ ملی APS)
                </span>
                <span className="font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]">
                  {toPersianDigits('۱۲,۵۰۰')} از {toPersianDigits(tierLimits.dailyTransferAfn.toLocaleString())} افغانی
                </span>
              </div>
              <div className="h-2 rounded-full bg-[#ECEEEB] dark:bg-[#232A26] overflow-hidden">
                <div className="h-full w-[15%] rounded-full bg-[#215928] dark:bg-[#A8E66B]" />
              </div>
            </div>

            {/* 5. Monthly Total Cap (DAB Personal Account Monthly Cap: 500,000 AFN) */}
            <div className="space-y-1.5">
              <div className="flex items-center justify-between text-[12.5px]">
                <span className="font-bold text-[#505A53] dark:text-[#9EA9A1]">
                  سقف کل برداشت و تراکنش ماهانه (مقرره د افغانستان بانک)
                </span>
                <span className="font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]">
                  {toPersianDigits('۴۲,۰۰۰')} از {toPersianDigits(tierLimits.monthlyTotalAfn.toLocaleString())} افغانی
                </span>
              </div>
              <div className="h-2 rounded-full bg-[#ECEEEB] dark:bg-[#232A26] overflow-hidden">
                <div className="h-full w-[18%] rounded-full bg-[#111512] dark:bg-[#A8E66B]" />
              </div>
            </div>
          </div>

          {/* Configurable Daily Online / E-Commerce Limit */}
          <div className="pt-3 border-t border-[#E6EAE4] dark:border-[#242B27] space-y-2.5">
            <div className="flex items-center justify-between text-[12.5px]">
              <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                سقف مجاز خرید اینترنتی روزانه (قابل تنظیم توسط شما)
              </span>
              <span className="font-mono-tabular font-black text-[#215928] dark:text-[#A8E66B]">
                {toPersianDigits(onlineDailyLimitStep)},{toPersianDigits('۰۰۰')} افغانی
              </span>
            </div>
            <div className="grid grid-cols-4 gap-1.5 p-1 rounded-2xl bg-[#F4F5F3] dark:bg-[#181D1A]">
              {([25, 50, 100, 150] as const).map((val) => {
                const active = onlineDailyLimitStep === val;
                return (
                  <button
                    key={val}
                    type="button"
                    onClick={() => {
                      triggerHaptic('selection');
                      setOnlineDailyLimitStep(val);
                    }}
                    className={`h-9 rounded-xl text-[12px] font-mono-tabular font-extrabold transition-all whitespace-nowrap ${
                      active
                        ? 'bg-white dark:bg-[#262E29] text-[#111512] dark:text-[#A8E66B] shadow-2xs'
                        : 'text-[#505A53] dark:text-[#9EA9A1]'
                    }`}
                  >
                    {toPersianDigits(val)} هزار
                  </button>
                );
              })}
            </div>
          </div>

          {/* Official 3-Tier Da Afghanistan Bank & AfPay Statutory Comparison Table */}
          <div className="pt-3 border-t border-[#E6EAE4] dark:border-[#242B27] space-y-2">
            <div className="text-[12.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
              جدول سقف‌های مصوب د افغانستان بانک و شبکه ملی AfPay (به افغانی)
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-right text-[12px] border-collapse">
                <thead>
                  <tr className="border-b border-[#E6EAE4] dark:border-[#242B27] text-[#505A53] dark:text-[#9EA9A1]">
                    <th className="py-2 font-bold">نوع تراکنش</th>
                    <th className="py-2 font-bold">سطح ۱ (پایه)</th>
                    <th className="py-2 font-extrabold text-[#215928] dark:text-[#A8E66B]">
                      سطح ۲ (تذکره)
                    </th>
                    <th className="py-2 font-bold">سطح ۳ (تجاری)</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#E6EAE4] dark:divide-[#242B27] font-mono-tabular">
                  <tr>
                    <td className="py-2 font-sans font-bold">خودپرداز روزانه (ATM)</td>
                    <td className="py-2">{toPersianDigits('۱۰,۰۰۰')}</td>
                    <td className="py-2 font-black text-[#215928] dark:text-[#A8E66B]">
                      {toPersianDigits('۵۰,۰۰۰')}
                    </td>
                    <td className="py-2">{toPersianDigits('۱۰۰,۰۰۰')}</td>
                  </tr>
                  <tr>
                    <td className="py-2 font-sans font-bold">خودپرداز هفتگی (DAB)</td>
                    <td className="py-2">{toPersianDigits('۳۵,۰۰۰')}</td>
                    <td className="py-2 font-black text-[#215928] dark:text-[#A8E66B]">
                      {toPersianDigits('۱۵۰,۰۰۰')}
                    </td>
                    <td className="py-2">{toPersianDigits('۳۵۰,۰۰۰')}</td>
                  </tr>
                  <tr>
                    <td className="py-2 font-sans font-bold">کارت‌خوان روزانه (POS)</td>
                    <td className="py-2">{toPersianDigits('۲۵,۰۰۰')}</td>
                    <td className="py-2 font-black text-[#215928] dark:text-[#A8E66B]">
                      {toPersianDigits('۱۵۰,۰۰۰')}
                    </td>
                    <td className="py-2">{toPersianDigits('۵۰۰,۰۰۰')}</td>
                  </tr>
                  <tr>
                    <td className="py-2 font-sans font-bold">انتقال پول روزانه</td>
                    <td className="py-2">{toPersianDigits('۲۰,۰۰۰')}</td>
                    <td className="py-2 font-black text-[#215928] dark:text-[#A8E66B]">
                      {toPersianDigits('۲۵۰,۰۰۰')}
                    </td>
                    <td className="py-2">{toPersianDigits('۱,۰۰۰,۰۰۰')}</td>
                  </tr>
                  <tr>
                    <td className="py-2 font-sans font-bold">سقف کل ماهانه (DAB)</td>
                    <td className="py-2">{toPersianDigits('۱۰۰,۰۰۰')}</td>
                    <td className="py-2 font-black text-[#215928] dark:text-[#A8E66B]">
                      {toPersianDigits('۵۰۰,۰۰۰')}
                    </td>
                    <td className="py-2">{toPersianDigits('۲,۵۰۰,۰۰۰')}</td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* ========================================================================
          SHEET 1: CARD CREDENTIALS & ONE-TAP COPY (اطلاعات کارت)
         ======================================================================== */}
      {showCardDetailsSheet && (
        <div
          className="fixed inset-0 z-50 bg-black/65 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
          role="dialog"
          aria-modal="true"
          aria-label="اطلاعات کارت و شماره حساب"
        >
          <div className="w-full max-w-[430px] bg-white dark:bg-[#131715] rounded-t-[28px] sm:rounded-[28px] border-t sm:border border-[#DCE0DA] dark:border-[#262E29] p-5 space-y-4">
            <div className="flex items-center justify-between">
              <span className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                اطلاعات پشت کارت و شماره حساب
              </span>
              <button
                type="button"
                onClick={() => setShowCardDetailsSheet(false)}
                aria-label="بستن"
                className="w-9 h-9 rounded-full bg-[#F4F5F3] dark:bg-[#1E2420] flex items-center justify-center"
              >
                <X className="w-4.5 h-4.5" />
              </button>
            </div>

            <div className="rounded-2xl bg-[#F4F5F3] dark:bg-[#1B211E] divide-y divide-[#E4E8E2] dark:divide-[#262E29]">
              <div className="p-3.5 flex items-center justify-between gap-2">
                <div className="space-y-0.5">
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                    شماره ۱۶ رقمی کارت (شبکه ملی AfPay)
                  </div>
                  <div
                    className="text-[14px] font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]"
                    dir="ltr"
                  >
                    {format16CardGroupsHorizontal(cardNumber, false)}
                  </div>
                </div>
                <button
                  type="button"
                  onClick={handleCopyCardNumber}
                  className="h-9 px-3 rounded-xl bg-white dark:bg-[#262E29] text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] inline-flex items-center gap-1.5"
                >
                  {copiedCard ? (
                    <Check className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                  ) : (
                    <Copy className="w-3.5 h-3.5" />
                  )}
                  <span>{copiedCard ? 'کپی شد' : 'کپی'}</span>
                </button>
              </div>

              <div className="p-3.5 grid grid-cols-2 gap-3">
                <div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                    تاریخ انقضا (EXP)
                  </div>
                  <div
                    className="text-[14px] font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]"
                    dir="ltr"
                  >
                    {cardExpiry}
                  </div>
                </div>
                <div className="flex items-center justify-between">
                  <div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                      کد امنیتی (CVV2)
                    </div>
                    <div
                      className="text-[14px] font-mono-tabular font-black text-[#215928] dark:text-[#A8E66B]"
                      dir="ltr"
                    >
                      {cardCvv2}
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={handleCopyCvv}
                    className="h-8 px-2.5 rounded-lg bg-white dark:bg-[#262E29] text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2]"
                  >
                    {copiedCvv ? 'کپی شد' : 'کپی'}
                  </button>
                </div>
              </div>

              <div className="p-3.5 flex items-center justify-between gap-2">
                <div className="space-y-0.5 min-w-0">
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                    شماره حساب بین‌المللی (IBAN)
                  </div>
                  <div
                    className="text-[12.5px] font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2] truncate"
                    dir="ltr"
                  >
                    {ibanNumber}
                  </div>
                </div>
                <button
                  type="button"
                  onClick={handleCopyIbanNumber}
                  className="h-9 px-3 rounded-xl bg-white dark:bg-[#262E29] text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] inline-flex items-center gap-1.5 shrink-0"
                >
                  {copiedIban ? (
                    <Check className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                  ) : (
                    <Copy className="w-3.5 h-3.5" />
                  )}
                  <span>{copiedIban ? 'کپی شد' : 'کپی'}</span>
                </button>
              </div>
            </div>

            <button
              type="button"
              onClick={() => setShowCardDetailsSheet(false)}
              className="w-full h-11 rounded-full pbank-btn-primary text-[13px] font-black"
            >
              بستن
            </button>
          </div>
        </div>
      )}

      {/* ========================================================================
          SHEET 2: HOW QR COLOR-CODED CARD & AFPAY NETWORK WORKS
         ======================================================================== */}
      {showHowItWorksSheet && (
        <div
          className="fixed inset-0 z-50 bg-black/65 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
          role="dialog"
          aria-modal="true"
          aria-label="راهنمای شبکه ملی AfPay، کد رنگ و موارد لبه"
        >
          <div className="w-full max-w-[430px] bg-white dark:bg-[#131715] rounded-t-[28px] sm:rounded-[28px] border-t sm:border border-[#DCE0DA] dark:border-[#262E29] p-5 space-y-4 max-h-[88vh] overflow-y-auto">
            <div className="flex items-center justify-between">
              <span className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                نحوه کار کارت پی‌بانک و شبکه ملی AfPay
              </span>
              <button
                type="button"
                onClick={() => setShowHowItWorksSheet(false)}
                aria-label="بستن"
                className="w-9 h-9 rounded-full bg-[#F4F5F3] dark:bg-[#1E2420] flex items-center justify-center"
              >
                <X className="w-4.5 h-4.5" />
              </button>
            </div>

            <div className="rounded-2xl bg-[#F4F5F3] dark:bg-[#1B211E] p-4 space-y-3 divide-y divide-[#E4E8E2] dark:divide-[#262E29]">
              <div className="flex items-start gap-3">
                <span className="text-[13px] font-mono-tabular font-black text-[#215928] dark:text-[#A8E66B] mt-0.5">
                  ۰۱
                </span>
                <div className="space-y-0.5">
                  <div className="text-[13px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    خرید کارت به رنگ دلخواه از نمایندگی یا پیک
                  </div>
                  <p className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                    ما کارت‌ها را از قبل در رنگ‌های مختلف (پسته‌ای، آبی لاجوردی، مشکی و سفید) تولید و پلمپ کرده‌ایم. شما هر رنگی را که دوست دارید تهیه می‌کنید.
                  </p>
                </div>
              </div>

              <div className="pt-3 flex items-start gap-3">
                <span className="text-[13px] font-mono-tabular font-black text-[#215928] dark:text-[#A8E66B] mt-0.5">
                  ۰۲
                </span>
                <div className="space-y-0.5">
                  <div className="text-[13px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    تشخیص خودکار رنگ و شماره کارت با اسکن کد QR
                  </div>
                  <p className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                    در داخل کد QR و سریال پشت هر کارت، کد رنگ کارخانه ثبت شده است (`PB-PST` پسته‌ای، `PB-BLU` آبی، `PB-BLK` مشکی، `PB-WHT` سفید). به محض اسکن، کارت با همان رنگ واقعی در اپلیکیشن باز می‌شود.
                  </p>
                </div>
              </div>

              <div className="pt-3 flex items-start gap-3">
                <span className="text-[13px] font-mono-tabular font-black text-[#215928] dark:text-[#A8E66B] mt-0.5">
                  ۰۳
                </span>
                <div className="space-y-0.5">
                  <div className="text-[13px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    متصل به سوئیچ ملی تادیات افغانستان (APS / AfPay)
                  </div>
                  <p className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                    کارت شما تحت شبکه ملی **AfPay** و نظارت **د افغانستان بانک** کار می‌کند و در تمام خودپردازها (ATM) و کارت‌خوان‌های (POS) بانک‌های عضو سراسر افغانستان قابل استفاده است.
                  </p>
                </div>
              </div>
            </div>

            <div className="space-y-2 text-[12px] leading-relaxed">
              <div className="font-black text-[13px] text-[#111512] dark:text-[#F3F5F2]">
                قوانین کارمزد و امنیت در شبکه ملی AfPay:
              </div>
              <div className="rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] p-3 space-y-1">
                <div className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                  • کارمزد خرید از کارت‌خوان‌های فروشگاهی (POS) و خودپرداز پی‌بانک:
                </div>
                <p className="text-[#505A53] dark:text-[#9EA9A1]">
                  ۰ افغانی (کاملاً رایگان). برداشت نقدی از خودپرداز سایر بانک‌های عضو سوئیچ ملی APS (مانند AIB، عزیزی بانک و بانک ملی افغان) مشمول تعرفه مصوب سوئیچ ملی است.
                </p>
              </div>
              <div className="rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] p-3 space-y-1">
                <div className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                  • امنیت در برابر گم‌شدن قبل و بعد از اسکن:
                </div>
                <p className="text-[#505A53] dark:text-[#9EA9A1]">
                  پیش از اسکن کد QR، کارت خام است و ۰ افغانی موجودی دارد. پس از اتصال نیز در صورت مفقودی، با اسکن یک کارت جدید کل موجودی کیف پول بدون تغییر شماره حساب (IBAN) به کارت جدید منتقل می‌شود.
                </p>
              </div>
            </div>

            <button
              type="button"
              onClick={() => {
                setShowHowItWorksSheet(false);
                openQrScannerWizard();
              }}
              className="w-full h-11 rounded-full pbank-btn-primary text-[13px] font-black"
            >
              اسکن کد QR کارت خریداری‌شده
            </button>
          </div>
        </div>
      )}

      {/* ========================================================================
          SHEET 3: QR CODE SCANNER & FACTORY COLOR-ENCODED PAIRING WIZARD
         ======================================================================== */}
      {qrWizardStep !== 'closed' && (
        <div
          className="fixed inset-0 z-50 bg-black/65 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
          role="dialog"
          aria-modal="true"
          aria-label="اسکن کد QR و باز کردن کارت خریداری‌شده"
        >
          <div className="w-full max-w-[430px] bg-white dark:bg-[#131715] rounded-t-[28px] sm:rounded-[28px] border-t sm:border border-[#DCE0DA] dark:border-[#262E29] p-5 space-y-4 max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between">
              <div className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                {qrWizardStep === 'scan' && 'اسکن کد QR پشت کارت خریداری‌شده'}
                {qrWizardStep === 'confirm_pair' && 'کارت شناسایی شد · تأیید اتصال'}
                {qrWizardStep === 'set_pin' && 'تعیین رمز ۴ رقمی خودپرداز (ATM)'}
                {qrWizardStep === 'success' && 'کارت شما باز و به کیف پول متصل شد'}
              </div>
              <button
                type="button"
                onClick={() => setQrWizardStep('closed')}
                aria-label="بستن پنجره اسکن QR"
                className="w-9 h-9 rounded-full bg-[#F4F5F3] dark:bg-[#1E2420] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1]"
              >
                <X className="w-4.5 h-4.5" />
              </button>
            </div>

            {qrWizardStep === 'scan' && (
              <div className="space-y-4">
                <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                  کد QR پشت کارتی که خریده‌اید را اسکن کنید؛ سیستم از روی کد کارخانه، رنگ کارت و شماره ۱۶ رقمی شبکه ملی AfPay را خودکار شناسایی می‌کند.
                </p>

                <div className="relative mx-auto w-[216px] h-[216px] rounded-[24px] bg-[#0D110F] overflow-hidden border border-[#2C352F] flex flex-col items-center justify-center">
                  {cameraActive ? (
                    <video
                      ref={videoRef}
                      autoPlay
                      playsInline
                      muted
                      className="absolute inset-0 w-full h-full object-cover"
                    />
                  ) : (
                    <div className="flex flex-col items-center justify-center p-4 text-center space-y-2">
                      <QrCode className="w-11 h-11 text-[#A8E66B]" />
                      <span className="text-[12px] font-bold text-white/90">
                        کادر اسکن کد QR پشت کارت فیزیکی
                      </span>
                    </div>
                  )}

                  <div className="pointer-events-none absolute inset-5">
                    <div className="absolute top-0 left-0 w-6 h-6 border-t-2 border-l-2 border-[#A8E66B] rounded-tl-lg" />
                    <div className="absolute top-0 right-0 w-6 h-6 border-t-2 border-r-2 border-[#A8E66B] rounded-tr-lg" />
                    <div className="absolute bottom-0 left-0 w-6 h-6 border-b-2 border-l-2 border-[#A8E66B] rounded-bl-lg" />
                    <div className="absolute bottom-0 right-0 w-6 h-6 border-b-2 border-r-2 border-[#A8E66B] rounded-br-lg" />
                  </div>
                </div>

                {cameraNotice && (
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] text-center">
                    {cameraNotice}
                  </div>
                )}

                {/* Primary Scan Action: Scans the Purchased Pistachio Card (PB-PST-9040) */}
                <button
                  type="button"
                  onClick={() => handleProcessQrPayload('pbank://card/PB-PST-9040')}
                  className="w-full h-11.5 rounded-full pbank-btn-primary text-[13px] font-black flex items-center justify-center gap-2"
                >
                  <QrCode className="w-4.5 h-4.5" />
                  <span>اسکن کارت پسته‌ای خریداری‌شده (کد: PB-PST-9040)</span>
                </button>

                {/* Simulate scanning a physical card purchased in another factory color code */}
                <div className="space-y-1.5">
                  <div className="text-[12px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                    یا اگر کارت رنگ دیگری خریده‌اید، کد QR آن را اسکن کنید:
                  </div>
                  <div className="grid grid-cols-3 gap-1.5">
                    <button
                      type="button"
                      onClick={() => handleProcessQrPayload('pbank://card/PB-BLU-4812')}
                      className="h-9 px-2 rounded-xl bg-[#F4F5F3] dark:bg-[#1C221F] text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] inline-flex items-center justify-center gap-1.5 whitespace-nowrap"
                    >
                      <span className="w-2.5 h-2.5 rounded-full bg-[#2563EB] shrink-0" />
                      <span>کد آبی (BLU)</span>
                    </button>
                    <button
                      type="button"
                      onClick={() => handleProcessQrPayload('pbank://card/PB-BLK-7731')}
                      className="h-9 px-2 rounded-xl bg-[#F4F5F3] dark:bg-[#1C221F] text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] inline-flex items-center justify-center gap-1.5 whitespace-nowrap"
                    >
                      <span className="w-2.5 h-2.5 rounded-full bg-[#151917] border border-white/20 shrink-0" />
                      <span>کد مشکی (BLK)</span>
                    </button>
                    <button
                      type="button"
                      onClick={() => handleProcessQrPayload('pbank://card/PB-WHT-6105')}
                      className="h-9 px-2 rounded-xl bg-[#F4F5F3] dark:bg-[#1C221F] text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] inline-flex items-center justify-center gap-1.5 whitespace-nowrap"
                    >
                      <span className="w-2.5 h-2.5 rounded-full bg-white border border-black/25 shrink-0" />
                      <span>کد سفید (WHT)</span>
                    </button>
                  </div>
                </div>

                {/* Manual Serial Entry & Edge-Case Simulators */}
                <div className="pt-2 border-t border-[#E6EAE4] dark:border-[#242B27] space-y-2.5">
                  <button
                    type="button"
                    onClick={() => setShowManualSerialBox((v) => !v)}
                    className="w-full text-[12px] font-extrabold text-[#215928] dark:text-[#A8E66B] flex items-center justify-between"
                  >
                    <span>ورود دستی کد سریال پشت کارت (مثلاً PB-PST-9040)</span>
                    {showManualSerialBox ? (
                      <ChevronUp className="w-4 h-4" />
                    ) : (
                      <ChevronDown className="w-4 h-4" />
                    )}
                  </button>

                  {showManualSerialBox && (
                    <div className="space-y-2.5">
                      <div className="flex gap-2">
                        <input
                          type="text"
                          dir="ltr"
                          value={manualSerialInput}
                          onChange={(e) => {
                            setManualSerialInput(e.target.value);
                            setQrScanError('');
                          }}
                          placeholder="PB-PST-9040 / PB-BLU-4812"
                          aria-label="کد سریال پشت کارت"
                          className="flex-1 h-10.5 px-3.5 rounded-xl bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#2C352F] text-[13px] font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                        />
                        <button
                          type="button"
                          onClick={() => handleProcessQrPayload(manualSerialInput)}
                          className="h-10.5 px-4 rounded-xl bg-[#111512] dark:bg-[#A8E66B] text-white dark:text-[#0B1F0E] text-[12px] font-black whitespace-nowrap"
                        >
                          بررسی کد
                        </button>
                      </div>

                      <div className="flex flex-wrap gap-1.5">
                        <button
                          type="button"
                          onClick={() => handleProcessQrPayload('PB-PST-USED-0000')}
                          className="px-2.5 py-1 rounded-lg bg-[#F4F5F3] dark:bg-[#1C221F] text-[12px] font-bold text-[#505A53] dark:text-[#9EA9A1]"
                        >
                          تست کارت قبلاً متصل‌شده
                        </button>
                        <button
                          type="button"
                          onClick={() => handleProcessQrPayload('PB-PST-EXP-9999')}
                          className="px-2.5 py-1 rounded-lg bg-[#F4F5F3] dark:bg-[#1C221F] text-[12px] font-bold text-[#505A53] dark:text-[#9EA9A1]"
                        >
                          تست پاکت منقضی‌شده
                        </button>
                      </div>
                    </div>
                  )}

                  {qrScanError && (
                    <div className="rounded-xl bg-[#EF4444]/10 border border-[#EF4444]/25 p-3 text-[12px] font-bold text-[#EF4444]">
                      {qrScanError}
                    </div>
                  )}
                </div>
              </div>
            )}

            {qrWizardStep === 'confirm_pair' && pendingCardData && (
              <div className="space-y-4">
                <div className="rounded-2xl bg-[#F4F5F3] dark:bg-[#1B211E] p-4 space-y-2.5 text-[12.5px]">
                  <div className="flex items-center justify-between">
                    <span className="text-[#505A53] dark:text-[#9EA9A1]">کد سریال اسکن‌شده</span>
                    <span className="font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]" dir="ltr">
                      {pendingCardData.serial}
                    </span>
                  </div>
                  <div className="flex items-center justify-between">
                    <span className="text-[#505A53] dark:text-[#9EA9A1]">رنگ کارت خریداری‌شده</span>
                    <span className="font-extrabold text-[#215928] dark:text-[#A8E66B]">
                      {pendingCardData.colorNameFa}
                    </span>
                  </div>
                  <div className="flex items-center justify-between">
                    <span className="text-[#505A53] dark:text-[#9EA9A1]">شماره کارت (شبکه ملی AfPay)</span>
                    <span className="font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]" dir="ltr">
                      {format16CardGroupsHorizontal(pendingCardData.cardNumber, false)}
                    </span>
                  </div>
                  <div className="flex items-center justify-between">
                    <span className="text-[#505A53] dark:text-[#9EA9A1]">کیف پول مقصد</span>
                    <span className="font-mono-tabular font-extrabold text-[#111512] dark:text-[#F3F5F2]" dir="ltr">
                      @{username}
                    </span>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('selection');
                    setQrWizardStep('set_pin');
                  }}
                  className="w-full h-11.5 rounded-full pbank-btn-primary text-[13px] font-black"
                >
                  تأیید و تعیین رمز ۴ رقمی کارت
                </button>
              </div>
            )}

            {qrWizardStep === 'set_pin' && (
              <div className="space-y-4">
                <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] text-center">
                  رمز ۴ رقمی کارت خود را برای خودپردازهای شبکه ملی AfPay و کارت‌خوان‌ها تعیین کنید. (رمزهای ساده مانند ۱۱۱۱ یا ۱۲۳۴ مجاز نیستند)
                </p>

                <div className="flex items-center justify-center gap-3 py-1" dir="ltr">
                  {[0, 1, 2, 3].map((idx) => {
                    const ch = wizardPinInput[idx];
                    return (
                      <div
                        key={idx}
                        className={`w-12 h-13 rounded-2xl border flex items-center justify-center text-[18px] font-mono-tabular font-black ${
                          ch
                            ? 'border-[#215928] dark:border-[#A8E66B] bg-[#EAF6DF]/50 dark:bg-[#A8E66B]/15 text-[#111512] dark:text-[#F3F5F2]'
                            : 'border-[#DCE0DA] dark:border-[#2C352F] bg-[#F4F5F3] dark:bg-[#1B211E]'
                        }`}
                      >
                        {ch ? toPersianDigits(ch) : '•'}
                      </div>
                    );
                  })}
                </div>

                {wizardPinError && (
                  <div className="rounded-xl bg-[#EF4444]/10 border border-[#EF4444]/25 p-2.5 text-[12px] font-bold text-[#EF4444] text-center">
                    {wizardPinError}
                  </div>
                )}

                <div className="grid grid-cols-3 gap-2" dir="ltr">
                  {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((digit) => (
                    <button
                      key={digit}
                      type="button"
                      onClick={() => {
                        triggerHaptic('light');
                        setWizardPinError('');
                        if (wizardPinInput.length < 4) {
                          setWizardPinInput((p) => p + digit);
                        }
                      }}
                      className="h-11 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] text-[16px] font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-transform"
                    >
                      {toPersianDigits(digit)}
                    </button>
                  ))}
                  <button
                    type="button"
                    onClick={() => {
                      setWizardPinInput('');
                      setWizardPinError('');
                    }}
                    className="h-11 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] text-[12px] font-extrabold text-[#505A53] dark:text-[#9EA9A1]"
                  >
                    پاک‌کردن
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      triggerHaptic('light');
                      setWizardPinError('');
                      if (wizardPinInput.length < 4) {
                        setWizardPinInput((p) => p + '0');
                      }
                    }}
                    className="h-11 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] text-[16px] font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]"
                  >
                    {toPersianDigits('0')}
                  </button>
                  <button
                    type="button"
                    aria-label="حذف رقم آخر"
                    onClick={() => {
                      setWizardPinError('');
                      setWizardPinInput((p) => p.slice(0, -1));
                    }}
                    className="h-11 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2]"
                  >
                    <Delete className="w-4.5 h-4.5" />
                  </button>
                </div>

                <button
                  type="button"
                  onClick={handleCompleteCardActivation}
                  className="w-full h-11.5 rounded-full pbank-btn-primary text-[13px] font-black"
                >
                  نهایی‌سازی و باز کردن کارت در اپلیکیشن
                </button>
              </div>
            )}

            {qrWizardStep === 'success' && (
              <div className="space-y-4 text-center py-2">
                <div className="w-12 h-12 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/20 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center mx-auto">
                  <CheckCircle2 className="w-7 h-7" />
                </div>
                <div className="space-y-1">
                  <div className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    کارت شما با رنگ «{currentTheme.nameFa}» فعال شد!
                  </div>
                  <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1]">
                    کارت شبکه ملی AfPay با سریال <span className="font-mono-tabular font-bold" dir="ltr">{cardSerial}</span> به کیف پول شما متصل گردید.
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => setQrWizardStep('closed')}
                  className="w-full h-11 rounded-full pbank-btn-primary text-[13px] font-black"
                >
                  مشاهده کارت بازشده
                </button>
              </div>
            )}
          </div>
        </div>
      )}

      {/* ========================================================================
          SHEET 4: CHANGE 4-DIGIT CARD PIN
         ======================================================================== */}
      {showPinChangeSheet && (
        <div
          className="fixed inset-0 z-50 bg-black/65 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
          role="dialog"
          aria-modal="true"
          aria-label="تغییر رمز اول ۴ رقمی کارت"
        >
          <div className="w-full max-w-[420px] bg-white dark:bg-[#131715] rounded-t-[28px] sm:rounded-[28px] border-t sm:border border-[#DCE0DA] dark:border-[#262E29] p-5 space-y-4">
            <div className="flex items-center justify-between">
              <span className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                تغییر رمز اول کارت (۴ رقمی)
              </span>
              <button
                type="button"
                onClick={() => setShowPinChangeSheet(false)}
                aria-label="بستن"
                className="w-9 h-9 rounded-full bg-[#F4F5F3] dark:bg-[#1E2420] flex items-center justify-center"
              >
                <X className="w-4.5 h-4.5" />
              </button>
            </div>

            <div className="flex items-center justify-center gap-3 py-1" dir="ltr">
              {[0, 1, 2, 3].map((idx) => {
                const ch = changePinInput[idx];
                return (
                  <div
                    key={idx}
                    className="w-12 h-12 rounded-2xl border border-[#DCE0DA] dark:border-[#2C352F] bg-[#F4F5F3] dark:bg-[#1B211E] flex items-center justify-center text-[18px] font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]"
                  >
                    {ch ? toPersianDigits(ch) : '•'}
                  </div>
                );
              })}
            </div>

            {changePinError && (
              <div className="rounded-xl bg-[#EF4444]/10 border border-[#EF4444]/25 p-2.5 text-[12px] font-bold text-[#EF4444] text-center">
                {changePinError}
              </div>
            )}

            <div className="grid grid-cols-3 gap-2" dir="ltr">
              {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((digit) => (
                <button
                  key={digit}
                  type="button"
                  onClick={() => {
                    setChangePinError('');
                    if (changePinInput.length < 4) setChangePinInput((p) => p + digit);
                  }}
                  className="h-11 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] text-[16px] font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]"
                >
                  {toPersianDigits(digit)}
                </button>
              ))}
              <button
                type="button"
                onClick={() => {
                  setChangePinInput('');
                  setChangePinError('');
                }}
                className="h-11 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] text-[12px] font-extrabold text-[#505A53] dark:text-[#9EA9A1]"
              >
                پاک‌کردن
              </button>
              <button
                type="button"
                onClick={() => {
                  setChangePinError('');
                  if (changePinInput.length < 4) setChangePinInput((p) => p + '0');
                }}
                className="h-11 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] text-[16px] font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]"
              >
                {toPersianDigits('0')}
              </button>
              <button
                type="button"
                aria-label="حذف رقم"
                onClick={() => {
                  setChangePinError('');
                  setChangePinInput((p) => p.slice(0, -1));
                }}
                className="h-11 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2]"
              >
                <Delete className="w-4.5 h-4.5" />
              </button>
            </div>

            <button
              type="button"
              onClick={() => {
                const check = validatePhysicalCardPin(changePinInput);
                if (!check.valid) {
                  triggerHaptic('error');
                  setChangePinError(check.errorFa || 'رمز معتبر نیست.');
                  return;
                }
                triggerHaptic('success');
                setShowPinChangeSheet(false);
                setStatusBanner('رمز ۴ رقمی کارت با موفقیت تغییر یافت.');
                setTimeout(() => setStatusBanner(''), 3000);
              }}
              className="w-full h-11.5 rounded-full pbank-btn-primary text-[13px] font-black"
            >
              ثبت رمز جدید
            </button>
          </div>
        </div>
      )}

      {/* ========================================================================
          SHEET 5: GET / ORDER PHYSICAL CARD
         ======================================================================== */}
      {showGetCardSheet && (
        <div
          className="fixed inset-0 z-50 bg-black/65 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
          role="dialog"
          aria-modal="true"
          aria-label="خرید یا سفارش کارت فیزیکی"
        >
          <div className="w-full max-w-[430px] bg-white dark:bg-[#131715] rounded-t-[28px] sm:rounded-[28px] border-t sm:border border-[#DCE0DA] dark:border-[#262E29] p-5 space-y-4">
            <div className="flex items-center justify-between">
              <span className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                تهیه کارت پلمپ‌شده پی‌بانک (AfPay)
              </span>
              <button
                type="button"
                onClick={() => setShowGetCardSheet(false)}
                aria-label="بستن"
                className="w-9 h-9 rounded-full bg-[#F4F5F3] dark:bg-[#1E2420] flex items-center justify-center"
              >
                <X className="w-4.5 h-4.5" />
              </button>
            </div>

            <div className="grid grid-cols-2 gap-1.5 p-1 rounded-2xl bg-[#F4F5F3] dark:bg-[#181D1A]">
              <button
                type="button"
                onClick={() => setDeliveryMethod('booth')}
                className={`h-9.5 rounded-xl text-[12px] font-extrabold ${
                  deliveryMethod === 'booth'
                    ? 'bg-white dark:bg-[#262E29] text-[#111512] dark:text-[#A8E66B] shadow-2xs'
                    : 'text-[#505A53] dark:text-[#9EA9A1]'
                }`}
              >
                تهیه حضوری از نمایندگی
              </button>
              <button
                type="button"
                onClick={() => setDeliveryMethod('courier')}
                className={`h-9.5 rounded-xl text-[12px] font-extrabold ${
                  deliveryMethod === 'courier'
                    ? 'bg-white dark:bg-[#262E29] text-[#111512] dark:text-[#A8E66B] shadow-2xs'
                    : 'text-[#505A53] dark:text-[#9EA9A1]'
                }`}
              >
                ارسال با پیک پی‌بانک
              </button>
            </div>

            {deliveryMethod === 'booth' ? (
              <div className="space-y-3">
                <select
                  value={selectedCity}
                  onChange={(e) => setSelectedCity(e.target.value)}
                  aria-label="انتخاب نمایندگی پی‌بانک"
                  className="w-full h-11 px-3.5 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] border border-[#DCE0DA] dark:border-[#2C352F] text-[12.5px] font-bold text-[#111512] dark:text-[#F3F5F2]"
                >
                  <option value="کابل · شعبه مرکزی شهر نو">کابل · شعبه مرکزی شهر نو</option>
                  <option value="هرات · نمایندگی جاده بهزاد">هرات · نمایندگی جاده بهزاد</option>
                  <option value="مزارشریف · نمایندگی چهارراهی فردوسی">مزارشریف · نمایندگی چهارراهی فردوسی</option>
                  <option value="قندهار · نمایندگی عینو مینه">قندهار · نمایندگی عینو مینه</option>
                </select>
                <p className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                  در «{selectedCity}» می‌توانید کارت پلمپ‌شده را به رنگ دلخواهتان (پسته‌ای، آبی لاجوردی، مشکی یا سفید) دریافت کرده و سپس کد QR پشت آن را اسکن کنید.
                </p>
                <button
                  type="button"
                  onClick={() => {
                    setShowGetCardSheet(false);
                    openQrScannerWizard();
                  }}
                  className="w-full h-11 rounded-full pbank-btn-primary text-[13px] font-black"
                >
                  کارت را خریدم · اسکن کد QR
                </button>
              </div>
            ) : (
              <div className="space-y-3">
                <input
                  type="text"
                  value={courierAddress}
                  onChange={(e) => setCourierAddress(e.target.value)}
                  placeholder="نشانی دقیق تحویل (مثلاً: کابل، شهر نو، کوچه سوم)"
                  aria-label="نشانی تحویل کارت"
                  className="w-full h-11 px-3.5 rounded-xl bg-[#F4F5F3] dark:bg-[#1B211E] border border-[#DCE0DA] dark:border-[#2C352F] text-[12.5px] font-bold text-[#111512] dark:text-[#F3F5F2]"
                />
                {courierOrderedCode ? (
                  <div className="rounded-xl bg-[#EAF6DF] dark:bg-[#A8E66B]/15 p-3 text-[12px] font-bold text-[#215928] dark:text-[#A8E66B]">
                    سفارش شما با کد پیگیری <span className="font-mono-tabular font-black" dir="ltr">{courierOrderedCode}</span> ثبت شد. پس از تحویل پاکت، کد QR پشت کارت را اسکن کنید.
                  </div>
                ) : (
                  <button
                    type="button"
                    onClick={() => {
                      if (!courierAddress.trim()) {
                        setCourierAddress('کابل، شهر نو، سرک اول');
                      }
                      setCourierOrderedCode('PB-DLV-4092');
                    }}
                    className="w-full h-11 rounded-full pbank-btn-primary text-[13px] font-black"
                  >
                    ثبت سفارش ارسال کارت
                  </button>
                )}
              </div>
            )}
          </div>
        </div>
      )}

      {/* ========================================================================
          SHEET 6: LOST OR REPLACE CARD
         ======================================================================== */}
      {showReplaceSheet && (
        <div
          className="fixed inset-0 z-50 bg-black/65 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
          role="dialog"
          aria-modal="true"
          aria-label="مفقودی یا تعویض کارت"
        >
          <div className="w-full max-w-[420px] bg-white dark:bg-[#131715] rounded-t-[28px] sm:rounded-[28px] border-t sm:border border-[#DCE0DA] dark:border-[#262E29] p-5 space-y-4">
            <div className="flex items-center justify-between">
              <span className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                مفقودی یا جایگزینی کارت
              </span>
              <button
                type="button"
                onClick={() => setShowReplaceSheet(false)}
                aria-label="بستن"
                className="w-9 h-9 rounded-full bg-[#F4F5F3] dark:bg-[#1E2420] flex items-center justify-center"
              >
                <X className="w-4.5 h-4.5" />
              </button>
            </div>

            <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
              با تعویض کارت، کارت فعلی (<span className="font-mono-tabular font-bold" dir="ltr">{cardSerial}</span>) در سوئیچ ملی AfPay باطل می‌شود و ۱۰۰٪ موجودی افغانی و شماره حساب (IBAN) شما بدون تغییر به کارت جدیدی که اسکن می‌کنید منتقل می‌گردد.
            </p>

            <div className="space-y-2">
              <button
                type="button"
                onClick={() => {
                  setShowReplaceSheet(false);
                  openQrScannerWizard();
                }}
                className="w-full h-11 rounded-full pbank-btn-primary text-[13px] font-black"
              >
                اسکن کد QR کارت جدید
              </button>

              <button
                type="button"
                onClick={() => {
                  setIsCardLinked(false);
                  setShowReplaceSheet(false);
                  setStatusBanner('کارت قبلی در شبکه AfPay غیرفعال شد. اکنون می‌توانید کارت جدیدی اسکن کنید.');
                  setTimeout(() => setStatusBanner(''), 3500);
                }}
                className="w-full h-10.5 rounded-full bg-[#EF4444]/10 text-[#EF4444] text-[12.5px] font-extrabold"
              >
                سوزاندن کارت فعلی (بازگشت به حالت بدون کارت)
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
