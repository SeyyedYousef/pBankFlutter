import React, { useEffect, useRef, useState } from 'react';
import {
  ArrowLeft,
  ArrowRight,
  Camera,
  Check,
  Delete,
  Moon,
  Sun,
  Trash2,
} from 'lucide-react';
import {
  detectAfghanOperator,
  toEnglishDigits,
  toPersianDigits,
  validateAfghanPhone,
} from '../utils/pbankLogic';
import type { KycCaptureSlot, KycStatus } from '../utils/kycStateMachine';
import { triggerHaptic } from '../utils/haptics';
import { PBankVaultHeroSvg, UserAvatarRender } from './BespokeIcons';
import { OfflineIndicator } from './PWAInstallManager';

export interface RegisteredUser {
  name: string;
  firstName?: string;
  lastName?: string;
  birthDateFa?: string;
  tazkiraNumber?: string;
  kycTier?: 1 | 2 | 3;
  kycStatus?: KycStatus;
  kycRejectionReasonFa?: string | null;
  kycRejectionTarget?: KycCaptureSlot | null;
  username: string;
  verifiedFullName: string;
  isKycVerified: boolean;
  phone: string;
  iban: string;
  avatarId: string;
  customAvatarUrl?: string | null;
  bio?: string;
  referralCodeUsed?: string;
  fingerprintEnabled?: boolean;
}

interface OnboardingFlowProps {
  isDark: boolean;
  onToggleTheme: () => void;
  onComplete: (user: RegisteredUser, referralBonusAFN?: number) => void;
}

type AuthStep = 'welcome' | 'phone' | 'otp' | 'profile_photo';

const AFGHAN_OPERATORS_LIST = [
  { id: 'roshan', nameFa: 'روشن' },
  { id: 'etisalat', nameFa: 'اتصالات' },
  { id: 'awcc', nameFa: 'افغان بیسیم' },
  { id: 'atoma', nameFa: 'اتوما' },
  { id: 'salaam', nameFa: 'سلام' },
] as const;

export const OnboardingFlow: React.FC<OnboardingFlowProps> = ({
  isDark,
  onToggleTheme,
  onComplete,
}) => {
  const [step, setStep] = useState<AuthStep>('welcome');

  // Step 1: Phone Number (+93 | 799 123 456)
  const [phoneInput, setPhoneInput] = useState<string>('0799123456');
  const [showConfirmPhoneModal, setShowConfirmPhoneModal] =
    useState<boolean>(false);

  // Step 2: 5-Digit SMS OTP + Resend Countdown
  const [otpInput, setOtpInput] = useState<string>('48291');
  const [otpResendSeconds, setOtpResendSeconds] = useState<number>(60);
  const [otpResentNotice, setOtpResentNotice] = useState<boolean>(false);
  const otpInputRef = useRef<HTMLInputElement | null>(null);

  // Step 3: Post-OTP Default Short Handle (user1243) + Gallery-Only Profile Photo
  const [defaultUserHandle, setDefaultUserHandle] =
    useState<string>('user1243');
  const [customAvatarUrl, setCustomAvatarUrl] = useState<string | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  const [errorFa, setErrorFa] = useState<string>('');

  useEffect(() => {
    if (step !== 'otp' || otpResendSeconds <= 0) return;
    const timer = window.setInterval(() => {
      setOtpResendSeconds((prev) => (prev > 0 ? prev - 1 : 0));
    }, 1000);
    return () => window.clearInterval(timer);
  }, [step, otpResendSeconds]);

  const normalizedPhoneDigits = (() => {
    const raw = toEnglishDigits(phoneInput).replace(/\D/g, '');
    if (raw.startsWith('7')) {
      return `0${raw.slice(0, 9)}`;
    }
    return raw.slice(0, 10);
  })();

  const phoneCheck = validateAfghanPhone(normalizedPhoneDigits);
  const operator = detectAfghanOperator(normalizedPhoneDigits);

  const subscriberDisplay = (() => {
    const sub = normalizedPhoneDigits.startsWith('0')
      ? normalizedPhoneDigits.slice(1)
      : normalizedPhoneDigits;
    const p1 = sub.slice(0, 3);
    const p2 = sub.slice(3, 6);
    const p3 = sub.slice(6, 9);
    return [p1, p2, p3].filter(Boolean).join(' ');
  })();

  const handleAvatarUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === 'string') {
        setCustomAvatarUrl(reader.result);
      }
    };
    reader.readAsDataURL(file);
  };

  const handlePhoneSubmit = (e?: React.FormEvent) => {
    if (e) e.preventDefault();
    if (!phoneCheck.valid) {
      setErrorFa(
        phoneCheck.errorFa || 'شماره موبایل معتبر نیست (مثال: ۰۷۹۹۱۲۳۴۵۶).'
      );
      return;
    }
    setErrorFa('');
    setShowConfirmPhoneModal(true);
  };

  const proceedToOtp = () => {
    setShowConfirmPhoneModal(false);
    setErrorFa('');
    setOtpResendSeconds(60);
    setOtpResentNotice(false);
    setStep('otp');
  };

  const handleOtpSubmit = (e?: React.FormEvent) => {
    if (e) e.preventDefault();
    const cleanOtp = toEnglishDigits(otpInput).replace(/\D/g, '');
    if (cleanOtp.length !== 5) {
      setErrorFa('کد ۵ رقمی را کامل وارد کنید.');
      return;
    }
    setErrorFa('');
    const last4 = normalizedPhoneDigits.slice(-4);
    const autoHandle =
      last4 === '3456' ? 'user1243' : `user${last4 || '1243'}`;
    setDefaultUserHandle(autoHandle);
    setStep('profile_photo');
  };

  const finishLogin = () => {
    const cleanPhone = phoneCheck.valid
      ? phoneCheck.formatted
      : '0799 123 456';

    onComplete({
      name: defaultUserHandle,
      firstName: defaultUserHandle,
      lastName: '',
      birthDateFa: 'ثبت‌نشده',
      tazkiraNumber: 'ثبت‌نشده',
      kycTier: 1,
      username: defaultUserHandle,
      verifiedFullName: 'یوسف معتمدی',
      isKycVerified: false,
      phone: cleanPhone,
      iban: 'AF93 0012 0000 4821 9040',
      avatarId: 'monogram',
      customAvatarUrl,
      fingerprintEnabled: true,
    });
  };

  const handleKeypadDigit = (digit: string) => {
    triggerHaptic('light');
    setErrorFa('');
    if (step === 'phone') {
      const sub = normalizedPhoneDigits.startsWith('0')
        ? normalizedPhoneDigits.slice(1)
        : normalizedPhoneDigits;
      if (sub.length < 9) {
        const nextSub = sub + digit;
        setPhoneInput(nextSub ? `0${nextSub}` : '');
      }
    } else if (step === 'otp') {
      const current = toEnglishDigits(otpInput).replace(/\D/g, '');
      if (current.length < 5) {
        setOtpInput(current + digit);
      }
    }
  };

  const handleKeypadBackspace = () => {
    triggerHaptic('light');
    setErrorFa('');
    if (step === 'phone') {
      const sub = normalizedPhoneDigits.startsWith('0')
        ? normalizedPhoneDigits.slice(1)
        : normalizedPhoneDigits;
      const nextSub = sub.slice(0, -1);
      setPhoneInput(nextSub ? `0${nextSub}` : '');
    } else if (step === 'otp') {
      const current = toEnglishDigits(otpInput).replace(/\D/g, '');
      setOtpInput(current.slice(0, -1));
    }
  };

  const onboardingStepIndex =
    step === 'phone' ? 1 : step === 'otp' ? 2 : step === 'profile_photo' ? 3 : 0;

  return (
    <div className="min-h-[100dvh] w-full bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center select-none transition-colors">
      <OfflineIndicator />
      <div className="w-full max-w-[420px] min-h-[100dvh] flex flex-col justify-between px-6 pt-6 pb-[max(1.5rem,env(safe-area-inset-bottom))] relative overflow-hidden">
        {/* Top Minimal Navigation Bar */}
        <div className="space-y-3 relative z-10">
          <div className="flex items-center justify-between">
            {step !== 'welcome' ? (
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setErrorFa('');
                  if (step === 'phone') setStep('welcome');
                  else if (step === 'otp') setStep('phone');
                  else if (step === 'profile_photo') setStep('otp');
                }}
                aria-label="بازگشت"
                className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-transform"
              >
                <ArrowRight className="w-5 h-5" />
              </button>
            ) : (
              <div className="w-11" />
            )}

            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onToggleTheme();
              }}
              aria-label={isDark ? 'تغییر به تم روشن' : 'تغییر به تم تاریک'}
              className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-transform"
            >
              {isDark ? (
                <Sun className="w-5 h-5 text-[#A8E66B]" />
              ) : (
                <Moon className="w-5 h-5 text-[#215928]" />
              )}
            </button>
          </div>

          {/* Connected 3-Step Onboarding Progress Bar */}
          {onboardingStepIndex > 0 && (
            <div className="flex items-center gap-1.5 px-1" aria-label="مراحل ورود به پی‌بانک">
              {(
                [
                  { id: 1, label: 'شماره موبایل' },
                  { id: 2, label: 'کد تأیید' },
                  { id: 3, label: 'پروفایل' },
                ] as const
              ).map((item, idx) => {
                const isDone = onboardingStepIndex > item.id;
                const isCurrent = onboardingStepIndex === item.id;
                return (
                  <React.Fragment key={item.id}>
                    {idx > 0 && (
                      <div className="flex-1 h-[2px] rounded-full bg-[#DCE0DA] dark:bg-[#272F2A] overflow-hidden">
                        <div
                          className={`h-full rounded-full transition-all duration-200 ${
                            onboardingStepIndex >= item.id
                              ? 'w-full bg-[#215928] dark:bg-[#A8E66B]'
                              : 'w-0'
                          }`}
                        />
                      </div>
                    )}
                    <div className="flex items-center gap-1.5 shrink-0">
                      <span
                        className={`w-5.5 h-5.5 rounded-full text-[11px] font-black flex items-center justify-center transition-colors ${
                          isDone
                            ? 'bg-[#215928] text-[#A3E063] dark:bg-[#A8E66B] dark:text-[#0B1F0E]'
                            : isCurrent
                              ? 'bg-[#A3E063] text-[#0E2412]'
                              : 'bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#66716A]'
                        }`}
                      >
                        {isDone ? (
                          <Check className="w-3 h-3" strokeWidth={3} />
                        ) : (
                          toPersianDigits(item.id)
                        )}
                      </span>
                      <span
                        className={`text-[12px] ${
                          isCurrent
                            ? 'font-extrabold text-[#111512] dark:text-[#F3F5F2]'
                            : isDone
                              ? 'font-bold text-[#215928] dark:text-[#A8E66B]'
                              : 'font-medium text-[#66716A] dark:text-[#7A867E]'
                        }`}
                      >
                        {item.label}
                      </span>
                    </div>
                  </React.Fragment>
                );
              })}
            </div>
          )}
        </div>

        {/* =====================================================================
            STEP 1: QUIET LUXURY PLATINUM + PISTACHIO WELCOME SCREEN
           ===================================================================== */}
        {step === 'welcome' && (
          <>
            <div className="my-auto text-center space-y-7 relative z-10">
              <div className="flex justify-center">
                <PBankVaultHeroSvg className="w-36 h-36" />
              </div>

              <div className="space-y-3">
                <h1 className="text-[36px] font-black tracking-tight text-[#111512] dark:text-[#F3F5F2] leading-none">
                  پی‌بانک
                </h1>
                <p className="text-[18px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                  برای پیشگامان · For Pioneers
                </p>
                <p className="text-[15px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-relaxed max-w-[280px] mx-auto">
                  حساب افغانی، انتقال فوری پول و پرداخت بل برق بدون کارمزد
                </p>
              </div>
            </div>

            <div className="relative z-10">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('medium');
                  setStep('phone');
                }}
                className="w-full h-[56px] rounded-full pbank-btn-primary font-extrabold text-[16px] flex items-center justify-center gap-2"
              >
                <span>شروع با شماره موبایل</span>
                <ArrowLeft className="w-5 h-5" />
              </button>
            </div>
          </>
        )}

        {/* =====================================================================
            STEP 2: SINGLE-ELEVATION PHONE ENTRY (+93) — ZERO COUNTRY ROW
           ===================================================================== */}
        {step === 'phone' && (
          <div className="flex-1 flex flex-col justify-between pt-4 relative z-10">
            <form onSubmit={handlePhoneSubmit} className="space-y-5">
              <div className="text-center space-y-1.5">
                <h1 className="text-[24px] font-black tracking-tight text-[#111512] dark:text-[#F3F5F2]">
                  ورود به پی‌بانک
                </h1>
                <p className="text-[14.5px] text-[#505A53] dark:text-[#9EA9A1]">
                  شماره موبایل خود را برای دریافت کد تأیید وارد کنید.
                </p>
              </div>

              {/* Single-Elevation Form Stack (Afghanistan +93 Direct Input) */}
              <div className="space-y-3">
                {/* Unified Single-Elevation Phone Number Bar */}
                <div
                  className="w-full h-14 rounded-2xl bg-white dark:bg-[#141816] border-[1.5px] border-[#DCE0DA] dark:border-[#272F2A] focus-within:border-[#215928] dark:focus-within:border-[#A8E66B] px-4 flex items-center transition-colors"
                  dir="ltr"
                >
                  <span className="text-[17px] font-black font-mono-tabular text-[#215928] dark:text-[#A8E66B] pr-3.5 border-r border-[#DCE0DA] dark:border-[#272F2A] select-none shrink-0">
                    +93
                  </span>

                  <input
                    id="onboard-phone"
                    type="tel"
                    dir="ltr"
                    aria-label="شماره موبایل"
                    value={subscriberDisplay}
                    onChange={(e) => {
                      const raw = toEnglishDigits(e.target.value).replace(
                        /\D/g,
                        ''
                      );
                      if (!raw) {
                        setPhoneInput('');
                      } else if (raw.startsWith('0')) {
                        setPhoneInput(raw.slice(0, 10));
                      } else {
                        setPhoneInput(`0${raw.slice(0, 9)}`);
                      }
                      setErrorFa('');
                    }}
                    placeholder="79 123 4567"
                    className="w-full min-w-0 flex-1 bg-transparent pl-3.5 text-[19px] font-black font-mono-tabular tracking-[0.06em] text-left text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#9EA9A1] dark:placeholder:text-[#505A53] focus:outline-none"
                  />
                </div>

                {/* Quiet Unboxed Operator Line */}
                <div className="flex items-center justify-center flex-wrap gap-x-2 gap-y-1 pt-0.5 text-[12.5px] text-[#505A53] dark:text-[#9EA9A1]">
                  {AFGHAN_OPERATORS_LIST.map((op, index) => {
                    const isCurrent = operator.id === op.id;
                    return (
                      <React.Fragment key={op.id}>
                        {index > 0 && <span aria-hidden="true">·</span>}
                        <span
                          className={
                            isCurrent
                              ? 'font-extrabold text-[#215928] dark:text-[#A8E66B]'
                              : 'font-medium'
                          }
                        >
                          {op.nameFa}
                        </span>
                      </React.Fragment>
                    );
                  })}
                </div>

                {errorFa && (
                  <p
                    role="alert"
                    className="text-[13px] text-[#B91C1C] dark:text-[#F87171] font-bold text-center pt-1"
                  >
                    {errorFa}
                  </p>
                )}
              </div>

              <button
                type="submit"
                className="w-full h-[54px] rounded-full pbank-btn-primary font-extrabold text-[15.5px] flex items-center justify-center gap-2"
              >
                <span>دریافت کد تأیید</span>
                <ArrowLeft className="w-4.5 h-4.5" />
              </button>
            </form>

            {/* Clean Flush Native Numeric Keypad (No Heavy Box Borders) */}
            <div className="pt-2">
              <div
                className="grid grid-cols-3 gap-1.5"
                dir="ltr"
                aria-label="صفحه‌کلید شماره"
              >
                {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((d) => (
                  <button
                    key={d}
                    type="button"
                    onClick={() => handleKeypadDigit(d)}
                    className="h-12 rounded-2xl hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:bg-[#DCE0DA] dark:active:bg-[#272F2A] text-[20px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-all"
                  >
                    {d}
                  </button>
                ))}
                <div />
                <button
                  type="button"
                  onClick={() => handleKeypadDigit('0')}
                  className="h-12 rounded-2xl hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:bg-[#DCE0DA] dark:active:bg-[#272F2A] text-[20px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-all"
                >
                  0
                </button>
                <button
                  type="button"
                  onClick={handleKeypadBackspace}
                  aria-label="پاک کردن"
                  className="h-12 rounded-2xl hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:bg-[#DCE0DA] dark:active:bg-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-all"
                >
                  <Delete className="w-5 h-5" />
                </button>
              </div>
            </div>

            {/* Thumb-Zone Number Confirmation Bottom Sheet */}
            {showConfirmPhoneModal && (
              <div
                role="dialog"
                aria-modal="true"
                aria-label="تأیید شماره موبایل"
                onClick={() => setShowConfirmPhoneModal(false)}
                className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[6px] flex items-end justify-center p-0 sm:p-4"
              >
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="w-full max-w-[420px] rounded-t-[28px] sm:rounded-[28px] bg-white dark:bg-[#141816] px-5 pt-3.5 pb-safe-bottom border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] shadow-2xl space-y-4 text-right"
                >
                  <div className="w-10 h-1 rounded-full bg-[#111512]/15 dark:bg-white/20 mx-auto" />
                  <div className="space-y-1">
                    <div className="text-[13.5px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                      آیا این شماره موبایل درست است؟
                    </div>
                    <div
                      className="text-2xl font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] tracking-wider text-left"
                      dir="ltr"
                    >
                      +93 {subscriberDisplay}
                    </div>
                  </div>
                  <div className="flex items-center justify-between gap-2.5 pt-1">
                    <button
                      type="button"
                      onClick={() => {
                        triggerHaptic('medium');
                        proceedToOtp();
                      }}
                      className="flex-1 h-[52px] rounded-full pbank-btn-primary text-[14.5px] font-extrabold"
                    >
                      بله، ارسال کد تأیید
                    </button>
                    <button
                      type="button"
                      onClick={() => setShowConfirmPhoneModal(false)}
                      className="h-[52px] px-5 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2] text-[14px] font-extrabold active:scale-95 transition-transform"
                    >
                      ویرایش شماره
                    </button>
                  </div>
                </div>
              </div>
            )}
          </div>
        )}

        {/* =====================================================================
            STEP 3: SINGLE-ELEVATION 5-DIGIT OTP VERIFICATION
           ===================================================================== */}
        {step === 'otp' && (
          <div className="flex-1 flex flex-col justify-between pt-4 relative z-10">
            <form onSubmit={handleOtpSubmit} className="space-y-6">
              <div className="text-center space-y-1.5">
                <h1 className="text-[24px] font-black tracking-tight text-[#111512] dark:text-[#F3F5F2]">
                  کد تأیید را وارد کنید
                </h1>
                <p className="text-[14.5px] text-[#505A53] dark:text-[#9EA9A1]">
                  کد ۵ رقمی به شماره{' '}
                  <span
                    className="font-mono-tabular font-extrabold text-[#111512] dark:text-[#F3F5F2]"
                    dir="ltr"
                  >
                    +93 {subscriberDisplay}
                  </span>{' '}
                  ارسال شد.
                </p>
              </div>

              <div className="space-y-3">
                <div
                  onClick={() => otpInputRef.current?.focus()}
                  className="grid grid-cols-5 gap-2.5 max-w-[290px] mx-auto cursor-text"
                  dir="ltr"
                >
                  {[0, 1, 2, 3, 4].map((idx) => {
                    const cleanDigits = toEnglishDigits(otpInput).replace(
                      /\D/g,
                      ''
                    );
                    const char = cleanDigits[idx] || '';
                    const isFocused =
                      cleanDigits.length === idx ||
                      (cleanDigits.length === 5 && idx === 4);
                    return (
                      <div
                        key={idx}
                        className={`h-14 rounded-2xl flex items-center justify-center text-[22px] font-black font-mono-tabular border-[1.5px] transition-colors ${
                          char
                            ? 'bg-white dark:bg-[#141816] border-[#215928] dark:border-[#A8E66B] text-[#111512] dark:text-[#F3F5F2]'
                            : isFocused
                              ? 'bg-white dark:bg-[#141816] border-[#215928]/60 dark:border-[#A8E66B]/60 text-[#111512] dark:text-[#F3F5F2]'
                              : 'bg-white dark:bg-[#141816] border-[#DCE0DA] dark:border-[#272F2A] text-[#66716A]'
                        }`}
                      >
                        {char ? toPersianDigits(char) : ''}
                      </div>
                    );
                  })}
                </div>

                <input
                  ref={otpInputRef}
                  id="onboard-otp"
                  type="tel"
                  dir="ltr"
                  value={toPersianDigits(otpInput)}
                  onChange={(e) => {
                    setOtpInput(
                      toEnglishDigits(e.target.value)
                        .replace(/\D/g, '')
                        .slice(0, 5)
                    );
                    setErrorFa('');
                  }}
                  aria-label="کد ۵ رقمی"
                  className="sr-only"
                />

                <div className="text-center">
                  {otpResendSeconds > 0 ? (
                    <span className="text-[13px] font-bold text-[#505A53] dark:text-[#9EA9A1] font-mono-tabular">
                      ارسال دوباره کد تا {toPersianDigits(otpResendSeconds)} ثانیه دیگر
                    </span>
                  ) : (
                    <button
                      type="button"
                      onClick={() => {
                        triggerHaptic('light');
                        setOtpResendSeconds(60);
                        setOtpResentNotice(true);
                        setTimeout(() => setOtpResentNotice(false), 2400);
                      }}
                      className="text-[13.5px] font-extrabold text-[#215928] dark:text-[#A8E66B] hover:underline"
                    >
                      ارسال دوباره کد تأیید
                    </button>
                  )}
                  {otpResentNotice && (
                    <div className="text-[12.5px] font-bold text-[#215928] dark:text-[#A8E66B] mt-1">
                      کد تأیید جدید ارسال شد ✓
                    </div>
                  )}
                </div>

                {errorFa && (
                  <p
                    role="alert"
                    className="text-[13px] text-[#B91C1C] dark:text-[#F87171] font-bold text-center"
                  >
                    {errorFa}
                  </p>
                )}
              </div>

              <button
                type="submit"
                className="w-full h-[54px] rounded-full pbank-btn-primary font-extrabold text-[15.5px] flex items-center justify-center gap-2"
              >
                <span>تأیید و ورود</span>
                <ArrowLeft className="w-4.5 h-4.5" />
              </button>
            </form>

            {/* Clean Flush Native Numeric Keypad */}
            <div className="pt-2">
              <div className="grid grid-cols-3 gap-1.5" dir="ltr">
                {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((d) => (
                  <button
                    key={d}
                    type="button"
                    onClick={() => handleKeypadDigit(d)}
                    className="h-12 rounded-2xl hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:bg-[#DCE0DA] dark:active:bg-[#272F2A] text-[20px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-all"
                  >
                    {d}
                  </button>
                ))}
                <div />
                <button
                  type="button"
                  onClick={() => handleKeypadDigit('0')}
                  className="h-12 rounded-2xl hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:bg-[#DCE0DA] dark:active:bg-[#272F2A] text-[20px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-all"
                >
                  0
                </button>
                <button
                  type="button"
                  onClick={handleKeypadBackspace}
                  aria-label="پاک کردن"
                  className="h-12 rounded-2xl hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:bg-[#DCE0DA] dark:active:bg-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-all"
                >
                  <Delete className="w-5 h-5" />
                </button>
              </div>
            </div>
          </div>
        )}

        {/* =====================================================================
            STEP 4: GALLERY-ONLY PROFILE PHOTO + DEFAULT HANDLE (`user1243`)
           ===================================================================== */}
        {step === 'profile_photo' && (
          <>
            <div className="my-auto text-center space-y-6 relative z-10">
              <div className="flex flex-col items-center gap-4">
                <div className="relative">
                  <button
                    type="button"
                    onClick={() => fileInputRef.current?.click()}
                    aria-label="انتخاب عکس از گالری"
                    className="rounded-full p-1 bg-[#DCE0DA] dark:bg-[#272F2A] focus:outline-none active:scale-95 transition-transform"
                  >
                    <UserAvatarRender
                      customAvatarUrl={customAvatarUrl}
                      fallbackName={defaultUserHandle}
                      sizeClass="w-26 h-26"
                    />
                  </button>
                  <button
                    type="button"
                    onClick={() => fileInputRef.current?.click()}
                    aria-label="آپلود عکس از گالری"
                    className="absolute bottom-0 left-0 w-9 h-9 rounded-full bg-[#A3E063] text-[#0E2412] flex items-center justify-center border-2 border-[#F4F5F3] dark:border-[#0B0D0C] active:scale-95 transition-transform"
                  >
                    <Camera className="w-4 h-4" />
                  </button>
                </div>

                <input
                  ref={fileInputRef}
                  type="file"
                  accept="image/*"
                  onChange={handleAvatarUpload}
                  className="hidden"
                />

                <div className="space-y-1">
                  <div
                    className="text-[22px] font-black font-mono-tabular tracking-tight text-[#111512] dark:text-[#F3F5F2]"
                    dir="ltr"
                  >
                    {defaultUserHandle}
                  </div>
                  <div className="flex items-center justify-center gap-2 text-[13px] text-[#505A53] dark:text-[#9EA9A1]">
                    <span>شناسه پیش‌فرض</span>
                    <span aria-hidden="true">·</span>
                    <span>تغییر خودکار نام پس از احراز هویت</span>
                  </div>
                </div>

                <div className="flex items-center justify-center gap-2 pt-1">
                  <button
                    type="button"
                    onClick={() => fileInputRef.current?.click()}
                    className="h-11 px-4 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#215928] dark:text-[#A8E66B] text-[13.5px] font-extrabold active:scale-95 transition-transform"
                  >
                    {customAvatarUrl
                      ? 'تغییر عکس از گالری'
                      : 'انتخاب عکس از گالری'}
                  </button>

                  {customAvatarUrl && (
                    <button
                      type="button"
                      onClick={() => setCustomAvatarUrl(null)}
                      aria-label="حذف عکس"
                      className="h-11 w-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#B91C1C] dark:text-[#F87171] flex items-center justify-center active:scale-95 transition-transform"
                    >
                      <Trash2 className="w-4.5 h-4.5" />
                    </button>
                  )}
                </div>
              </div>

              <p className="text-[13.5px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed max-w-[280px] mx-auto">
                تا زمان تأیید هویت با تذکره الکترونیکی، دریافت پول و تنظیم عکس پروفایل فعال است.
              </p>
            </div>

            <div className="relative z-10">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('success');
                  finishLogin();
                }}
                className="w-full h-[56px] rounded-full pbank-btn-primary font-extrabold text-[16px]"
              >
                ورود به پی‌بانک
              </button>
            </div>
          </>
        )}
      </div>
    </div>
  );
};
