import React, { useEffect, useState } from 'react';
import {
  ArrowRight,
  Check,
  Clock,
  Copy,
  MapPin,
  Plus,
  Share2,
  ShieldCheck,
  Store,
  Volume2,
  X,
} from 'lucide-react';
import {
  formatAFN,
  numberToPersianWords,
  toEnglishDigits,
  toPersianDigits,
} from '../utils/pbankLogic';
import {
  formatDariVoiceAnnouncement,
  generateDynamicQrModules,
  type PremiumState,
} from '../utils/premiumUtils';
import { triggerHaptic } from '../utils/haptics';
import {
  ScannerViewfinderIconSvg,
  TelegramVerifiedBadgeSvg,
} from './BespokeIcons';
import { PremiumAvatarAura } from './PremiumAvatarAura';

interface ReceiveModalProps {
  isOpen: boolean;
  onClose: () => void;
  initialMode?: 'qr' | 'scanner';
  userName?: string;
  username?: string;
  userPhone?: string;
  premiumState?: PremiumState;
  onSimulateIncomingDeposit: (amount: number, sourceLabel: string) => void;
}

const QUICK_AMOUNT_PRESETS = [500, 1000, 2500, 5000];

export const ReceiveModal: React.FC<ReceiveModalProps> = ({
  isOpen,
  onClose,
  initialMode = 'qr',
  userName = 'یوسف معتمدی',
  username = 'yousef_af',
  userPhone = '0799 123 456',
  premiumState,
  onSimulateIncomingDeposit,
}) => {
  const [mode, setMode] = useState<'qr' | 'scanner'>(initialMode);
  const [requestAmount, setRequestAmount] = useState('');
  const [draftAmount, setDraftAmount] = useState('');
  const [isEditingAmount, setIsEditingAmount] = useState(false);
  const [copiedField, setCopiedField] = useState<
    'none' | 'link' | 'username' | 'iban' | 'phone'
  >('none');
  const [voiceToast, setVoiceToast] = useState('');

  useEffect(() => {
    if (isOpen) {
      setMode(initialMode);
      setIsEditingAmount(false);
      setCopiedField('none');
      setVoiceToast('');
    }
  }, [isOpen, initialMode]);

  if (!isOpen) return null;

  const amountNum = Number(toEnglishDigits(requestAmount)) || 0;
  const draftAmountNum = Number(toEnglishDigits(draftAmount)) || 0;
  const displayIban = 'AF93 0001 2345 9040';
  const payLink =
    amountNum > 0
      ? `https://pbank.af/@${username}?amount=${amountNum}`
      : `https://pbank.af/@${username}`;

  const qrModules = generateDynamicQrModules(username, amountNum);
  const userInitial = userName.trim().charAt(0) || 'ی';
  const isUserPremium = Boolean(premiumState?.isActive);

  const triggerCopy = (
    field: 'link' | 'username' | 'iban' | 'phone',
    value: string
  ) => {
    triggerHaptic('success');
    if (navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(value).catch(() => {});
    }
    setCopiedField(field);
    window.setTimeout(() => {
      setCopiedField((curr) => (curr === field ? 'none' : curr));
    }, 1800);
  };

  const handleShareLink = async () => {
    triggerHaptic('medium');
    const shareText =
      amountNum > 0
        ? `درخواست دریافت ${formatAFN(amountNum)} افغانی در پی‌بانک (${userName}): ${payLink}`
        : `لینک دریافت پول پی‌بانک (${userName}): ${payLink}`;

    if (typeof navigator !== 'undefined' && navigator.share) {
      try {
        await navigator.share({
          title: 'دریافت پول · پی‌بانک',
          text: shareText,
          url: payLink,
        });
        return;
      } catch {
        // Fall through to clean clipboard copy
      }
    }
    triggerCopy('link', payLink);
  };

  const speakDariDeposit = (amt: number, sender: string) => {
    const text = formatDariVoiceAnnouncement(amt, sender);
    setVoiceToast(text);
    if (!premiumState?.isActive || !premiumState.voiceAnnouncerEnabled) return;
    try {
      if (typeof window !== 'undefined' && 'speechSynthesis' in window) {
        window.speechSynthesis.cancel();
        const u = new SpeechSynthesisUtterance(text);
        u.lang = 'fa-AF';
        u.rate = 0.95;
        window.speechSynthesis.speak(u);
      }
    } catch {
      // Visual confirmation banner remains active
    }
  };

  const openAmountEditor = () => {
    triggerHaptic('selection');
    setDraftAmount(requestAmount);
    setIsEditingAmount(true);
  };

  const applyDraftAmount = () => {
    triggerHaptic('success');
    setRequestAmount(draftAmountNum > 0 ? String(draftAmountNum) : '');
    setIsEditingAmount(false);
  };

  const isScanner = mode === 'scanner';

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="دریافت پول و اسکنر QR"
      className={`fixed inset-0 z-[60] flex justify-center overflow-y-auto transition-colors duration-200 ${
        isScanner
          ? 'bg-[#0B0D0C] text-[#F3F5F2]'
          : 'bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2]'
      }`}
    >
      <div className="w-full max-w-[420px] min-h-[100dvh] px-5 pt-4 pb-safe-bottom flex flex-col justify-between">
        {/* =================================================================== */}
        {/* TOP NAVIGATION BAR (APPLE-STYLE MINIMAL 3-ZONE HEADER)              */}
        {/* =================================================================== */}
        <div>
          <div className="flex items-center justify-between gap-2 mb-4">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onClose();
              }}
              aria-label="بازگشت به خانه"
              className={`w-11 h-11 rounded-full flex items-center justify-center active:scale-95 transition-transform ${
                isScanner
                  ? 'bg-white/10 text-white border border-white/15'
                  : 'bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2]'
              }`}
            >
              <ArrowRight className="w-5 h-5" />
            </button>

            {/* Centered Segmented Switcher */}
            <div
              className={`flex items-center p-1 rounded-full ${
                isScanner
                  ? 'bg-white/10 border border-white/12'
                  : 'bg-[#ECEEEB] dark:bg-[#1C221F]'
              }`}
            >
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setMode('qr');
                }}
                className={`h-9 px-4 rounded-full text-[13px] font-extrabold transition-all whitespace-nowrap ${
                  !isScanner
                    ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-xs'
                    : 'text-[#9EA9A1]'
                }`}
              >
                دریافت
              </button>
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setMode('scanner');
                }}
                className={`h-9 px-4 rounded-full text-[13px] font-extrabold transition-all flex items-center gap-1.5 whitespace-nowrap ${
                  isScanner
                    ? 'bg-[#A8E66B] text-[#0B1F0E]'
                    : 'text-[#505A53] dark:text-[#9EA9A1]'
                }`}
              >
                <ScannerViewfinderIconSvg className="w-3.5 h-3.5" />
                <span>اسکن</span>
              </button>
            </div>

            {!isScanner ? (
              <button
                type="button"
                onClick={handleShareLink}
                aria-label="اشتراک‌گذاری لینک دریافت"
                className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center active:scale-95 transition-transform"
              >
                {copiedField === 'link' ? (
                  <Check className="w-4.5 h-4.5 text-[#215928] dark:text-[#A8E66B]" />
                ) : (
                  <Share2 className="w-4.5 h-4.5" />
                )}
              </button>
            ) : (
              <div className="w-11 h-11" aria-hidden="true" />
            )}
          </div>

          {voiceToast && (
            <div className="mb-3 px-4 py-2.5 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 border border-[#215928]/20 dark:border-[#A8E66B]/30 text-[12.5px] font-extrabold text-[#173D1B] dark:text-[#D5F0B9] flex items-center gap-2.5">
              <Volume2 className="w-4.5 h-4.5 shrink-0 text-[#215928] dark:text-[#A8E66B]" />
              <span>{voiceToast}</span>
            </div>
          )}

          {/* ================================================================= */}
          {/* MODE A: QUIET-LUXURY RECEIVE PASS (APPLE PAY / REVOLUT STANDARD)  */}
          {/* ================================================================= */}
          {!isScanner ? (
            <div className="space-y-4">
              {/* HERO SINGLE-ELEVATION QR PASS CARD */}
              <div className="pbank-surface-card rounded-[28px] px-5 py-5 text-center space-y-4">
                {/* Identity Lockup with 1-Tap Copyable @username */}
                <div className="flex flex-col items-center gap-1.5">
                  <PremiumAvatarAura
                    isPremium={isUserPremium}
                    auraColorId={premiumState?.auraColorId || 'gold'}
                    size="sm"
                    showCornerBlueTick={false}
                  >
                    <div className="w-11 h-11 rounded-full bg-[#111512] dark:bg-[#A8E66B] text-[#A8E66B] dark:text-[#0B1F0E] flex items-center justify-center text-[17px] font-black">
                      {userInitial}
                    </div>
                  </PremiumAvatarAura>

                  <div className="space-y-0.5">
                    <div className="inline-flex items-center justify-center gap-1.5 text-[16.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                      <span>{userName}</span>
                      <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                    </div>
                    <div>
                      <button
                        type="button"
                        onClick={() => triggerCopy('username', `@${username}`)}
                        className="inline-flex items-center gap-1 text-[13px] font-semibold text-[#505A53] dark:text-[#9EA9A1] hover:text-[#111512] dark:hover:text-[#F3F5F2] transition-colors"
                      >
                        <span dir="ltr" className="tabular-nums">
                          @{username}
                        </span>
                        {copiedField === 'username' ? (
                          <Check className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                        ) : (
                          <Copy className="w-3 h-3 opacity-60" />
                        )}
                      </button>
                    </div>
                  </div>

                  {/* Quiet Business Profile Strip when Premium Business is Active */}
                  {premiumState?.isActive && premiumState.businessProfile.enabled && (
                    <div className="pt-0.5 flex flex-wrap items-center justify-center gap-x-2 gap-y-0.5 text-[12px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                      <span className="inline-flex items-center gap-1 text-[#215928] dark:text-[#A8E66B]">
                        <Store className="w-3.5 h-3.5" />
                        <span>{premiumState.businessProfile.shopNameFa}</span>
                      </span>
                      <span aria-hidden="true">·</span>
                      <span className="inline-flex items-center gap-1">
                        <MapPin className="w-3.5 h-3.5" />
                        <span>{premiumState.businessProfile.locationFa}</span>
                      </span>
                      <span aria-hidden="true">·</span>
                      <span className="inline-flex items-center gap-1">
                        <Clock className="w-3.5 h-3.5" />
                        <span>{premiumState.businessProfile.workingHoursFa}</span>
                      </span>
                    </div>
                  )}
                </div>

                {/* High-Precision Authentic 25×25 Banking QR Code */}
                <div className="w-[196px] h-[196px] mx-auto bg-white p-3.5 rounded-[20px] border border-[#DCE0DA]/80 flex items-center justify-center">
                  <svg
                    data-testid="dynamic-receive-qr"
                    viewBox="0 0 250 250"
                    className="w-full h-full text-[#111512]"
                    shapeRendering="geometricPrecision"
                  >
                    {/* Top-Left 7×7 Finder Pattern */}
                    <rect
                      x="5"
                      y="5"
                      width="60"
                      height="60"
                      rx="14"
                      fill="none"
                      stroke="currentColor"
                      strokeWidth="10"
                    />
                    <rect
                      x="20"
                      y="20"
                      width="30"
                      height="30"
                      rx="7"
                      fill="currentColor"
                    />

                    {/* Top-Right 7×7 Finder Pattern */}
                    <rect
                      x="185"
                      y="5"
                      width="60"
                      height="60"
                      rx="14"
                      fill="none"
                      stroke="currentColor"
                      strokeWidth="10"
                    />
                    <rect
                      x="200"
                      y="20"
                      width="30"
                      height="30"
                      rx="7"
                      fill="currentColor"
                    />

                    {/* Bottom-Left 7×7 Finder Pattern */}
                    <rect
                      x="5"
                      y="185"
                      width="60"
                      height="60"
                      rx="14"
                      fill="none"
                      stroke="currentColor"
                      strokeWidth="10"
                    />
                    <rect
                      x="20"
                      y="200"
                      width="30"
                      height="30"
                      rx="7"
                      fill="currentColor"
                    />

                    {/* 25×25 Version-2 Precision Rounded Modules */}
                    {qrModules.map((row, rIdx) =>
                      row.map((active, cIdx) => {
                        if (!active) return null;
                        return (
                          <rect
                            key={`q-${rIdx}-${cIdx}`}
                            x={cIdx * 10 + 1}
                            y={rIdx * 10 + 1}
                            width="8"
                            height="8"
                            rx="2.4"
                            fill="currentColor"
                          />
                        );
                      })
                    )}

                    {/* Center Minimal PBank Crest */}
                    <rect
                      x="101"
                      y="101"
                      width="48"
                      height="48"
                      rx="13"
                      fill="#111512"
                    />
                    <text
                      x="125"
                      y="135"
                      textAnchor="middle"
                      fill="#A8E66B"
                      fontSize="28"
                      fontWeight="900"
                      fontFamily="Plus Jakarta Sans, sans-serif"
                    >
                      P
                    </text>
                  </svg>
                </div>

                {/* Progressive-Disclosure Requested Amount Control */}
                {amountNum > 0 ? (
                  <div className="space-y-1">
                    <div className="flex items-baseline justify-center gap-1.5">
                      <span
                        data-testid="qr-requested-amount"
                        dir="ltr"
                        className="text-[28px] leading-none font-black tabular-nums tracking-tight text-[#111512] dark:text-[#F3F5F2]"
                      >
                        {formatAFN(amountNum)}
                      </span>
                      <span className="text-[14px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                        افغانی
                      </span>
                    </div>
                    <div className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
                      {numberToPersianWords(amountNum)} افغانی
                    </div>
                    <div className="flex items-center justify-center gap-4 pt-0.5">
                      <button
                        type="button"
                        onClick={openAmountEditor}
                        className="text-[13px] font-extrabold text-[#215928] dark:text-[#A8E66B] min-h-[32px] px-2"
                      >
                        تغییر مبلغ
                      </button>
                      <span className="text-[#DCE0DA] dark:text-[#272F2A]">|</span>
                      <button
                        type="button"
                        onClick={() => {
                          triggerHaptic('light');
                          setRequestAmount('');
                        }}
                        className="text-[13px] font-bold text-[#505A53] dark:text-[#9EA9A1] min-h-[32px] px-2"
                      >
                        حذف مبلغ
                      </button>
                    </div>
                  </div>
                ) : (
                  <div>
                    <button
                      type="button"
                      data-testid="set-receive-amount-btn"
                      onClick={openAmountEditor}
                      className="h-10.5 px-5 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[#215928] dark:text-[#A8E66B] text-[13.5px] font-extrabold inline-flex items-center gap-1.5 active:scale-95 transition-transform"
                    >
                      <Plus className="w-4 h-4" />
                      <span>تعیین مبلغ مشخص</span>
                    </button>
                  </div>
                )}
              </div>

              {/* CLEAN 2-ROW NON-REDUNDANT ACCOUNT DETAILS LIST (1-TAP COPY) */}
              <div className="pbank-surface-card rounded-[22px] divide-y divide-[#DCE0DA] dark:divide-[#272F2A] overflow-hidden">
                <button
                  type="button"
                  onClick={() => triggerCopy('iban', displayIban)}
                  className="w-full min-h-[52px] px-5 py-3 flex items-center justify-between gap-3 hover:bg-[#F4F5F3]/70 dark:hover:bg-[#1C221F]/60 transition-colors"
                >
                  <span className="text-[13.5px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                    شماره حساب (IBAN)
                  </span>
                  <span className="inline-flex items-center gap-2">
                    <span
                      dir="ltr"
                      className="text-[13.5px] font-extrabold tabular-nums text-[#111512] dark:text-[#F3F5F2]"
                    >
                      {displayIban}
                    </span>
                    {copiedField === 'iban' ? (
                      <Check className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
                    ) : (
                      <Copy className="w-4 h-4 text-[#66716A] dark:text-[#7A867E]" />
                    )}
                  </span>
                </button>

                <button
                  type="button"
                  onClick={() => triggerCopy('phone', userPhone)}
                  className="w-full min-h-[52px] px-5 py-3 flex items-center justify-between gap-3 hover:bg-[#F4F5F3]/70 dark:hover:bg-[#1C221F]/60 transition-colors"
                >
                  <span className="text-[13.5px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                    شماره موبایل
                  </span>
                  <span className="inline-flex items-center gap-2">
                    <span
                      dir="ltr"
                      className="text-[14px] font-extrabold tabular-nums text-[#111512] dark:text-[#F3F5F2]"
                    >
                      {toPersianDigits(userPhone)}
                    </span>
                    {copiedField === 'phone' ? (
                      <Check className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
                    ) : (
                      <Copy className="w-4 h-4 text-[#66716A] dark:text-[#7A867E]" />
                    )}
                  </span>
                </button>
              </div>
            </div>
          ) : (
            /* ================================================================= */
            /* MODE B: FULL-BLEED OBSIDIAN APPLE-GRADE QR SCANNER                */
            /* ================================================================= */
            <div className="flex flex-col items-center text-center pt-6 space-y-7">
              <div className="relative w-[256px] h-[256px] rounded-[32px] bg-[#141816] border border-white/10 flex items-center justify-center overflow-hidden">
                {/* Precision Corner Reticles */}
                <div className="w-[196px] h-[196px] relative flex items-center justify-center">
                  <div className="absolute top-0 right-0 w-8 h-8 border-t-[3.5px] border-r-[3.5px] border-[#A8E66B] rounded-tr-2xl" />
                  <div className="absolute top-0 left-0 w-8 h-8 border-t-[3.5px] border-l-[3.5px] border-[#A8E66B] rounded-tl-2xl" />
                  <div className="absolute bottom-0 right-0 w-8 h-8 border-b-[3.5px] border-r-[3.5px] border-[#A8E66B] rounded-br-2xl" />
                  <div className="absolute bottom-0 left-0 w-8 h-8 border-b-[3.5px] border-l-[3.5px] border-[#A8E66B] rounded-bl-2xl" />
                  <div className="w-full h-[2px] bg-gradient-to-r from-transparent via-[#A8E66B] to-transparent opacity-85" />
                </div>
              </div>

              <div className="space-y-2 max-w-[300px]">
                <h2 className="text-[18px] font-black text-[#F3F5F2]">
                  کد QR را در کادر قرار دهید
                </h2>
                <p className="text-[13.5px] text-[#9EA9A1] leading-relaxed">
                  پرداخت یا دریافت فوری بدون کارمزد با تأیید خودکار نام صاحب حساب
                </p>
              </div>

              <div className="inline-flex items-center gap-1.5 text-[12.5px] font-bold text-[#A8E66B]">
                <ShieldCheck className="w-4 h-4 shrink-0" />
                <span>رمزنگاری بانکی پی‌بانک فعال است</span>
              </div>
            </div>
          )}
        </div>

        {/* =================================================================== */}
        {/* THUMB-ZONE FOOTER (STRICTLY 1 PRIMARY CTA + 1 QUIET ACTION)         */}
        {/* =================================================================== */}
        <div className="pt-4 space-y-1.5">
          {!isScanner ? (
            <>
              <button
                type="button"
                onClick={handleShareLink}
                className="pbank-btn-primary w-full h-[52px] rounded-full font-black text-[15px] flex items-center justify-center gap-2"
              >
                {copiedField === 'link' ? (
                  <>
                    <Check className="w-4.5 h-4.5" />
                    <span>لینک دریافت کپی شد</span>
                  </>
                ) : (
                  <>
                    <Share2 className="w-4.5 h-4.5" />
                    <span>اشتراک‌گذاری لینک دریافت</span>
                  </>
                )}
              </button>

              <button
                type="button"
                data-testid="simulate-receive-deposit-btn"
                onClick={() => {
                  triggerHaptic('success');
                  const finalAmt = amountNum || 1000;
                  speakDariDeposit(finalAmt, 'واریز فوری پی‌بانک');
                  onSimulateIncomingDeposit(finalAmt, 'دریافت پول به حساب');
                  onClose();
                }}
                className="w-full h-10 rounded-full text-[13px] font-bold text-[#505A53] dark:text-[#9EA9A1] hover:text-[#111512] dark:hover:text-[#F3F5F2] transition-colors"
              >
                افزودن فوری {formatAFN(amountNum || 1000)} افغانی به موجودی
              </button>
            </>
          ) : (
            <>
              <button
                type="button"
                data-testid="simulate-qr-scan-btn"
                onClick={() => {
                  triggerHaptic('success');
                  speakDariDeposit(1500, 'احمد ولی قاسمی');
                  onSimulateIncomingDeposit(1500, 'دریافت پول با اسکنر QR');
                  onClose();
                }}
                className="w-full h-[54px] rounded-full bg-[#A8E66B] hover:bg-[#B9EE82] text-[#0B1F0E] font-black text-[15px] flex items-center justify-center gap-2 active:scale-[0.98] transition-transform"
              >
                <ScannerViewfinderIconSvg className="w-4.5 h-4.5" />
                <span>اسکن نمونه و دریافت ۱,۵۰۰ افغانی</span>
              </button>

              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setMode('qr');
                }}
                className="w-full h-11 rounded-full text-[13.5px] font-bold text-[#9EA9A1] hover:text-white transition-colors"
              >
                نمایش کد QR من
              </button>
            </>
          )}
        </div>
      </div>

      {/* ===================================================================== */}
      {/* FOCUSED APPLE-STYLE AMOUNT REQUEST SHEET (PROGRESSIVE DISCLOSURE)     */}
      {/* ===================================================================== */}
      {isEditingAmount && (
        <div
          className="fixed inset-0 z-[70] bg-[#0B0D0C]/62 backdrop-blur-[6px] flex items-end justify-center"
          onClick={() => setIsEditingAmount(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-[420px] bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] rounded-t-[28px] px-5 pt-3 pb-safe-bottom border-t border-[#DCE0DA] dark:border-[#272F2A] space-y-5"
          >
            <div className="w-10 h-1 rounded-full bg-[#DCE0DA] dark:bg-[#272F2A] mx-auto" />

            <div className="flex items-center justify-between">
              <h3 className="text-[16px] font-black">تعیین مبلغ دریافت</h3>
              <button
                type="button"
                onClick={() => setIsEditingAmount(false)}
                aria-label="بستن"
                className="w-10 h-10 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1]"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <div className="text-center space-y-2 py-2">
              <div className="flex items-baseline justify-center gap-2">
                <input
                  type="text"
                  inputMode="numeric"
                  dir="ltr"
                  autoFocus
                  aria-label="مبلغ درخواستی به افغانی"
                  placeholder="۰"
                  value={toPersianDigits(draftAmount)}
                  onChange={(e) =>
                    setDraftAmount(
                      toEnglishDigits(e.target.value).replace(/\D/g, '').slice(0, 6)
                    )
                  }
                  className="w-44 bg-transparent text-center text-[42px] leading-none font-black tabular-nums tracking-tight text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#DCE0DA] dark:placeholder:text-[#272F2A] focus:outline-none"
                />
                <span className="text-[16px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                  افغانی
                </span>
              </div>

              <div className="text-[13px] font-semibold text-[#505A53] dark:text-[#9EA9A1] min-h-[20px]">
                {draftAmountNum > 0
                  ? `${numberToPersianWords(draftAmountNum)} افغانی`
                  : 'بدون مبلغ (فرستنده مبلغ را تعیین می‌کند)'}
              </div>
            </div>

            <div className="grid grid-cols-4 gap-2">
              {QUICK_AMOUNT_PRESETS.map((amt) => {
                const active = draftAmountNum === amt;
                return (
                  <button
                    key={amt}
                    type="button"
                    onClick={() => {
                      triggerHaptic('selection');
                      setDraftAmount(String(amt));
                    }}
                    className={`h-10 rounded-full text-[13px] font-extrabold font-mono-tabular transition-colors ${
                      active
                        ? 'bg-[#111512] dark:bg-[#F3F5F2] text-white dark:text-[#0B0D0C]'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53] dark:text-[#9EA9A1]'
                    }`}
                  >
                    {formatAFN(amt)}
                  </button>
                );
              })}
            </div>

            <button
              type="button"
              onClick={applyDraftAmount}
              className="pbank-btn-primary w-full h-[54px] rounded-full font-black text-[15px]"
            >
              {draftAmountNum > 0
                ? `اعمال ${formatAFN(draftAmountNum)} افغانی روی QR`
                : 'تنظیم به حالت مبلغ آزاد'}
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
