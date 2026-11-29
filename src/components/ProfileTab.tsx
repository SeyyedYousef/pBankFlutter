import React, { useEffect, useRef, useState } from 'react';
import {
  ArrowLeft,
  ArrowRight,
  AtSign,
  Bell,
  Cake,
  Camera,
  Check,
  ChevronLeft,
  Copy,
  CreditCard,
  Delete,
  Eye,
  EyeOff,
  FileText,
  Globe,
  Hand,
  HelpCircle,
  KeyRound,
  Landmark,
  Laptop,
  Lock,
  LogOut,
  Mail,
  MessageCircle,
  Moon,
  Palette,
  Phone,
  Plus,
  QrCode,
  ScanFace,
  Share2,
  ShieldCheck,
  Smartphone,
  Sparkles,
  Sun,
  Trash2,
  Upload,
  User,
  Volume2,
  VolumeX,
  X,
} from 'lucide-react';
import { toPersianDigits } from '../utils/pbankLogic';
import { WhiteCardSection } from './WhiteCardSection';
import { triggerHaptic } from '../utils/haptics';
import {
  TelegramVerifiedBadgeSvg,
  UserAvatarRender,
} from './BespokeIcons';
import type { RegisteredUser } from './OnboardingFlow';
import {
  INITIAL_PREMIUM_STATE,
  PBANK_PREMIUM_CAPABILITIES,
  type PremiumState,
} from '../utils/premiumUtils';

interface ProfileTabProps {
  user: RegisteredUser;
  onUpdateUser: (updated: Partial<RegisteredUser>) => void;
  isDark: boolean;
  themeMode?: 'light' | 'dark' | 'amoled';
  onChangeThemeMode?: (mode: 'light' | 'dark' | 'amoled') => void;
  onToggleTheme: () => void;
  onLogoutToOnboarding: () => void;
  onOpenQr?: () => void;
  onOpenSupport?: () => void;
  onOpenKycFlow?: () => void;
  onSubViewChange?: (isSubView: boolean) => void;
  hideBalance?: boolean;
  onToggleHideBalance?: () => void;
  premiumState?: PremiumState;
  onOpenPremiumSheet?: () => void;
}

type PBankAppIconVariant =
  | 'classic_purple'
  | 'obsidian_purple'
  | 'crystal_purple'
  | 'royal_gold';

type PBankSoundVariant = 'pbank_coin' | 'crystal_bell' | 'modern_tap' | 'silent';
type PBankVibrationPattern = 'standard' | 'short' | 'double' | 'off';
type NotificationCategory = 'deposit' | 'withdraw' | 'security';

interface PBankNotificationRecord {
  id: string;
  category: NotificationCategory;
  title: string;
  body: string;
  amountFa?: string;
  isPositive?: boolean;
  counterparty?: string;
  refCode?: string;
  tagFa: string;
  timeFa: string;
  dateGroup: 'امروز' | 'دیروز' | 'این هفته';
  isRead: boolean;
}

type ProfileSubView =
  | 'main'
  | 'account'
  | 'username_edit'
  | 'cards'
  | 'security'
  | 'sec_2fa'
  | 'sec_passcode'
  | 'sec_passkeys'
  | 'sec_email'
  | 'sec_blocked'
  | 'priv_detail'
  | 'priv_exceptions'
  | 'appearance'
  | 'notifications'
  | 'notif_history'
  | 'devices'
  | 'language'
  | 'kyc'
  | 'premium'
  | 'support'
  | 'support_chat'
  | 'faq';

type PrivacyRuleValue = 'همه' | 'مخاطبین من' | 'هیچ‌کس';
type PrivacyFieldKey = 'phone' | 'lastSeen' | 'avatar' | 'birthdate' | 'bio';

type TwoFactorStage =
  | 'unset' // Matches image_f93983eb.png (تا هنوز ثبت نکرده)
  | 'verify_pw' // Matches image_e1bce01e.png (ثبت کرده - ورود گذرواژه)
  | 'manage' // Matches image_64b82e29.png (ثبت کرده - منوی تغییر / غیرفعال‌سازی / تغییر ایمیل)
  | 'create_pw' // مرحله ۱ ایجاد یا تغییر گذرواژه
  | 'create_hint' // مرحله ۲ راهنمای گذرواژه
  | 'recovery_email' // مرحله ۳ تنظیم یا تغییر ایمیل بازیابی
  | 'verify_email_code' // مرحله ۴ کد تأیید ایمیل بازیابی
  | 'forgot_email_otp' // فراموشی گذرواژه - مرحله ۱ دریافت کد از ایمیل بازیابی
  | 'forgot_reset_pw' // فراموشی گذرواژه - مرحله ۲ تنظیم گذرواژه جدید پس از تأیید هویت
  | 'forgot_no_email' // فراموشی گذرواژه - عدم دسترسی به ایمیل (انتخاب بیومتریک یا بازنشانی ۷ روزه)
  | 'forgot_biometric'; // فراموشی گذرواژه - اسکن بیومتریک و تطبیق تذکره الکترونیکی

type PasscodeStage =
  | 'unset' // Matches image_71217ec9.png (تا هنوز ثبت نکرده)
  | 'create_pin' // وارد کردن پین ۴ رقمی جدید
  | 'confirm_pin' // تکرار پین ۴ رقمی
  | 'manage'; // ثبت کرده - مدیریت، تغییر گذرواژه، خاموش کردن، قفل خودکار

type EmailStage =
  | 'manage' // ثبت کرده - مشاهده ایمیل فعلی و تغییر آن
  | 'enter_email' // تا هنوز ثبت نکرده یا در حال تغییر به ایمیل جدید
  | 'verify_code'; // تأیید کد ۵ رقمی ارسال‌شده به ایمیل

const EXCEPTION_CONTACT_CANDIDATES = [
  { id: 'c1', name: 'احمد ولی قاسمی', phone: '+93 799 241 802' },
  { id: 'c2', name: 'مریم صدیقی', phone: '+93 700 518 394' },
  { id: 'c3', name: 'حاجی نصیر احمد', phone: '+93 786 112 940' },
  { id: 'c4', name: 'فرهاد کریمی', phone: '+93 798 330 715' },
  { id: 'c5', name: 'سارا رحیمی', phone: '+93 774 609 211' },
];

// ============================================================================
// HIGH-CRAFT 3D VECTOR ILLUSTRATIONS MATCHING USER'S REFERENCE SCREENSHOTS
// ============================================================================

/** 1A. Upright 3D Brushed-Brass Padlock & Overlapping Glossy Golden Key (Matches image_e1bce01e.png — 'گذرواژه شما') */
const TwoFactorPadlockIllustrationSvg: React.FC = () => (
  <svg viewBox="0 0 132 132" className="w-28 h-28 mx-auto select-none" fill="none">
    <defs>
      <linearGradient id="p2faShackleOuter" x1="28" y1="12" x2="76" y2="58" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#E2E8F0" />
        <stop offset="45%" stopColor="#94A3B8" />
        <stop offset="100%" stopColor="#475569" />
      </linearGradient>
      <linearGradient id="p2faShackleHighlight" x1="34" y1="16" x2="68" y2="48" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FFFFFF" stopOpacity="0.9" />
        <stop offset="100%" stopColor="#CBD5E1" stopOpacity="0.2" />
      </linearGradient>
      <linearGradient id="p2faBrassBody" x1="20" y1="48" x2="82" y2="108" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FDE047" />
        <stop offset="28%" stopColor="#EAB308" />
        <stop offset="72%" stopColor="#CA8A04" />
        <stop offset="100%" stopColor="#854D0E" />
      </linearGradient>
      <linearGradient id="p2faBrassBevel" x1="22" y1="50" x2="22" y2="104" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FEF9C3" stopOpacity="0.75" />
        <stop offset="100%" stopColor="#FDE047" stopOpacity="0.1" />
      </linearGradient>
      <linearGradient id="p2faGoldKey" x1="64" y1="16" x2="106" y2="114" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FEF08A" />
        <stop offset="35%" stopColor="#FACC15" />
        <stop offset="75%" stopColor="#EAB308" />
        <stop offset="100%" stopColor="#B45309" />
      </linearGradient>
      <linearGradient id="p2faKeyRim" x1="66" y1="20" x2="104" y2="58" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#D97706" />
        <stop offset="100%" stopColor="#78350F" />
      </linearGradient>
      <filter id="p2faKeyShadow" x="54" y="14" width="64" height="108" filterUnits="userSpaceOnUse">
        <feDropShadow dx="-3" dy="5" stdDeviation="3.5" floodColor="#451A03" floodOpacity="0.32" />
      </filter>
    </defs>

    {/* Soft Ground Shadow */}
    <ellipse cx="64" cy="116" rx="40" ry="6" fill="#0F172A" fillOpacity="0.08" />

    {/* 3D Steel Shackle */}
    <path
      d="M35 54V36C35 23.85 44.85 14 57 14C69.15 14 79 23.85 79 36V54"
      stroke="#334155"
      strokeWidth="13.5"
      strokeLinecap="round"
    />
    <path
      d="M35 54V36C35 23.85 44.85 14 57 14C69.15 14 79 23.85 79 36V54"
      stroke="url(#p2faShackleOuter)"
      strokeWidth="10.5"
      strokeLinecap="round"
    />
    <path
      d="M33.5 48V35.5C33.5 22.8 43.8 12.5 56.5 12.5C63.5 12.5 69.8 15.6 74 20.5"
      stroke="url(#p2faShackleHighlight)"
      strokeWidth="3"
      strokeLinecap="round"
    />

    {/* 3D Brushed Brass Padlock Body */}
    <rect
      x="22"
      y="49"
      width="64"
      height="56"
      rx="10"
      fill="url(#p2faBrassBody)"
      stroke="#713F12"
      strokeWidth="2.2"
    />
    {/* Top & Left 3D Specular Bevel */}
    <path
      d="M32 51H76C80.4 51 84 54.6 84 59V60H24V59C24 54.6 27.6 51 32 51Z"
      fill="#FEF9C3"
      fillOpacity="0.38"
    />
    <rect x="24" y="52" width="5" height="50" rx="2.5" fill="url(#p2faBrassBevel)" />

    {/* Horizontal Brass Grooves (Matching image_e1bce01e.png) */}
    {[62, 73, 84, 95].map((y) => (
      <g key={y}>
        <line x1="24" y1={y} x2="84" y2={y} stroke="#78350F" strokeOpacity="0.45" strokeWidth="1.6" />
        <line x1="24" y1={y + 1.6} x2="84" y2={y + 1.6} stroke="#FEF08A" strokeOpacity="0.45" strokeWidth="1.4" />
      </g>
    ))}

    {/* Overlapping 3D Golden Key on Right */}
    <g filter="url(#p2faKeyShadow)">
      {/* 3D Key Shaft & Notched Teeth */}
      <path
        d="M80 56V106L85.5 112L91 106V99H98.5V91H91V85.5H98.5V77.5H91V56"
        fill="url(#p2faGoldKey)"
        stroke="#92400E"
        strokeWidth="2.2"
        strokeLinejoin="round"
      />
      {/* Shaft Center 3D Ridge */}
      <line x1="85.5" y1="58" x2="85.5" y2="107" stroke="#FEF9C3" strokeOpacity="0.7" strokeWidth="2.2" strokeLinecap="round" />

      {/* 3D Key Bow (Circular Head) */}
      <circle cx="85.5" cy="39" r="21" fill="url(#p2faGoldKey)" stroke="#92400E" strokeWidth="2.2" />
      {/* Recessed Inner Ring */}
      <circle cx="85.5" cy="39" r="14.5" stroke="url(#p2faKeyRim)" strokeWidth="1.6" strokeOpacity="0.55" />
      {/* Specular Highlight Arc on Key Bow */}
      <path
        d="M71 31C74 24 81 20.5 88.5 21.5"
        stroke="#FFFFFF"
        strokeOpacity="0.75"
        strokeWidth="2.8"
        strokeLinecap="round"
      />
      {/* Keyhole Cutout at Top of Key Bow */}
      <circle cx="85.5" cy="31.5" r="5.5" fill="#FFFFFF" stroke="#92400E" strokeWidth="2" />
    </g>
  </svg>
);

/** 1B. Tilted 3D Padlock with Key Inserted into Bottom Keyhole (Matches image_f93983eb.png — 'تأیید دو مرحله‌ای' Unset) */
const TwoFactorUnsetPadlockKeySvg: React.FC = () => (
  <svg viewBox="0 0 140 140" className="w-31 h-31 mx-auto select-none" fill="none">
    <defs>
      <linearGradient id="uShackle" x1="28" y1="10" x2="72" y2="52" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#F1F5F9" />
        <stop offset="50%" stopColor="#94A3B8" />
        <stop offset="100%" stopColor="#475569" />
      </linearGradient>
      <linearGradient id="uPadlockBody" x1="22" y1="38" x2="86" y2="96" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FDE047" />
        <stop offset="35%" stopColor="#D4A537" />
        <stop offset="75%" stopColor="#A17419" />
        <stop offset="100%" stopColor="#6B4C0E" />
      </linearGradient>
      <linearGradient id="uKeyGold" x1="46" y1="84" x2="82" y2="132" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FEF08A" />
        <stop offset="45%" stopColor="#FACC15" />
        <stop offset="100%" stopColor="#CA8A04" />
      </linearGradient>
      <filter id="uDropShadow" x="-30%" y="-30%" width="160%" height="160%">
        <feDropShadow dx="0" dy="5" stdDeviation="4" floodColor="#0F172A" floodOpacity="0.14" />
      </filter>
    </defs>

    <g filter="url(#uDropShadow)">
      <g transform="rotate(-42 66 64)">
      {/* 3D Silver Shackle */}
      <path
        d="M36 46V30C36 18.954 44.954 10 56 10C67.046 10 76 18.954 76 30V46"
        stroke="#334155"
        strokeWidth="12.5"
        strokeLinecap="round"
      />
      <path
        d="M36 46V30C36 18.954 44.954 10 56 10C67.046 10 76 18.954 76 30V46"
        stroke="url(#uShackle)"
        strokeWidth="9.5"
        strokeLinecap="round"
      />
      <path
        d="M34.5 40V29.5C34.5 18.2 43.7 9 55 9C61.2 9 66.8 11.7 70.6 16"
        stroke="#FFFFFF"
        strokeOpacity="0.8"
        strokeWidth="2.5"
        strokeLinecap="round"
      />

      {/* Golden Key Inserted into Bottom of Padlock */}
      <path
        d="M51 84V112H59V106H65.5V99.5H59V95H64V89.5H59V84"
        fill="url(#uKeyGold)"
        stroke="#854D0E"
        strokeWidth="2"
        strokeLinejoin="round"
      />
      {/* Key Bow at Bottom */}
      <circle cx="55.5" cy="120" r="16.5" fill="url(#uKeyGold)" stroke="#854D0E" strokeWidth="2.2" />
      <circle cx="55.5" cy="120" r="11" stroke="#A16207" strokeOpacity="0.5" strokeWidth="1.5" />
      <circle cx="55.5" cy="124" r="4.5" fill="#FFFFFF" stroke="#854D0E" strokeWidth="1.8" />

      {/* 3D Ridged Brass Padlock Body */}
      <rect
        x="26"
        y="41"
        width="60"
        height="48"
        rx="9"
        fill="url(#uPadlockBody)"
        stroke="#5C4008"
        strokeWidth="2.2"
      />
      {/* Left Edge Specular Highlight */}
      <rect x="28.5" y="43.5" width="4.5" height="43" rx="2" fill="#FEF9C3" fillOpacity="0.45" />
      {/* Horizontal Ridges */}
      {[52, 62, 72, 81].map((y) => (
        <g key={y}>
          <line x1="28" y1={y} x2="84" y2={y} stroke="#422006" strokeOpacity="0.42" strokeWidth="1.5" />
          <line x1="28" y1={y + 1.5} x2="84" y2={y + 1.5} stroke="#FEF08A" strokeOpacity="0.4" strokeWidth="1.3" />
        </g>
      ))}
      </g>
    </g>
  </svg>
);

/** 1C. 3D Recovery Email Envelope & Golden Key Illustration (For Forgot 2FA & Email Setup) */
const RecoveryEmailKeyIllustrationSvg: React.FC = () => (
  <svg viewBox="0 0 132 124" className="w-28 h-26 mx-auto select-none" fill="none">
    <defs>
      <linearGradient id="envBody3d" x1="14" y1="34" x2="96" y2="104" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#34D399" />
        <stop offset="50%" stopColor="#19B35B" />
        <stop offset="100%" stopColor="#15803D" />
      </linearGradient>
      <linearGradient id="envFlap3d" x1="16" y1="36" x2="92" y2="76" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#16A34A" />
        <stop offset="100%" stopColor="#14532D" />
      </linearGradient>
      <linearGradient id="recKey3d" x1="68" y1="16" x2="112" y2="106" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FEF08A" />
        <stop offset="45%" stopColor="#FACC15" />
        <stop offset="100%" stopColor="#B45309" />
      </linearGradient>
    </defs>

    <ellipse cx="64" cy="112" rx="44" ry="6" fill="#0F172A" fillOpacity="0.08" />

    {/* Envelope Back & Base */}
    <rect x="14" y="36" width="80" height="62" rx="13" fill="url(#envBody3d)" stroke="#14532D" strokeWidth="2.2" />

    {/* Rising White Security Letter Inside */}
    <rect x="23" y="20" width="62" height="54" rx="9" fill="#FFFFFF" stroke="#BBF7D0" strokeWidth="2" />
    <rect x="31" y="29" width="26" height="6" rx="3" fill="#22C55E" fillOpacity="0.25" />
    <line x1="31" y1="43" x2="69" y2="43" stroke="#86EFAC" strokeWidth="3.2" strokeLinecap="round" />
    <line x1="31" y1="52" x2="61" y2="52" stroke="#BBF7D0" strokeWidth="3.2" strokeLinecap="round" />

    {/* 3D Front Envelope Pocket Fold Lines */}
    <path
      d="M16 42L54 71L92 42"
      stroke="#DCFCE7"
      strokeWidth="2.6"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <path
      d="M18 95L44 65M90 95L64 65"
      stroke="#166534"
      strokeOpacity="0.35"
      strokeWidth="2"
      strokeLinecap="round"
    />

    {/* Overlapping 3D Golden Key on Right */}
    <g filter="drop-shadow(-2px 5px 6px rgba(15,23,42,0.22))">
      <path
        d="M88 54V98L93 103.5L98 98V91H104.5V84H98V78.5H104.5V71.5H98V54"
        fill="url(#recKey3d)"
        stroke="#92400E"
        strokeWidth="2"
        strokeLinejoin="round"
      />
      <circle cx="93" cy="38" r="18" fill="url(#recKey3d)" stroke="#92400E" strokeWidth="2.2" />
      <circle cx="93" cy="38" r="12" stroke="#B45309" strokeOpacity="0.45" strokeWidth="1.4" />
      <circle cx="93" cy="32" r="4.8" fill="#FFFFFF" stroke="#92400E" strokeWidth="1.8" />
    </g>
  </svg>
);

/** 1D. 3D Email OTP Verification Shield & Code Badge Illustration */
const EmailOtpVerificationIllustrationSvg: React.FC = () => (
  <svg viewBox="0 0 132 124" className="w-28 h-26 mx-auto select-none" fill="none">
    <defs>
      <linearGradient id="otpShieldGrad" x1="34" y1="16" x2="98" y2="104" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#4ADE80" />
        <stop offset="50%" stopColor="#19B35B" />
        <stop offset="100%" stopColor="#15803D" />
      </linearGradient>
      <linearGradient id="otpBadgeGrad" x1="22" y1="68" x2="110" y2="104" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FEF08A" />
        <stop offset="100%" stopColor="#F59E0B" />
      </linearGradient>
    </defs>

    <ellipse cx="66" cy="114" rx="40" ry="5.5" fill="#0F172A" fillOpacity="0.08" />

    {/* 3D Emerald Security Shield */}
    <path
      d="M66 14L102 28V56C102 80.5 86.4 99.8 66 107C45.6 99.8 30 80.5 30 56V28L66 14Z"
      fill="url(#otpShieldGrad)"
      stroke="#14532D"
      strokeWidth="2.2"
      strokeLinejoin="round"
    />
    {/* Shield Inner Specular Bevel */}
    <path
      d="M66 20L96 31.8V55.5C96 76.2 82.8 92.6 66 99C49.2 92.6 36 76.2 36 55.5V31.8L66 20Z"
      stroke="#BBF7D0"
      strokeOpacity="0.55"
      strokeWidth="1.8"
    />
    {/* Checkmark Inside Shield */}
    <path
      d="M52 53L61.5 62.5L81 43"
      stroke="#FFFFFF"
      strokeWidth="6"
      strokeLinecap="round"
      strokeLinejoin="round"
    />

    {/* Floating Golden OTP Code Pill at Bottom */}
    <rect
      x="28"
      y="76"
      width="76"
      height="26"
      rx="9"
      fill="url(#otpBadgeGrad)"
      stroke="#92400E"
      strokeWidth="2"
    />
    {[42, 58, 74, 90].map((cx) => (
      <circle key={cx} cx={cx} cy="89" r="3.5" fill="#78350F" />
    ))}
  </svg>
);

/** 2. High-Craft 3D Passcode Vault Safe, Documents & Glossy Yellow Duck Mascot (Matches image_71217ec9.png!) */
const PasscodeVaultIllustrationSvg: React.FC = () => (
  <div className="flex flex-col items-center select-none">
    {/* 4 Crisp Green-Bordered PIN Asterisk Boxes [*][*][*][*] Matching image_71217ec9.png */}
    <div className="flex items-center gap-1.5 mb-2.5" dir="ltr">
      {[1, 2, 3, 4].map((i) => (
        <div
          key={i}
          className="w-8.5 h-9.5 rounded-[9px] border-[2px] border-[#19B35B] bg-white dark:bg-[#141816] flex items-center justify-center shadow-[0_2px_6px_rgba(25,179,91,0.12)]"
        >
          {/* Crisp 6-spoke Asterisk SVG */}
          <svg viewBox="0 0 20 20" className="w-4 h-4 text-[#111827] dark:text-white" fill="none">
            <path
              d="M10 3.5V16.5M4.4 6.75L15.6 13.25M15.6 6.75L4.4 13.25"
              stroke="currentColor"
              strokeWidth="2.4"
              strokeLinecap="round"
            />
          </svg>
        </div>
      ))}
    </div>

    {/* 3D Vault Safe + Cascading Envelopes + Sculpted 3D Yellow Duck Mascot */}
    <svg viewBox="0 0 148 112" className="w-36 h-28" fill="none">
      <defs>
        <linearGradient id="safeCabinetGrad" x1="56" y1="10" x2="128" y2="96" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#64748B" />
          <stop offset="55%" stopColor="#475569" />
          <stop offset="100%" stopColor="#334155" />
        </linearGradient>
        <linearGradient id="safeDoorGrad" x1="106" y1="14" x2="134" y2="92" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#94A3B8" />
          <stop offset="45%" stopColor="#64748B" />
          <stop offset="100%" stopColor="#475569" />
        </linearGradient>
        <linearGradient id="duckBodyGrad" x1="18" y1="24" x2="72" y2="98" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#FEF08A" />
          <stop offset="35%" stopColor="#FACC15" />
          <stop offset="80%" stopColor="#EAB308" />
          <stop offset="100%" stopColor="#CA8A04" />
        </linearGradient>
        <linearGradient id="duckWingGrad" x1="20" y1="62" x2="48" y2="92" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#FDE047" />
          <stop offset="100%" stopColor="#D97706" />
        </linearGradient>
        <linearGradient id="duckBeakGrad" x1="46" y1="52" x2="74" y2="70" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#FB923C" />
          <stop offset="55%" stopColor="#EA580C" />
          <stop offset="100%" stopColor="#9A3412" />
        </linearGradient>
      </defs>

      {/* Ground Contact Shadow */}
      <ellipse cx="76" cy="101" rx="56" ry="6.5" fill="#0F172A" fillOpacity="0.09" />

      {/* ============================================================
          RIGHT SIDE: 3D Metallic Bank Vault / Safe with Documents
         ============================================================ */}
      {/* Outer Steel Safe Cabinet */}
      <rect
        x="58"
        y="12"
        width="68"
        height="82"
        rx="9"
        fill="url(#safeCabinetGrad)"
        stroke="#1E293B"
        strokeWidth="2.2"
      />
      {/* Top Bevel Highlight on Safe */}
      <line x1="64" y1="15" x2="120" y2="15" stroke="#CBD5E1" strokeOpacity="0.55" strokeWidth="2" strokeLinecap="round" />

      {/* Inner Vault Chamber */}
      <rect x="65" y="19" width="46" height="68" rx="5" fill="#E2E8F0" stroke="#334155" strokeWidth="1.8" />

      {/* Vault Shelves & Stacked Envelopes/Cards Inside */}
      <line x1="66" y1="42" x2="110" y2="42" stroke="#94A3B8" strokeWidth="2.2" />
      <line x1="66" y1="64" x2="110" y2="64" stroke="#94A3B8" strokeWidth="2.2" />

      {/* Shelf 1 Documents */}
      <rect x="70" y="25" width="32" height="14" rx="2.5" fill="#FFFFFF" stroke="#94A3B8" strokeWidth="1.4" />
      <line x1="74" y1="30" x2="92" y2="30" stroke="#BAE6FD" strokeWidth="2.2" strokeLinecap="round" />
      <line x1="74" y1="34" x2="86" y2="34" stroke="#CBD5E1" strokeWidth="2" strokeLinecap="round" />

      {/* Shelf 2 Documents */}
      <rect x="69" y="46" width="34" height="15" rx="2.5" fill="#F8FAFC" stroke="#94A3B8" strokeWidth="1.4" />
      <line x1="73" y1="51" x2="95" y2="51" stroke="#93C5FD" strokeWidth="2.2" strokeLinecap="round" />
      <line x1="73" y1="56" x2="88" y2="56" stroke="#CBD5E1" strokeWidth="2" strokeLinecap="round" />

      {/* Open Heavy Steel Vault Door on Right */}
      <path
        d="M107 17L129 14C131.2 13.7 133 15.4 133 17.6V88.4C133 90.6 131.2 92.3 129 92L107 89V17Z"
        fill="url(#safeDoorGrad)"
        stroke="#1E293B"
        strokeWidth="2.2"
        strokeLinejoin="round"
      />
      {/* Locking Bolts on Vault Door Edge */}
      <rect x="103" y="27" width="4" height="6" rx="1.5" fill="#CBD5E1" stroke="#1E293B" strokeWidth="1.2" />
      <rect x="103" y="50" width="4" height="6" rx="1.5" fill="#CBD5E1" stroke="#1E293B" strokeWidth="1.2" />
      <rect x="103" y="73" width="4" height="6" rx="1.5" fill="#CBD5E1" stroke="#1E293B" strokeWidth="1.2" />
      {/* Vault Door Wheel / Lock Dial */}
      <circle cx="119" cy="36" r="5.5" fill="#E2E8F0" stroke="#1E293B" strokeWidth="1.8" />
      <circle cx="119" cy="36" r="2" fill="#475569" />
      <circle cx="119" cy="68" r="5.5" fill="#E2E8F0" stroke="#1E293B" strokeWidth="1.8" />
      <circle cx="119" cy="68" r="2" fill="#475569" />

      {/* Spilling White Envelopes & Cards in Front of Vault (Matching image_71217ec9.png) */}
      <g transform="rotate(-8 75 84)">
        <rect x="56" y="74" width="34" height="21" rx="3.5" fill="#FFFFFF" stroke="#64748B" strokeWidth="1.6" />
        <path d="M58 76L73 86L88 76" stroke="#93C5FD" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
      </g>
      <g transform="rotate(6 88 88)">
        <rect x="70" y="79" width="32" height="19" rx="3.5" fill="#F8FAFC" stroke="#64748B" strokeWidth="1.6" />
        <circle cx="80" cy="88.5" r="3.5" fill="#BAE6FD" />
        <line x1="86" y1="86.5" x2="97" y2="86.5" stroke="#94A3B8" strokeWidth="2" strokeLinecap="round" />
        <line x1="86" y1="91" x2="94" y2="91" stroke="#CBD5E1" strokeWidth="1.8" strokeLinecap="round" />
      </g>

      {/* ============================================================
          LEFT SIDE: Sculpted 3D Glossy Yellow Duck Mascot (Matches image_71217ec9.png)
         ============================================================ */}
      {/* Duck Body & Head Silhouette */}
      <path
        d="M44 24C46 19.5 51 18 53 21C55.5 19.5 59 21.5 57.5 25C65.5 29.2 69.5 37.8 68.5 47.5C67.8 54 64.5 59.2 61 62.5C64.5 68 66 76.5 63.5 84.5C60.8 92.8 52.5 96.5 40.5 96.5C27.5 96.5 18.5 91.5 17 81.5C15.8 73.5 19.8 66.2 24.5 62C19.5 57.2 17.2 49.8 18.5 41.5C20.2 30.8 30.5 23.2 44 24Z"
        fill="url(#duckBodyGrad)"
        stroke="#92400E"
        strokeWidth="2.2"
        strokeLinejoin="round"
      />

      {/* Glossy Specular Highlight on Duck Forehead */}
      <path
        d="M25 38C27.5 31 35 27.5 43.5 28"
        stroke="#FFFFFF"
        strokeOpacity="0.8"
        strokeWidth="3.2"
        strokeLinecap="round"
      />

      {/* Sculpted Side Wing */}
      <path
        d="M28 67C22 71 21 81 26.5 86C31.5 90.5 40.5 88.5 44 82.5C46.5 78 44.5 71 39.5 68.5"
        fill="url(#duckWingGrad)"
        stroke="#92400E"
        strokeWidth="2"
        strokeLinecap="round"
      />

      {/* Left & Right Glossy Eyes with Specular Catchlights */}
      <ellipse cx="44.5" cy="48.5" rx="4.2" ry="4.8" fill="#1E1B4B" />
      <circle cx="43.2" cy="46.8" r="1.6" fill="#FFFFFF" />
      <circle cx="45.8" cy="50.2" r="0.8" fill="#FFFFFF" />

      <ellipse cx="61.5" cy="48.5" rx="3.6" ry="4.4" fill="#1E1B4B" />
      <circle cx="60.4" cy="46.8" r="1.4" fill="#FFFFFF" />

      {/* Cute Rosy Cheek */}
      <ellipse cx="36.5" cy="54.5" rx="4.2" ry="2.4" fill="#FB7185" fillOpacity="0.45" />

      {/* 3D Sculpted Orange Beak with Open Smile */}
      <path
        d="M48 54.5C52.5 51.5 62.5 51.8 68.5 55.2C71.5 56.8 71.8 60.2 68.5 61.8C64.5 63.8 59.5 67.5 53.5 66.5C48.2 65.6 45.2 61.5 46.2 57.5C46.5 56.2 47.2 55.1 48 54.5Z"
        fill="url(#duckBeakGrad)"
        stroke="#7C2D12"
        strokeWidth="2"
        strokeLinejoin="round"
      />
      {/* Open Smile Mouth Inside Beak */}
      <path
        d="M51.5 58.8C55.5 60.2 61.5 60 65.5 58.2C64.2 62.5 59.8 64.8 54.8 64.2C52.2 63.8 50.8 61.5 51.5 58.8Z"
        fill="#7C2D12"
      />
      {/* Beak Top Specular Shine */}
      <path
        d="M51 55.2C55 53.8 61 53.8 65 55.2"
        stroke="#FED7AA"
        strokeOpacity="0.75"
        strokeWidth="1.6"
        strokeLinecap="round"
      />
    </svg>
  </div>
);

/** 3. 3D Sculpted Golden Passkey Medallions Illustration (Matches image_9381dd6a.png!) */
const PasskeyCoinsIllustrationSvg: React.FC = () => (
  <svg viewBox="0 0 130 104" className="w-28 h-23 mx-auto select-none" fill="none">
    <defs>
      <linearGradient id="pkBackRim" x1="20" y1="22" x2="68" y2="82" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FACC15" />
        <stop offset="55%" stopColor="#CA8A04" />
        <stop offset="100%" stopColor="#713F12" />
      </linearGradient>
      <linearGradient id="pkFrontFace" x1="44" y1="12" x2="102" y2="86" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#FEF08A" />
        <stop offset="38%" stopColor="#FACC15" />
        <stop offset="78%" stopColor="#EAB308" />
        <stop offset="100%" stopColor="#A16207" />
      </linearGradient>
      <linearGradient id="pkFrontEdge" x1="42" y1="20" x2="98" y2="90" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#CA8A04" />
        <stop offset="100%" stopColor="#713F12" />
      </linearGradient>
    </defs>

    <ellipse cx="64" cy="94" rx="38" ry="5.5" fill="#0F172A" fillOpacity="0.09" />

    {/* Back 3D Golden Medallion */}
    <g transform="rotate(-18 46 52)">
      <ellipse cx="43" cy="54" rx="20" ry="25" fill="#78350F" />
      <ellipse cx="46" cy="51" rx="20" ry="25" fill="url(#pkBackRim)" stroke="#713F12" strokeWidth="2" />
      <ellipse cx="46" cy="51" rx="13" ry="17" stroke="#FEF08A" strokeOpacity="0.4" strokeWidth="1.5" />
      <ellipse cx="44" cy="51" rx="5.5" ry="7.5" fill="#78350F" />
    </g>

    {/* Front 3D Golden Medallion (Matches image_9381dd6a.png) */}
    <g filter="drop-shadow(-4px 5px 7px rgba(15,23,42,0.22))" transform="rotate(-24 74 48)">
      {/* 3D Extruded Coin Rim */}
      <ellipse cx="70" cy="51" rx="25" ry="32" fill="url(#pkFrontEdge)" stroke="#713F12" strokeWidth="2.2" />
      {/* Front Glossy Gold Face */}
      <ellipse cx="75" cy="47" rx="24" ry="31" fill="url(#pkFrontFace)" stroke="#854D0E" strokeWidth="2.2" />
      {/* Specular Highlight Arc */}
      <path
        d="M57 32C61 21 71 16.5 81 19.5"
        stroke="#FFFFFF"
        strokeOpacity="0.8"
        strokeWidth="3"
        strokeLinecap="round"
      />
      {/* Recessed Inner Gold Ring */}
      <ellipse cx="75" cy="47" rx="16.5" ry="22" stroke="#A16207" strokeOpacity="0.55" strokeWidth="1.8" />
      {/* Center 3D Cutout Keyhole / Eye */}
      <ellipse cx="74" cy="47" rx="7.5" ry="10.5" fill="#854D0E" />
      <ellipse cx="76" cy="47" rx="6" ry="9" fill="#FFFFFF" stroke="#854D0E" strokeWidth="1.8" />
    </g>
  </svg>
);

/** 4. Bespoke Architectural PBank Platinum + Pistachio App Launcher Icons (4 Refined Variants) */
const PBankLauncherIconSvg: React.FC<{
  variant: PBankAppIconVariant;
  className?: string;
}> = ({ variant, className = 'w-14 h-14' }) => {
  if (variant === 'obsidian_purple') {
    return (
      <svg viewBox="0 0 64 64" className={`${className} select-none`} fill="none">
        <defs>
          <linearGradient id="icoObsBg" x1="6" y1="4" x2="58" y2="60" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#1C221F" />
            <stop offset="50%" stopColor="#0E1210" />
            <stop offset="100%" stopColor="#070908" />
          </linearGradient>
          <linearGradient id="icoObsP" x1="18" y1="14" x2="46" y2="50" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#E6F8D5" />
            <stop offset="50%" stopColor="#A8E66B" />
            <stop offset="100%" stopColor="#5C9A34" />
          </linearGradient>
        </defs>
        <rect x="3" y="4.5" width="58" height="57" rx="16.5" fill="#050706" />
        <rect x="3" y="3" width="58" height="57" rx="16.5" fill="url(#icoObsBg)" stroke="#A8E66B" strokeOpacity="0.45" strokeWidth="1.5" />
        <path d="M14 7.5C22 5.5 42 5.5 50 7.5" stroke="#E6F8D5" strokeOpacity="0.35" strokeWidth="1.4" strokeLinecap="round" />
        <path
          d="M22.5 46V16.5H35.2C41.5 16.5 45.8 20.3 45.8 25.9C45.8 31.5 41.5 35.3 35.2 35.3H29.2V46H22.5ZM29.2 29.5H34.5C37.5 29.5 39.2 28 39.2 25.9C39.2 23.8 37.5 22.3 34.5 22.3H29.2V29.5Z"
          fill="url(#icoObsP)"
        />
        <circle cx="43.5" cy="43.5" r="3.8" fill="#A8E66B" stroke="#0B0D0C" strokeWidth="1.5" />
      </svg>
    );
  }

  if (variant === 'crystal_purple') {
    return (
      <svg viewBox="0 0 64 64" className={`${className} select-none`} fill="none">
        <defs>
          <linearGradient id="icoCrysBg" x1="4" y1="4" x2="60" y2="60" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#FFFFFF" />
            <stop offset="55%" stopColor="#F2F4F1" />
            <stop offset="100%" stopColor="#DFE4DD" />
          </linearGradient>
          <linearGradient id="icoCrysP" x1="18" y1="14" x2="46" y2="50" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#1E2822" />
            <stop offset="100%" stopColor="#0E1410" />
          </linearGradient>
        </defs>
        <rect x="3" y="4.5" width="58" height="57" rx="16.5" fill="#C7CFC5" fillOpacity="0.6" />
        <rect x="3" y="3" width="58" height="57" rx="16.5" fill="url(#icoCrysBg)" stroke="#CBD2C9" strokeWidth="1.5" />
        <path
          d="M22.5 46V16.5H35.2C41.5 16.5 45.8 20.3 45.8 25.9C45.8 31.5 41.5 35.3 35.2 35.3H29.2V46H22.5ZM29.2 29.5H34.5C37.5 29.5 39.2 28 39.2 25.9C39.2 23.8 37.5 22.3 34.5 22.3H29.2V29.5Z"
          fill="url(#icoCrysP)"
        />
        <circle cx="43.5" cy="43.5" r="3.8" fill="#A3E063" stroke="#FFFFFF" strokeWidth="1.4" />
      </svg>
    );
  }

  if (variant === 'royal_gold') {
    return (
      <svg viewBox="0 0 64 64" className={`${className} select-none`} fill="none">
        <defs>
          <linearGradient id="icoRoyBg" x1="4" y1="4" x2="60" y2="60" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#262A27" />
            <stop offset="52%" stopColor="#151916" />
            <stop offset="100%" stopColor="#0A0D0B" />
          </linearGradient>
          <linearGradient id="icoRoyGold" x1="16" y1="14" x2="48" y2="50" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#FEF3C7" />
            <stop offset="45%" stopColor="#EAB308" />
            <stop offset="100%" stopColor="#A16207" />
          </linearGradient>
        </defs>
        <rect x="3" y="4.5" width="58" height="57" rx="16.5" fill="#080A09" />
        <rect x="3" y="3" width="58" height="57" rx="16.5" fill="url(#icoRoyBg)" stroke="url(#icoRoyGold)" strokeWidth="1.7" />
        <path
          d="M22.5 46V16.5H35.2C41.5 16.5 45.8 20.3 45.8 25.9C45.8 31.5 41.5 35.3 35.2 35.3H29.2V46H22.5ZM29.2 29.5H34.5C37.5 29.5 39.2 28 39.2 25.9C39.2 23.8 37.5 22.3 34.5 22.3H29.2V29.5Z"
          fill="url(#icoRoyGold)"
        />
        <circle cx="44" cy="43.5" r="3.5" fill="#A8E66B" />
      </svg>
    );
  }

  // Default: 'classic_purple' (Signature PBank Brushed Platinum + Pistachio)
  return (
    <svg viewBox="0 0 64 64" className={`${className} select-none`} fill="none">
      <defs>
        <linearGradient id="icoClsBg" x1="4" y1="4" x2="60" y2="60" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#262D28" />
          <stop offset="50%" stopColor="#161C18" />
          <stop offset="100%" stopColor="#0D110F" />
        </linearGradient>
      </defs>
      <rect x="3" y="4.5" width="58" height="57" rx="16.5" fill="#0B0D0C" />
      <rect x="3" y="3" width="58" height="57" rx="16.5" fill="url(#icoClsBg)" stroke="#DCE0DA" strokeOpacity="0.35" strokeWidth="1.5" />
      <path d="M14 7.5C22 5.5 42 5.5 50 7.5" stroke="#FFFFFF" strokeOpacity="0.35" strokeWidth="1.4" strokeLinecap="round" />
      <path
        d="M22.5 46V16.5H35.2C41.5 16.5 45.8 20.3 45.8 25.9C45.8 31.5 41.5 35.3 35.2 35.3H29.2V46H22.5ZM29.2 29.5H34.5C37.5 29.5 39.2 28 39.2 25.9C39.2 23.8 37.5 22.3 34.5 22.3H29.2V29.5Z"
        fill="#F3F5F2"
      />
      <circle cx="44" cy="43.5" r="4" fill="#A3E063" />
    </svg>
  );
};

export const ProfileTab: React.FC<ProfileTabProps> = ({
  user,
  onUpdateUser,
  isDark,
  themeMode = isDark ? 'dark' : 'light',
  onChangeThemeMode,
  onToggleTheme,
  onLogoutToOnboarding,
  onOpenQr,
  onOpenSupport,
  onOpenKycFlow,
  onSubViewChange,
  hideBalance = false,
  onToggleHideBalance,
  premiumState = INITIAL_PREMIUM_STATE,
  onOpenPremiumSheet,
}) => {
  const [subView, setSubView] = useState<ProfileSubView>('main');
  const [copiedIban, setCopiedIban] = useState(false);
  const [copiedCard, setCopiedCard] = useState(false);
  const [copiedUsernameLink, setCopiedUsernameLink] = useState(false);
  const [copiedAccountSummary, setCopiedAccountSummary] = useState(false);
  const [showAvatarPicker, setShowAvatarPicker] = useState(false);
  const [showAccountCertificateSheet, setShowAccountCertificateSheet] = useState(false);
  const [showLogoutConfirmSheet, setShowLogoutConfirmSheet] = useState(false);

  // Automatic e-Tazkira Read-Only Identity Fields:
  // Before e-Tazkira KYC (!user.isKycVerified), display the short default handle (e.g., user1243).
  // Once verified with e-Tazkira, read the official name ('یوسف معتمدی') from the e-Tazkira.
  const firstName = user.isKycVerified
    ? user.firstName || 'یوسف'
    : user.name || 'user1243';
  const lastName = user.isKycVerified ? user.lastName || 'معتمدی' : '';
  const birthDateFa = user.isKycVerified
    ? user.birthDateFa || '۲۴ ثور ۱۳۷۶'
    : 'ثبت‌نشده (نیازمند تذکره)';
  const tazkiraNumber = user.isKycVerified
    ? user.tazkiraNumber || '1400-0402-98124'
    : 'تأیید نشده';
  const ibanNumber = user.iban || 'AF93 0012 0000 4821 9040';
  const kycTier: 1 | 2 | 3 = user.kycTier || (user.isKycVerified ? 2 : 1);
  const kycStatus =
    user.kycStatus ?? (user.isKycVerified ? 'verified' : 'unverified');

  const handleInstantTazkiraVerify = () => {
    triggerHaptic('medium');
    if (onOpenKycFlow) {
      onOpenKycFlow();
      return;
    }
    onUpdateUser({
      name: 'یوسف معتمدی',
      firstName: 'یوسف',
      lastName: 'معتمدی',
      verifiedFullName: 'یوسف معتمدی',
      birthDateFa: '۲۴ ثور ۱۳۷۶',
      tazkiraNumber: '1400-0402-98124',
      isKycVerified: true,
      kycStatus: 'verified',
      kycTier: 2,
    });
  };

  // Authentic, dignified, character-driven default bio (about the user, never robotic)
  const [bioInput, setBioInput] = useState(
    user.bio || 'اعتبارِ کلام، اصالتِ رفتار و آرامشِ مسیر.'
  );
  const [usernameInput, setUsernameInput] = useState(user.username || 'yousef_af');
  const [usernameError, setUsernameError] = useState('');
  const [savedToast, setSavedToast] = useState(false);

  // ============================================================================
  // 1. MULTI-STAGE TWO-STEP VERIFICATION STATE MACHINE (sec_2fa)
  // ============================================================================
  const [twoFactorEnabled, setTwoFactorEnabled] = useState(true);
  const [twoFactorStage, setTwoFactorStage] = useState<TwoFactorStage>('verify_pw');
  const [twoFactorPasswordInput, setTwoFactorPasswordInput] = useState('');
  const [newTwoFactorPw, setNewTwoFactorPw] = useState('');
  const [confirmTwoFactorPw, setConfirmTwoFactorPw] = useState('');
  const [twoFactorError, setTwoFactorError] = useState('');
  const [showTwoFactorPw, setShowTwoFactorPw] = useState(false);
  const [twoFactorHint, setTwoFactorHint] = useState('سال تولد');
  const [draftHint, setDraftHint] = useState('سال تولد');
  const [isChangingExisting2FA, setIsChangingExisting2FA] = useState(false);
  const [isChangingRecoveryOnly, setIsChangingRecoveryOnly] = useState(false);
  const [showDisable2FAModal, setShowDisable2FAModal] = useState(false);
  const [recoveryCodeInput, setRecoveryCodeInput] = useState('');
  const [twoFactorBanner, setTwoFactorBanner] = useState('');
  const [forgotOtpInput, setForgotOtpInput] = useState('');
  const [forgotOtpError, setForgotOtpError] = useState('');
  const [forgotOtpResentNotice, setForgotOtpResentNotice] = useState('');
  const [pendingResetDaysRemaining, setPendingResetDaysRemaining] = useState<number | null>(null);
  const [biometricVerified, setBiometricVerified] = useState(false);

  // ============================================================================
  // 2. MULTI-STAGE PASSCODE LOCK STATE MACHINE (sec_passcode)
  // ============================================================================
  const [pinCodeLock, setPinCodeLock] = useState(false);
  const [passcodeStage, setPasscodeStage] = useState<PasscodeStage>('unset');
  const [pinDigits, setPinDigits] = useState('2580');
  const [draftPin, setDraftPin] = useState('');
  const [confirmPinInput, setConfirmPinInput] = useState('');
  const [pinError, setPinError] = useState('');
  const [autoLockMinutes, setAutoLockMinutes] = useState<'1' | '5' | '60' | 'off'>('5');
  const [biometricUnlock, setBiometricUnlock] = useState(
    user.fingerprintEnabled !== false
  );
  const [passcodeBanner, setPasscodeBanner] = useState('');

  // ============================================================================
  // 3. MULTI-STAGE PASSKEYS STATE MACHINE (sec_passkeys + isPasskeySheetOpen)
  // ============================================================================
  const [isPasskeySheetOpen, setIsPasskeySheetOpen] = useState(false);

  useEffect(() => {
    onSubViewChange?.(
      subView !== 'main' ||
        isPasskeySheetOpen ||
        showAccountCertificateSheet ||
        showLogoutConfirmSheet
    );
  }, [
    subView,
    isPasskeySheetOpen,
    showAccountCertificateSheet,
    showLogoutConfirmSheet,
    onSubViewChange,
  ]);

  useEffect(() => {
    window.scrollTo({ top: 0, behavior: 'instant' });
    document.documentElement.scrollTop = 0;
    document.body.scrollTop = 0;
  }, [subView]);
  const [passkeysList, setPasskeysList] = useState<
    Array<{ id: string; name: string; platform: string; createdAt: string }>
  >([]);

  // ============================================================================
  // 4. MULTI-STAGE LOGIN EMAIL STATE MACHINE (sec_email)
  // ============================================================================
  const [securityEmail, setSecurityEmail] = useState('yousefmotamedi95@gmail.com');
  const [emailStage, setEmailStage] = useState<EmailStage>('manage');
  const [emailInput, setEmailInput] = useState('yousefmotamedi95@gmail.com');
  const [emailOtpInput, setEmailOtpInput] = useState('');
  const [emailError, setEmailError] = useState('');
  const [emailSavedNotice, setEmailSavedNotice] = useState('');

  // ============================================================================
  // 5. BLOCKED USERS STATE MACHINE (sec_blocked)
  // ============================================================================
  const [blockedUsers, setBlockedUsers] = useState<
    Array<{ id: string; name: string; phoneOrId: string }>
  >([
    { id: 'b1', name: 'نادر شاهی', phoneOrId: '+93 700 412 890' },
    { id: 'b2', name: 'رامین کریمی', phoneOrId: '@ramin_kbl' },
  ]);
  const [showBlockUserPicker, setShowBlockUserPicker] = useState(false);
  const [newBlockedInput, setNewBlockedInput] = useState('');

  // ============================================================================
  // 6. DEEP PRIVACY SUB-SCREENS STATE MACHINE (Matches image_702787e1 & image_e3687d2f)
  //    Includes:
  //    - شماره تلفن (whoCanSee + whoCanFind + exceptions)
  //    - آخرین بازدید و آنلاین بودن (whoCanSee + hideReadTime + exceptions)
  //    - عکس‌های پروفایل (whoCanSee + publicPhotoOption + exceptions)
  //    - تاریخ تولد (whoCanSee + showBirthYear + exceptions)
  //    - بیوگرافی (whoCanSee + live bio preview/editor + exceptions)
  // ============================================================================
  const [activePrivacyField, setActivePrivacyField] =
    useState<PrivacyFieldKey>('phone');
  const [activeExceptionMode, setActiveExceptionMode] = useState<
    'always' | 'never'
  >('always');

  const [privacySettings, setPrivacySettings] = useState<{
    phone: {
      whoCanSee: PrivacyRuleValue;
      whoCanFind: 'همه' | 'مخاطبین من';
      alwaysAllowIds: string[];
      neverAllowIds: string[];
    };
    lastSeen: {
      whoCanSee: PrivacyRuleValue;
      hideOnlineStatus: boolean;
      alwaysAllowIds: string[];
      neverAllowIds: string[];
    };
    avatar: {
      whoCanSee: PrivacyRuleValue;
      hasPublicAvatar: boolean;
      publicAvatarId: string;
      alwaysAllowIds: string[];
      neverAllowIds: string[];
    };
    birthdate: {
      whoCanSee: PrivacyRuleValue;
      showBirthYear: boolean;
      alwaysAllowIds: string[];
      neverAllowIds: string[];
    };
    bio: {
      whoCanSee: PrivacyRuleValue;
      alwaysAllowIds: string[];
      neverAllowIds: string[];
    };
  }>({
    phone: {
      whoCanSee: 'هیچ‌کس',
      whoCanFind: 'مخاطبین من',
      alwaysAllowIds: ['c1', 'c2'],
      neverAllowIds: [],
    },
    lastSeen: {
      whoCanSee: 'هیچ‌کس',
      hideOnlineStatus: true,
      alwaysAllowIds: [],
      neverAllowIds: [],
    },
    avatar: {
      whoCanSee: 'همه',
      hasPublicAvatar: false,
      publicAvatarId: 'emerald-shield',
      alwaysAllowIds: [],
      neverAllowIds: [],
    },
    birthdate: {
      whoCanSee: 'همه',
      showBirthYear: false,
      alwaysAllowIds: [],
      neverAllowIds: [],
    },
    bio: {
      whoCanSee: 'همه',
      alwaysAllowIds: [],
      neverAllowIds: [],
    },
  });

  const [showPublicAvatarPicker, setShowPublicAvatarPicker] = useState(false);
  const [exceptionSearchQuery, setExceptionSearchQuery] = useState('');
  const [customExceptionContacts, setCustomExceptionContacts] = useState<
    Array<{ id: string; name: string; phone: string }>
  >([]);
  const [hideBalanceOnStartup, setHideBalanceOnStartup] = useState(false);
  const [screenshotProtection, setScreenshotProtection] = useState(true);
  const [accountSelfDestructMonths, setAccountSelfDestructMonths] = useState<
    '6' | '12' | '18' | '24' | 'never'
  >('12');
  const [showSelfDestructSheet, setShowSelfDestructSheet] = useState(false);

  // ============================================================================
  // 7. ACTIVE DEVICES STATE MACHINE (devices)
  // ============================================================================
  const [activeSessions, setActiveSessions] = useState<
    Array<{
      id: string;
      device: string;
      os: string;
      app: string;
      location: string;
      ip: string;
      lastActive: string;
      shortTime: string;
      allowTransfers: boolean;
      iconBg: string;
    }>
  >([
    {
      id: 's1',
      device: 'iPhone 15 Pro',
      os: 'iOS 18.2',
      app: 'پی‌بانک iOS ۱۰.۴',
      location: 'کابل، افغانستان',
      ip: '103.215.44.18',
      lastActive: 'دیروز ساعت ۱۸:۴۰',
      shortTime: 'دیروز',
      allowTransfers: true,
      iconBg: 'bg-[#3B82F6]',
    },
    {
      id: 's2',
      device: 'iPad Pro 12.9',
      os: 'iPadOS 18.1',
      app: 'پی‌بانک iPadOS ۱۰.۴',
      location: 'هرات، افغانستان',
      ip: '103.215.89.41',
      lastActive: '۳ روز پیش ساعت ۱۱:۱۵',
      shortTime: '۳ روز پیش',
      allowTransfers: false,
      iconBg: 'bg-[#215928]',
    },
  ]);
  const [selectedSessionId, setSelectedSessionId] = useState<string | null>(null);
  const [sessionAutoTerminateMonths, setSessionAutoTerminateMonths] = useState<
    '1w' | '1' | '3' | '6'
  >('6');
  const [showAutoTerminateSheet, setShowAutoTerminateSheet] = useState(false);
  const [showTerminateAllConfirm, setShowTerminateAllConfirm] = useState(false);
  const [newDeviceTransferGuard, setNewDeviceTransferGuard] = useState(true);

  // ============================================================================
  // 8. NOTIFICATIONS & SOUNDS + NOTIFICATION HISTORY ENGINE
  // ============================================================================
  const [txPushAlerts, setTxPushAlerts] = useState(true);
  const [depositAlerts, setDepositAlerts] = useState(true);
  const [withdrawAlerts, setWithdrawAlerts] = useState(true);
  const [weeklySummaryAlerts, setWeeklySummaryAlerts] = useState(true);

  // Lock-Screen Financial Privacy States
  const [showAmountOnLockScreen, setShowAmountOnLockScreen] = useState(true);
  const [showBalanceAfterTxOnLockScreen, setShowBalanceAfterTxOnLockScreen] =
    useState(false);
  const [showSenderNameOnLockScreen, setShowSenderNameOnLockScreen] =
    useState(true);

  // Security Alert States
  const [failedPinAlerts, setFailedPinAlerts] = useState(true);
  const [largeTxAlerts, setLargeTxAlerts] = useState(true);

  // Sound, Vibration & Quiet Hours States
  const [notifSoundVariant, setNotifSoundVariant] =
    useState<PBankSoundVariant>('pbank_coin');
  const [vibrationPattern, setVibrationPattern] =
    useState<PBankVibrationPattern>('standard');
  const [inAppSoundsHaptics, setInAppSoundsHaptics] = useState(true);
  const [quietHoursEnabled, setQuietHoursEnabled] = useState(true);
  const [allowSecurityInQuietHours, setAllowSecurityInQuietHours] =
    useState(true);

  // Notification History State & Filters
  const [notifHistoryFilter, setNotifHistoryFilter] = useState<
    'all' | NotificationCategory
  >('all');
  const [notifSearchQuery, setNotifSearchQuery] = useState('');
  const [notificationHistory, setNotificationHistory] = useState<
    PBankNotificationRecord[]
  >([
    {
      id: 'n1',
      category: 'deposit',
      title: 'موجودی حسابتان افزایش یافت',
      body: 'مریم صدیقی ۱,۵۰۰ افغانی برایتان فرستاد و همین لحظه به حسابتان نشست. موجودی جدید: ۸,۶۵۶ افغانی',
      amountFa: '+۱,۵۰۰ افغانی',
      isPositive: true,
      counterparty: 'مریم صدیقی (@maryam_s)',
      refCode: 'PB-98412054',
      tagFa: 'دریافت فوری',
      timeFa: '۱۴:۳۰',
      dateGroup: 'امروز',
      isRead: false,
    },
    {
      id: 'n2',
      category: 'withdraw',
      title: 'خرید کریدت موبایل روشن',
      body: 'به شماره ۰۷۹۹۱۲۳۴۵۶ مبلغ ۱,۲۰۰ افغانی کریدت ارسال شد. موجودی: ۷,۱۵۶ افغانی',
      amountFa: '-۱,۲۰۰ افغانی',
      isPositive: false,
      counterparty: 'روشن (Roshan)',
      refCode: 'PB-98411809',
      tagFa: 'خرید کریدت',
      timeFa: '۱۴:۲۰',
      dateGroup: 'امروز',
      isRead: false,
    },
    {
      id: 'n3',
      category: 'security',
      title: 'ورود به حساب از دستگاه جدید',
      body: 'حساب پی‌بانک شما روی مک‌بوک (MacBook Air · کابل) باز شد. اگر این ورود توسط شما نبوده، از بخش «دستگاه‌ها» دسترسی آن را قطع کنید.',
      counterparty: 'کابل، افغانستان',
      refCode: 'SEC-44109',
      tagFa: 'امنیت حساب',
      timeFa: '۱۱:۱۲',
      dateGroup: 'امروز',
      isRead: true,
    },
    {
      id: 'n4',
      category: 'deposit',
      title: 'دریافت پول از احمد ولی قاسمی',
      body: '۸۰۰ افغانی با یادداشت «بابت تسویه حساب» به حسابتان اضافه شد. موجودی: ۸,۳۵۶ افغانی',
      amountFa: '+۸۰۰ افغانی',
      isPositive: true,
      counterparty: 'احمد ولی قاسمی',
      refCode: 'PB-98390411',
      tagFa: 'دریافت فوری',
      timeFa: '۱۱:۰۵',
      dateGroup: 'امروز',
      isRead: true,
    },
    {
      id: 'n5',
      category: 'withdraw',
      title: 'ارسال پول به فرهاد کریمی',
      body: '۹۵۰ افغانی بدون کارمزد به حساب پی‌بانک فرهاد کریمی (@farhad_k) فرستاده شد.',
      amountFa: '-۹۵۰ افغانی',
      isPositive: false,
      counterparty: 'فرهاد کریمی',
      refCode: 'PB-98350219',
      tagFa: 'انتقال فوری',
      timeFa: 'دیروز · ۲۱:۱۵',
      dateGroup: 'دیروز',
      isRead: true,
    },
    {
      id: 'n6',
      category: 'withdraw',
      title: 'پرداخت بل برق برشنا',
      body: 'بل برق دوره عقرب (نمبر اشتراک ۴۴۰۱۹۲۸) به مبلغ ۲,۴۵۰ افغانی پرداخت شد و رسید آن در تاریخچه ثبت گردید.',
      amountFa: '-۲,۴۵۰ افغانی',
      isPositive: false,
      counterparty: 'شرکت برشنا (DABS)',
      refCode: 'PB-98310042',
      tagFa: 'پرداخت بل برق',
      timeFa: 'دیروز · ۱۶:۴۰',
      dateGroup: 'دیروز',
      isRead: true,
    },
    {
      id: 'n7',
      category: 'security',
      title: 'تذکره الکترونیکی شما تأیید شد',
      body: 'هویت شما در سطح ۲ پی‌بانک با موفقیت تأیید گردید. اکنون می‌توانید روزانه تا ۵۰۰,۰۰۰ افغانی انتقال دهید.',
      counterparty: 'مرکز امنیت پی‌بانک',
      refCode: 'SEC-39801',
      tagFa: 'امنیت حساب',
      timeFa: '۲۳ عقرب · ۰۹:۳۰',
      dateGroup: 'این هفته',
      isRead: true,
    },
  ]);

  const unreadNotifCount = notificationHistory.filter((n) => !n.isRead).length;

  // Web Audio Synthesizer for Authentic PBank Notification Tones
  const playPBankNotificationTone = (variant: PBankSoundVariant) => {
    if (variant === 'silent') return;
    try {
      const AudioCtx =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext: typeof AudioContext })
          .webkitAudioContext;
      if (!AudioCtx) return;
      const ctx = new AudioCtx();
      const now = ctx.currentTime;

      if (variant === 'pbank_coin') {
        // Signature two-note metallic coin chime (B5 -> E6)
        const osc1 = ctx.createOscillator();
        const gain1 = ctx.createGain();
        osc1.type = 'sine';
        osc1.frequency.setValueAtTime(987.77, now);
        osc1.frequency.setValueAtTime(1318.51, now + 0.085);
        gain1.gain.setValueAtTime(0.16, now);
        gain1.gain.exponentialRampToValueAtTime(0.001, now + 0.42);
        osc1.connect(gain1);
        gain1.connect(ctx.destination);
        osc1.start(now);
        osc1.stop(now + 0.43);
      } else if (variant === 'crystal_bell') {
        // Soft harmonic triad arpeggio
        [783.99, 1046.5, 1567.98].forEach((freq, idx) => {
          const osc = ctx.createOscillator();
          const gain = ctx.createGain();
          osc.type = 'triangle';
          osc.frequency.setValueAtTime(freq, now + idx * 0.055);
          gain.gain.setValueAtTime(0.12, now + idx * 0.055);
          gain.gain.exponentialRampToValueAtTime(0.001, now + idx * 0.055 + 0.35);
          osc.connect(gain);
          gain.connect(ctx.destination);
          osc.start(now + idx * 0.055);
          osc.stop(now + idx * 0.055 + 0.36);
        });
      } else if (variant === 'modern_tap') {
        // Short tactile percussive pop
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(540, now);
        osc.frequency.exponentialRampToValueAtTime(180, now + 0.09);
        gain.gain.setValueAtTime(0.18, now);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.1);
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(now);
        osc.stop(now + 0.11);
      }
    } catch {
      // Ignore audio errors if blocked by browser policy
    }
  };

  // 9. LANGUAGE & REGIONAL FORMAT STATES (زبان و فرمت نمایش)
  const [selectedLang, setSelectedLang] = useState<'fa' | 'ps' | 'en'>('fa');
  const [numeralFormat, setNumeralFormat] = useState<'persian' | 'english'>('persian');
  const [calendarFormat, setCalendarFormat] = useState<'shamsi' | 'gregorian'>('shamsi');
  const [weekStartDay, setWeekStartDay] = useState<'saturday' | 'monday'>('saturday');
  const [spellOutAmounts, setSpellOutAmounts] = useState(true);
  const [autoTranslateMerchants, setAutoTranslateMerchants] = useState(true);
  const [showNumeralSheet, setShowNumeralSheet] = useState(false);
  const [showCalendarSheet, setShowCalendarSheet] = useState(false);
  const [langChangeNotice, setLangChangeNotice] = useState('');

  // 10. CARDS & LIMITS + KYC + PREMIUM + SUPPORT + FAQ STATES
  const [showCardDetails, setShowCardDetails] = useState(false);
  const [cardFrozen, setCardFrozen] = useState(false);
  const [onlinePaymentEnabled, setOnlinePaymentEnabled] = useState(true);
  const [nfcPaymentEnabled, setNfcPaymentEnabled] = useState(true);
  const [onlineDailyLimitStep, setOnlineDailyLimitStep] = useState<50 | 100 | 250 | 500>(250);
  const [showCardPinSheet, setShowCardPinSheet] = useState(false);
  const [newCardPinInput, setNewCardPinInput] = useState('');
  const [cardPinSavedBanner, setCardPinSavedBanner] = useState('');
  const [showBiometricKycSheet, setShowBiometricKycSheet] = useState(false);
  const [biometricScanningStep, setBiometricScanningStep] = useState<'ready' | 'scanning' | 'done'>('ready');
  const [premiumPlanCycle, setPremiumPlanCycle] = useState<'monthly' | 'yearly'>('monthly');
  const [premiumAutoRenew, setPremiumAutoRenew] = useState(true);
  const [newDeviceBiometricGuard, setNewDeviceBiometricGuard] = useState(true);

  // Support & Tickets States
  const [showSupportChatSheet, setShowSupportChatSheet] = useState(false);
  const [supportChatInput, setSupportChatInput] = useState('');
  const [copiedSupportInfo, setCopiedSupportInfo] = useState('');
  const [ticketFollowUpInput, setTicketFollowUpInput] = useState('');
  const [supportMessages, setSupportMessages] = useState<
    Array<{
      id: string;
      sender: 'agent' | 'user';
      text: string;
      timeFa: string;
      attachedTx?: { title: string; amountFa: string; ref: string };
    }>
  >([
    {
      id: 'm1',
      sender: 'agent',
      text: 'سلام یوسف عزیز، به پشتیبانی ۲۴ ساعته پی‌بانک خوش آمدید. من فرشته رحیمی، کارشناس ارشد حساب‌های پی‌بانک هستم؛ چطور می‌توانم کمکتان کنم؟',
      timeFa: '۱۴:۳۲',
    },
  ]);
  const [supportTickets, setSupportTickets] = useState<
    Array<{
      id: string;
      code: string;
      title: string;
      categoryFa: string;
      dateFa: string;
      status: 'answered' | 'pending';
      userText: string;
      bankReply: string;
    }>
  >([
    {
      id: 't1',
      code: 'PB-4092',
      title: 'بررسی سقف انتقال روزانه سطح ۲',
      categoryFa: 'احراز هویت و سقف حساب',
      dateFa: 'دیروز · ۱۶:۲۰',
      status: 'answered',
      userText:
        'سلام، تذکره الکترونیکی من تأیید شده است؛ می‌خواستم مطمئن شوم سقف انتقال روزانه‌ام به ۵۰۰ هزار افغانی افزایش یافته است؟',
      bankReply:
        'با احترام؛ بلی، تذکره الکترونیکی شما در سامانه پی‌بانک ثبت و تأیید گردیده و سقف انتقال روزانه شما هم‌اکنون ۵۰۰,۰۰۰ افغانی فعال است.',
    },
    {
      id: 't2',
      code: 'PB-3984',
      title: 'استعلام رسید پرداخت بل برق برشنا',
      categoryFa: 'پرداخت بل برق',
      dateFa: '۲۴ عقرب · ۱۱:۱۰',
      status: 'answered',
      userText:
        'بل برق دوره عقرب به مبلغ ۲,۴۵۰ افغانی را پرداخت کردم، آیا تسویه با شرکت برشنا انجام شده است؟',
      bankReply:
        'با احترام؛ پرداخت شما با کد پیگیری PB-98310042 به صورت فوری در سامانه شرکت برشنا (DABS) ثبت و تسویه گردیده است.',
    },
  ]);
  const [showNewTicketSheet, setShowNewTicketSheet] = useState(false);
  const [newTicketCategory, setNewTicketCategory] = useState('انتقال پول و حواله داخلی');
  const [newTicketBody, setNewTicketBody] = useState('');
  const [selectedTicketId, setSelectedTicketId] = useState<string | null>(null);

  // FAQ States
  const [faqSearchQuery, setFaqSearchQuery] = useState('');
  const [faqCategoryFilter, setFaqCategoryFilter] = useState<
    'all' | 'transfer' | 'kyc' | 'security'
  >('all');
  const [expandedFaqId, setExpandedFaqId] = useState<string | null>('f1');
  const [faqHelpfulMap, setFaqHelpfulMap] = useState<Record<string, 'yes' | 'no'>>({});

  // Appearance Section States (5 Core Pillars)
  const [autoNightEnabled, setAutoNightEnabled] = useState(true);
  const [autoNightMode, setAutoNightMode] = useState<
    'system' | 'scheduled' | 'battery'
  >('scheduled');
  const [autoNightTarget, setAutoNightTarget] = useState<'dark' | 'amoled'>(
    'dark'
  );
  const [scheduleType, setScheduleType] = useState<'sunset' | 'custom'>(
    'sunset'
  );
  const [nightStartHour, setNightStartHour] = useState<'20:00' | '21:00' | '22:00'>('21:00');
  const [nightEndHour, setNightEndHour] = useState<'06:00' | '07:00'>('06:00');
  const [batteryThreshold, setBatteryThreshold] = useState<'15' | '20' | '30'>(
    '20'
  );
  const [selectedAppIcon, setSelectedAppIcon] =
    useState<PBankAppIconVariant>('classic_purple');
  const [appIconNotice, setAppIconNotice] = useState('');
  const [fontScale, setFontScale] = useState<90 | 100 | 110 | 120>(100);
  const [boldAmounts, setBoldAmounts] = useState(true);
  const [highRefreshRate, setHighRefreshRate] = useState(true);
  const [reducedBlur, setReducedBlur] = useState(false);

  const setActiveTheme = (mode: 'light' | 'dark' | 'amoled') => {
    if (onChangeThemeMode) {
      onChangeThemeMode(mode);
    } else if ((mode === 'light') === isDark) {
      onToggleTheme();
    }
  };

  useEffect(() => {
    const root = document.documentElement;
    const pxMap: Record<90 | 100 | 110 | 120, string> = {
      90: '14.8px',
      100: '16px',
      110: '17px',
      120: '18px',
    };
    root.style.fontSize = pxMap[fontScale];
  }, [fontScale]);

  useEffect(() => {
    const root = document.documentElement;
    if (boldAmounts) {
      root.classList.add('bold-amounts');
    } else {
      root.classList.remove('bold-amounts');
    }
  }, [boldAmounts]);

  useEffect(() => {
    const root = document.documentElement;
    if (reducedBlur) {
      root.classList.add('reduce-blur');
    } else {
      root.classList.remove('reduce-blur');
    }
  }, [reducedBlur]);

  const fileInputRef = useRef<HTMLInputElement | null>(null);

  const formattedPhone = `+93 ${(user.phone || '0799 123 456').replace(/^0/, '')}`;

  const maskEmail = (email: string) => {
    if (!email) return 'تنظیم نشده';
    const [local, domain] = email.split('@');
    if (!local || !domain) return email;
    if (local.length <= 4) return `${local[0]}•••@${domain}`;
    return `${local.slice(0, 2)}••••${local.slice(-2)}@${domain}`;
  };

  const formatPrivacySummary = (field: PrivacyFieldKey) => {
    const cfg = privacySettings[field];
    const base = cfg.whoCanSee;
    const extras: string[] = [];
    if (cfg.alwaysAllowIds.length > 0 && cfg.whoCanSee !== 'همه') {
      extras.push(`+${toPersianDigits(cfg.alwaysAllowIds.length)}`);
    }
    if (cfg.neverAllowIds.length > 0 && cfg.whoCanSee !== 'هیچ‌کس') {
      extras.push(`-${toPersianDigits(cfg.neverAllowIds.length)}`);
    }
    return extras.length > 0 ? `${base} (${extras.join('، ')})` : base;
  };

  const handleCopyIban = () => {
    if (navigator.clipboard) {
      navigator.clipboard.writeText(ibanNumber.replace(/\s+/g, '')).catch(() => {});
    }
    setCopiedIban(true);
    setTimeout(() => setCopiedIban(false), 1800);
  };

  const handleCopyCard = () => {
    if (navigator.clipboard) {
      navigator.clipboard.writeText('5022291048219040').catch(() => {});
    }
    setCopiedCard(true);
    setTimeout(() => setCopiedCard(false), 1800);
  };

  const handleFileUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === 'string') {
        onUpdateUser({ customAvatarUrl: reader.result });
        setShowAvatarPicker(false);
      }
    };
    reader.readAsDataURL(file);
  };

  const handleSaveUsername = () => {
    const cleaned = usernameInput.trim().replace(/^@/, '').toLowerCase();
    if (!/^[a-z0-9_]{5,24}$/.test(cleaned)) {
      setUsernameError('نام کاربری باید حداقل ۵ کاراکتر (a-z، 0-9 یا _) باشد.');
      return;
    }
    setUsernameError('');
    onUpdateUser({ username: cleaned });
    setSubView('account');
  };

  // ============================================================================
  // 1. COMPLETE TWO-STEP VERIFICATION FLOW (sec_2fa)
  //    Supports:
  //    - 'unset' (image_f93983eb.png)
  //    - 'verify_pw' (image_e1bce01e.png — with lower bottom action bar!)
  //    - 'manage' (image_64b82e29.png)
  //    - 'create_pw' -> 'create_hint' -> 'recovery_email' -> 'verify_email_code'
  // ============================================================================
  if (subView === 'sec_2fa') {
    // STAGE A: 'manage' — Active Management Menu (Exact Match to image_64b82e29.png!)
    if (twoFactorStage === 'manage') {
      return (
        <div className="pt-3 space-y-3.5 pb-6 relative">
          {/* Header Matching image_64b82e29.png */}
          <div className="flex items-center justify-between px-1 pb-1">
            <button
              type="button"
              onClick={() => setSubView('security')}
              className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.07] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
              aria-label="بازگشت به حریم خصوصی و امنیت"
            >
              <ArrowRight className="w-5 h-5" />
            </button>
            <h2 className="text-[17px] font-extrabold text-[#111827] dark:text-white">
              تأیید دو مرحله‌ای
            </h2>
            <div className="w-10" />
          </div>

          {twoFactorBanner && (
            <div className="rounded-2xl bg-[#16A34A]/10 border border-[#16A34A]/20 px-4 py-2.5 text-xs font-bold text-[#16A34A] dark:text-[#22C55E] text-center">
              {twoFactorBanner}
            </div>
          )}

          {/* White Card with 3 Rows (Exact Match to image_64b82e29.png) */}
          <div className="bg-white dark:bg-[#141816] rounded-[22px] overflow-hidden border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] divide-y divide-[#ECEEF2] dark:divide-white/[0.06]">
            <button
              type="button"
              onClick={() => {
                setNewTwoFactorPw('');
                setConfirmTwoFactorPw('');
                setDraftHint(twoFactorHint);
                setTwoFactorError('');
                setIsChangingExisting2FA(true);
                setTwoFactorBanner('');
                setTwoFactorStage('create_pw');
              }}
              className="w-full px-5 py-4 text-right text-[15px] font-medium text-[#111827] dark:text-white block hover:bg-black/[0.015] active:bg-black/[0.03] transition-colors"
            >
              تغییر گذرواژه
            </button>

            <button
              type="button"
              onClick={() => setShowDisable2FAModal(true)}
              className="w-full px-5 py-4 text-right text-[15px] font-medium text-[#111827] dark:text-white block hover:bg-black/[0.015] active:bg-black/[0.03] transition-colors"
            >
              غیرفعال کردن گذرواژه
            </button>

            <button
              type="button"
              onClick={() => {
                setEmailInput(securityEmail);
                setRecoveryCodeInput('');
                setTwoFactorError('');
                setIsChangingRecoveryOnly(true);
                setTwoFactorBanner('');
                setTwoFactorStage('recovery_email');
              }}
              className="w-full px-5 py-4 text-right text-[15px] font-medium text-[#111827] dark:text-white block hover:bg-black/[0.015] active:bg-black/[0.03] transition-colors"
            >
              تغییر ایمیل بازیابی
            </button>
          </div>

          {/* Exact Subtitle Below Card (Matches image_64b82e29.png) */}
          <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7] space-y-0.5">
            <p>شما تأیید دو مرحله‌ای را فعال کرده‌اید.</p>
            <p>
              برای ورود به حساب کاربری پی‌بانک خود، به گذرواژه‌ای که در اینجا تنظیم کرده‌اید احتیاج خواهید داشت.
            </p>
          </div>

          {/* Active Security Configuration Summary Card */}
          <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-3">
            <div className="flex items-center justify-between text-[13px]">
              <span className="text-[#6B7280] dark:text-[#8E8E99]">ایمیل بازیابی متصل</span>
              <span className="font-mono-tabular font-semibold text-[#16A34A] dark:text-[#22C55E]" dir="ltr">
                {maskEmail(securityEmail)}
              </span>
            </div>
            <div className="flex items-center justify-between text-[13px] pt-2 border-t border-[#ECEEF2] dark:border-white/[0.06]">
              <span className="text-[#6B7280] dark:text-[#8E8E99]">راهنمای گذرواژه فعلی</span>
              <span className="font-medium text-[#111827] dark:text-white">
                {twoFactorHint || 'بدون راهنما'}
              </span>
            </div>
            <div className="pt-2 border-t border-[#ECEEF2] dark:border-white/[0.06]">
              <button
                type="button"
                onClick={() => {
                  setTwoFactorPasswordInput('');
                  setTwoFactorError('');
                  setTwoFactorBanner('');
                  setTwoFactorStage('verify_pw');
                }}
                className="w-full py-2 rounded-xl bg-[#16A34A]/8 hover:bg-[#16A34A]/14 text-[#16A34A] dark:text-[#22C55E] text-[13px] font-bold transition-colors"
              >
                قفل و مشاهده صفحه ورود گذرواژه
              </button>
            </div>
          </div>

          {/* Disable 2FA Confirmation Thumb-Zone Bottom Sheet (Laws 2 & 7) */}
          {showDisable2FAModal && (
            <div
              role="dialog"
              aria-modal="true"
              aria-label="غیرفعال کردن گذرواژه"
              className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center p-0 sm:p-4"
              onClick={() => setShowDisable2FAModal(false)}
            >
              <div
                onClick={(e) => e.stopPropagation()}
                className="w-full max-w-[420px] rounded-t-[28px] sm:rounded-[28px] bg-white dark:bg-[#181820] px-5 pt-3.5 pb-safe-bottom space-y-4 shadow-2xl border-t sm:border border-black/[0.08] dark:border-white/[0.1]"
              >
                <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20 mx-auto" />
                <h3 className="text-[16px] font-extrabold text-[#111827] dark:text-white">
                  غیرفعال کردن گذرواژه
                </h3>
                <p className="text-[13px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                  آیا مطمئن هستید که می‌خواهید گذرواژه تأیید دو مرحله‌ای خود را غیرفعال کنید؟
                </p>
                <div className="grid grid-cols-2 gap-2.5 pt-1">
                  <button
                    type="button"
                    onClick={() => setShowDisable2FAModal(false)}
                    className="h-12 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-extrabold text-[#111512] dark:text-[#F3F5F2]"
                  >
                    انصراف
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setShowDisable2FAModal(false);
                      setTwoFactorEnabled(false);
                      setTwoFactorPasswordInput('');
                      setTwoFactorBanner('');
                      setTwoFactorStage('unset');
                    }}
                    className="h-12 rounded-2xl bg-[#EF4444] text-white text-xs font-extrabold"
                  >
                    غیرفعال کردن
                  </button>
                </div>
              </div>
            </div>
          )}
        </div>
      );
    }

    // STAGE B: 'unset' — Not Yet Registered (Exact Match to image_f93983eb.png!)
    if (twoFactorStage === 'unset') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-6">
              <button
                type="button"
                onClick={() => setSubView('security')}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت به حریم خصوصی و امنیت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <div className="w-10" />
            </div>

            <div className="mt-14 mb-6">
              <TwoFactorUnsetPadlockKeySvg />
            </div>

            <div className="text-center px-3 space-y-3">
              <h2 className="text-[21px] font-bold text-[#111827] dark:text-white">
                تأیید دو مرحله‌ای
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.75]">
                شما می‌توانید گذرواژه‌ای تنظیم کنید که هنگام ورود به حساب کاربری خود در یک دستگاه جدید، علاوه بر کد تأییدی که از طریق پیام (اس‌ام‌اس) دریافت می‌کنید، از شما خواسته می‌شود.
              </p>
            </div>
          </div>

          <div className="mt-auto pt-12 pb-1">
            <button
              type="button"
              onClick={() => {
                setNewTwoFactorPw('');
                setConfirmTwoFactorPw('');
                setDraftHint('');
                setTwoFactorError('');
                setIsChangingExisting2FA(false);
                setIsChangingRecoveryOnly(false);
                setTwoFactorStage('create_pw');
              }}
              className="w-full h-13 rounded-full bg-[#19B35B] hover:bg-[#16A34A] active:scale-[0.99] text-white font-bold text-[15px] shadow-sm transition-all"
            >
              تنظیم گذرواژه
            </button>
          </div>
        </div>
      );
    }

    // STAGE C: 'create_pw' — Create or Change Password Step
    if (twoFactorStage === 'create_pw') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <button
                type="button"
                onClick={() =>
                  setTwoFactorStage(isChangingExisting2FA ? 'manage' : 'unset')
                }
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <div className="w-10" />
            </div>

            <div className="mt-2 mb-5">
              <TwoFactorPadlockIllustrationSvg />
            </div>

            <div className="text-center px-3 space-y-2 mb-6">
              <h2 className="text-[20px] font-bold text-[#111827] dark:text-white">
                {isChangingExisting2FA ? 'گذرواژه جدید' : 'انتخاب گذرواژه'}
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                یک گذرواژه امن برای محافظت از حساب پی‌بانک خود وارد کرده و آن را تکرار کنید.
              </p>
            </div>

            <div className="space-y-4">
              <div
                dir="ltr"
                className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5 flex items-center justify-between gap-3"
              >
                <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  گذرواژه را وارد کنید
                </span>
                <input
                  type={showTwoFactorPw ? 'text' : 'password'}
                  dir="ltr"
                  value={newTwoFactorPw}
                  onChange={(e) => {
                    setNewTwoFactorPw(e.target.value);
                    setTwoFactorError('');
                  }}
                  placeholder="حداقل ۴ کاراکتر"
                  className="flex-1 text-left text-[15px] font-medium text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF]"
                />
                <button
                  type="button"
                  onClick={() => setShowTwoFactorPw((s) => !s)}
                  className="text-[#6B7280] hover:text-[#111827] dark:hover:text-white shrink-0"
                >
                  {showTwoFactorPw ? (
                    <EyeOff className="w-4.5 h-4.5" />
                  ) : (
                    <Eye className="w-4.5 h-4.5" />
                  )}
                </button>
              </div>

              <div
                dir="ltr"
                className="relative rounded-[12px] border-[1.8px] border-[#19B35B]/60 focus-within:border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5 flex items-center justify-between gap-3"
              >
                <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  تکرار گذرواژه
                </span>
                <input
                  type={showTwoFactorPw ? 'text' : 'password'}
                  dir="ltr"
                  value={confirmTwoFactorPw}
                  onChange={(e) => {
                    setConfirmTwoFactorPw(e.target.value);
                    setTwoFactorError('');
                  }}
                  placeholder="تکرار گذرواژه"
                  className="flex-1 text-left text-[15px] font-medium text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF]"
                />
              </div>

              {twoFactorError && (
                <p className="text-xs font-bold text-[#EF4444] text-center">
                  {twoFactorError}
                </p>
              )}
            </div>
          </div>

          <div className="flex items-center justify-end pt-14 pb-2">
            <button
              type="button"
              onClick={() => {
                if (newTwoFactorPw.trim().length < 4) {
                  setTwoFactorError('گذرواژه باید حداقل ۴ کاراکتر باشد.');
                  return;
                }
                if (newTwoFactorPw !== confirmTwoFactorPw) {
                  setTwoFactorError('گذرواژه و تکرار آن مطابقت ندارند.');
                  return;
                }
                setTwoFactorError('');
                setTwoFactorStage('create_hint');
              }}
              aria-label="ادامه"
              className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md active:scale-95 transition-transform"
            >
              <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
            </button>
          </div>
        </div>
      );
    }

    // STAGE D: 'create_hint' — Password Hint Step
    if (twoFactorStage === 'create_hint') {
      const finishHintStep = (hintValue: string) => {
        setTwoFactorHint(hintValue.trim() || 'year');
        if (isChangingExisting2FA) {
          setTwoFactorEnabled(true);
          setTwoFactorBanner('گذرواژه دو مرحله‌ای شما با موفقیت تغییر یافت ✓');
          setTwoFactorStage('manage');
        } else {
          setEmailInput(securityEmail || 'yousefmotamedi95@gmail.com');
          setTwoFactorStage('recovery_email');
        }
      };

      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <button
                type="button"
                onClick={() => setTwoFactorStage('create_pw')}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <div className="w-10" />
            </div>

            <div className="mt-4 mb-5">
              <TwoFactorPadlockIllustrationSvg />
            </div>

            <div className="text-center px-3 space-y-2 mb-7">
              <h2 className="text-[20px] font-bold text-[#111827] dark:text-white">
                راهنمای گذرواژه
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                می‌توانید یک عبارت راهنما برای به خاطر سپردن گذرواژه خود تنظیم کنید.
              </p>
            </div>

            <div>
              <div className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5">
                <span className="absolute -top-2.5 right-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  راهنمای گذرواژه (اختیاری)
                </span>
                <input
                  type="text"
                  value={draftHint}
                  onChange={(e) => setDraftHint(e.target.value)}
                  placeholder="مثلاً: سال تولد"
                  className="w-full text-right text-[15px] font-medium text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF]"
                />
              </div>
            </div>
          </div>

          <div className="mt-auto flex items-center justify-between pt-16 pb-1">
            <button
              type="button"
              onClick={() => finishHintStep('year')}
              className="text-right pr-2 py-2 text-[14.5px] font-semibold text-[#16A34A] dark:text-[#22C55E]"
            >
              رد کردن
            </button>

            <button
              type="button"
              onClick={() => finishHintStep(draftHint)}
              aria-label="تأیید راهنمای گذرواژه"
              className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md active:scale-95 transition-transform"
            >
              <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
            </button>
          </div>
        </div>
      );
    }

    // STAGE E: 'recovery_email' — Set or Change Recovery Email
    if (twoFactorStage === 'recovery_email') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <button
                type="button"
                onClick={() =>
                  setTwoFactorStage(
                    isChangingRecoveryOnly ? 'manage' : 'create_hint'
                  )
                }
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <div className="w-10" />
            </div>

            <div className="mt-3 mb-5">
              <RecoveryEmailKeyIllustrationSvg />
            </div>

            <div className="text-center px-3 space-y-2 mb-7">
              <h2 className="text-[20px] font-bold text-[#111827] dark:text-white">
                ایمیل بازیابی
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                لطفاً یک آدرس ایمیل معتبر وارد کنید. این ایمیل تنها راه بازیابی گذرواژه فراموش‌شده شماست.
              </p>
            </div>

            <div className="space-y-3">
              <div
                dir="ltr"
                className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5"
              >
                <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  ایمیل بازیابی
                </span>
                <input
                  type="email"
                  dir="ltr"
                  value={emailInput}
                  onChange={(e) => {
                    setEmailInput(e.target.value);
                    setTwoFactorError('');
                  }}
                  placeholder="yourname@gmail.com"
                  className="w-full text-left text-[15px] font-medium font-mono-tabular text-[#111827] dark:text-white bg-transparent focus:outline-none"
                />
              </div>

              {twoFactorError && (
                <p className="text-xs font-bold text-[#EF4444] text-center">
                  {twoFactorError}
                </p>
              )}
            </div>
          </div>

          <div className="mt-auto flex items-center justify-end pt-16 pb-1">
            <button
              type="button"
              onClick={() => {
                if (!emailInput.includes('@')) {
                  setTwoFactorError('لطفاً یک آدرس ایمیل معتبر وارد کنید.');
                  return;
                }
                setTwoFactorError('');
                setRecoveryCodeInput('482910');
                setTwoFactorStage('verify_email_code');
              }}
              aria-label="ارسال کد تأیید به ایمیل"
              className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md active:scale-95 transition-transform"
            >
              <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
            </button>
          </div>
        </div>
      );
    }

    // STAGE F: 'verify_email_code' — Confirm Recovery Email Code
    if (twoFactorStage === 'verify_email_code') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <button
                type="button"
                onClick={() => setTwoFactorStage('recovery_email')}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <div className="w-10" />
            </div>

            <div className="mt-3 mb-5">
              <EmailOtpVerificationIllustrationSvg />
            </div>

            <div className="text-center px-3 space-y-2 mb-7">
              <h2 className="text-[20px] font-bold text-[#111827] dark:text-white">
                کد تأیید ایمیل
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                کد ۶ رقمی ارسال‌شده به{' '}
                <span className="font-mono-tabular font-bold text-[#111827] dark:text-white" dir="ltr">
                  {emailInput}
                </span>{' '}
                را وارد کنید.
              </p>
            </div>

            <div>
              <div
                dir="ltr"
                className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5"
              >
                <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  کد ۶ رقمی
                </span>
                <input
                  type="text"
                  maxLength={6}
                  dir="ltr"
                  value={recoveryCodeInput}
                  onChange={(e) =>
                    setRecoveryCodeInput(e.target.value.replace(/\D/g, '').slice(0, 6))
                  }
                  placeholder="482910"
                  className="w-full text-center tracking-[0.35em] text-[18px] font-bold font-mono-tabular text-[#111827] dark:text-white bg-transparent focus:outline-none"
                />
              </div>
            </div>
          </div>

          <div className="mt-auto flex items-center justify-end pt-16 pb-1">
            <button
              type="button"
              onClick={() => {
                setSecurityEmail(emailInput.trim());
                setTwoFactorEnabled(true);
                setTwoFactorBanner(
                  isChangingRecoveryOnly
                    ? 'ایمیل بازیابی با موفقیت تغییر یافت ✓'
                    : 'تأیید دو مرحله‌ای با موفقیت فعال شد ✓'
                );
                setTwoFactorStage('manage');
              }}
              aria-label="تأیید کد و فعال‌سازی"
              className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md active:scale-95 transition-transform"
            >
              <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
            </button>
          </div>
        </div>
      );
    }

    // ==========================================================================
    // STAGE H: 'forgot_email_otp' — Complete Forgot 2FA Password Flow (Step 1)
    //          Triggered when user taps «گذرواژه را فراموش کرده‌اید؟»
    // ==========================================================================
    if (twoFactorStage === 'forgot_email_otp') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-3">
              <button
                type="button"
                onClick={() => {
                  setForgotOtpError('');
                  setForgotOtpResentNotice('');
                  setTwoFactorStage('verify_pw');
                }}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت به گذرواژه شما"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <span className="text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E] bg-[#16A34A]/10 px-3 py-1 rounded-full">
                بازیابی امن دو مرحله‌ای
              </span>
            </div>

            <div className="mt-2 mb-4">
              <RecoveryEmailKeyIllustrationSvg />
            </div>

            <div className="text-center px-2 space-y-2 mb-5">
              <h2 className="text-[20px] font-bold text-[#111827] dark:text-white">
                بازیابی گذرواژه
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
                برای بازنشانی گذرواژه فراموش‌شده، کد تأیید ۶ رقمی ارسال‌شده به ایمیل بازیابی خود را وارد کنید:
              </p>
              <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-[#F3F4F6] dark:bg-white/[0.06] text-[13px] font-mono-tabular font-semibold text-[#111827] dark:text-white" dir="ltr">
                <Mail className="w-3.5 h-3.5 text-[#16A34A]" />
                <span>{maskEmail(securityEmail)}</span>
              </div>
            </div>

            {/* 6-Digit Recovery Code Input Box */}
            <div className="space-y-3">
              <div
                dir="ltr"
                className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5"
              >
                <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  کد بازیابی ۶ رقمی
                </span>
                <input
                  type="text"
                  inputMode="numeric"
                  maxLength={6}
                  dir="ltr"
                  value={forgotOtpInput}
                  onChange={(e) => {
                    setForgotOtpInput(e.target.value.replace(/\D/g, '').slice(0, 6));
                    setForgotOtpError('');
                  }}
                  placeholder="• · • · • •"
                  className="w-full text-center tracking-[0.38em] text-[19px] font-bold font-mono-tabular text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF] placeholder:tracking-normal"
                />
              </div>

              {/* Helpful Quick Fill & Resend Controls */}
              <div className="flex items-center justify-between px-1 text-[12.5px]">
                <button
                  type="button"
                  onClick={() => {
                    setForgotOtpInput('482910');
                    setForgotOtpError('');
                  }}
                  className="font-semibold text-[#16A34A] dark:text-[#22C55E] hover:underline"
                >
                  درج خودکار کد ارسال‌شده (۴۸۲۹۱۰)
                </button>

                <button
                  type="button"
                  onClick={() => {
                    setForgotOtpResentNotice('کد تأیید جدید به ایمیل بازیابی شما ارسال شد ✓');
                    setTimeout(() => setForgotOtpResentNotice(''), 3000);
                  }}
                  className="text-[#6B7280] dark:text-[#8E8E99] hover:text-[#111827] dark:hover:text-white font-medium"
                >
                  ارسال دوباره کد
                </button>
              </div>

              {forgotOtpError && (
                <p className="text-xs font-bold text-[#EF4444] text-center">
                  {forgotOtpError}
                </p>
              )}

              {forgotOtpResentNotice && (
                <p className="text-xs font-bold text-[#16A34A] dark:text-[#22C55E] text-center">
                  {forgotOtpResentNotice}
                </p>
              )}
            </div>
          </div>

          {/* Bottom Bar: Right-Aligned 'به ایمیل بازیابی دسترسی ندارید؟' + Left Green Circle Arrow */}
          <div className="mt-auto pt-16 pb-1 flex items-center justify-between">
            <button
              type="button"
              onClick={() => {
                setForgotOtpError('');
                setTwoFactorStage('forgot_no_email');
              }}
              className="text-right pr-2 py-2 text-[14px] font-semibold text-[#16A34A] dark:text-[#22C55E] hover:opacity-80 active:scale-[0.98] transition-all"
            >
              به ایمیل بازیابی دسترسی ندارید؟
            </button>

            <button
              type="button"
              onClick={() => {
                if (forgotOtpInput.trim().length < 4) {
                  setForgotOtpError('لطفاً کد ۶ رقمی ارسال‌شده به ایمیل را وارد کنید.');
                  return;
                }
                setForgotOtpError('');
                setNewTwoFactorPw('');
                setConfirmTwoFactorPw('');
                setDraftHint('');
                setTwoFactorError('');
                setTwoFactorStage('forgot_reset_pw');
              }}
              aria-label="تأیید کد بازیابی"
              className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md shadow-[#19B35B]/25 active:scale-95 transition-transform shrink-0"
            >
              <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
            </button>
          </div>
        </div>
      );
    }

    // ==========================================================================
    // STAGE I: 'forgot_reset_pw' — Set New 2FA Password or Disable 2FA After Recovery
    // ==========================================================================
    if (twoFactorStage === 'forgot_reset_pw') {
      const pwStrength =
        newTwoFactorPw.length === 0
          ? 0
          : newTwoFactorPw.length < 6
          ? 1
          : /[A-Z0-9@#$%^&*]/.test(newTwoFactorPw) && newTwoFactorPw.length >= 8
          ? 3
          : 2;

      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-3">
              <button
                type="button"
                onClick={() => setTwoFactorStage('forgot_email_otp')}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <span className="text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E] bg-[#16A34A]/10 px-3 py-1 rounded-full">
                هویت تأیید شد ✓
              </span>
            </div>

            <div className="text-center px-2 space-y-2 mb-5">
              <h2 className="text-[20px] font-bold text-[#111827] dark:text-white">
                تنظیم گذرواژه جدید
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                گذرواژه قبلی شما بازنشانی شد. اکنون می‌توانید گذرواژه جدیدی انتخاب کنید یا تأیید دو مرحله‌ای را غیرفعال نمایید.
              </p>
            </div>

            <div className="space-y-3.5">
              <div
                dir="ltr"
                className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5 flex items-center justify-between gap-3"
              >
                <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  گذرواژه جدید
                </span>
                <input
                  type={showTwoFactorPw ? 'text' : 'password'}
                  dir="ltr"
                  value={newTwoFactorPw}
                  onChange={(e) => {
                    setNewTwoFactorPw(e.target.value);
                    setTwoFactorError('');
                  }}
                  placeholder="حداقل ۴ کاراکتر"
                  className="flex-1 text-left text-[15px] font-medium text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF]"
                />
                <button
                  type="button"
                  onClick={() => setShowTwoFactorPw((s) => !s)}
                  className="text-[#6B7280] hover:text-[#111827] dark:hover:text-white shrink-0"
                >
                  {showTwoFactorPw ? (
                    <EyeOff className="w-4.5 h-4.5" />
                  ) : (
                    <Eye className="w-4.5 h-4.5" />
                  )}
                </button>
              </div>

              {/* Password Strength Meter */}
              {newTwoFactorPw.length > 0 && (
                <div className="flex items-center justify-between gap-2 px-1">
                  <div className="flex-1 flex items-center gap-1.5">
                    <div
                      className={`h-1.5 flex-1 rounded-full ${
                        pwStrength >= 1 ? 'bg-[#19B35B]' : 'bg-[#E5E7EB]'
                      }`}
                    />
                    <div
                      className={`h-1.5 flex-1 rounded-full ${
                        pwStrength >= 2 ? 'bg-[#19B35B]' : 'bg-[#E5E7EB]'
                      }`}
                    />
                    <div
                      className={`h-1.5 flex-1 rounded-full ${
                        pwStrength >= 3 ? 'bg-[#19B35B]' : 'bg-[#E5E7EB]'
                      }`}
                    />
                  </div>
                  <span className="text-[12px] font-bold text-[#16A34A]">
                    {pwStrength === 1
                      ? 'متوسط'
                      : pwStrength === 2
                      ? 'امن'
                      : 'بسیار قوی'}
                  </span>
                </div>
              )}

              <div
                dir="ltr"
                className="relative rounded-[12px] border-[1.8px] border-[#19B35B]/60 focus-within:border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5"
              >
                <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  تکرار گذرواژه جدید
                </span>
                <input
                  type={showTwoFactorPw ? 'text' : 'password'}
                  dir="ltr"
                  value={confirmTwoFactorPw}
                  onChange={(e) => {
                    setConfirmTwoFactorPw(e.target.value);
                    setTwoFactorError('');
                  }}
                  placeholder="تکرار گذرواژه جدید"
                  className="w-full text-left text-[15px] font-medium text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF]"
                />
              </div>

              <div className="relative rounded-[12px] border-[1.5px] border-[#D1D5DB] focus-within:border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5">
                <span className="absolute -top-2.5 right-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#6B7280]">
                  راهنمای گذرواژه جدید (اختیاری)
                </span>
                <input
                  type="text"
                  value={draftHint}
                  onChange={(e) => setDraftHint(e.target.value)}
                  placeholder="مثلاً: نام شهر یا سال تولد"
                  className="w-full text-right text-[14.5px] font-medium text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF]"
                />
              </div>

              {twoFactorError && (
                <p className="text-xs font-bold text-[#EF4444] text-center">
                  {twoFactorError}
                </p>
              )}
            </div>
          </div>

          {/* Bottom Bar: Right-Aligned 'حذف کامل گذرواژه' + Left Green Circle Arrow */}
          <div className="mt-auto pt-12 pb-1 flex items-center justify-between">
            <button
              type="button"
              onClick={() => {
                setTwoFactorEnabled(false);
                setTwoFactorPasswordInput('');
                setPendingResetDaysRemaining(null);
                setTwoFactorBanner('');
                setTwoFactorStage('unset');
              }}
              className="text-right pr-2 py-2 text-[14px] font-semibold text-[#EF4444] hover:opacity-80 active:scale-[0.98] transition-all"
            >
              حذف کامل گذرواژه
            </button>

            <button
              type="button"
              onClick={() => {
                if (newTwoFactorPw.trim().length < 4) {
                  setTwoFactorError('گذرواژه جدید باید حداقل ۴ کاراکتر باشد.');
                  return;
                }
                if (newTwoFactorPw !== confirmTwoFactorPw) {
                  setTwoFactorError('گذرواژه جدید و تکرار آن مطابقت ندارند.');
                  return;
                }
                setTwoFactorHint(draftHint.trim() || 'سال تولد');
                setTwoFactorEnabled(true);
                setPendingResetDaysRemaining(null);
                setTwoFactorBanner('گذرواژه دو مرحله‌ای با موفقیت بازیابی و بازنشانی شد ✓');
                setTwoFactorStage('manage');
              }}
              aria-label="ذخیره گذرواژه جدید"
              className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md shadow-[#19B35B]/25 active:scale-95 transition-transform shrink-0"
            >
              <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
            </button>
          </div>
        </div>
      );
    }

    // ==========================================================================
    // STAGE J: 'forgot_no_email' — No Access to Recovery Email (e-Tazkira Biometric OR 7-Day Reset)
    // ==========================================================================
    if (twoFactorStage === 'forgot_no_email') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <button
                type="button"
                onClick={() => setTwoFactorStage('forgot_email_otp')}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <h2 className="text-[16.5px] font-extrabold text-[#111827] dark:text-white">
                بازیابی بدون ایمیل
              </h2>
              <div className="w-10" />
            </div>

            <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7] mb-4 px-1">
              اگر به ایمیل بازیابی خود دسترسی ندارید، در پی‌بانک می‌توانید از یکی از دو روش امن زیر برای بازنشانی گذرواژه دو مرحله‌ای استفاده کنید:
            </p>

            <div className="space-y-3.5">
              {/* Option 1: Instant e-Tazkira + Biometric Verification */}
              <div className="rounded-[20px] border-[1.8px] border-[#19B35B] bg-[#19B35B]/[0.04] p-4 space-y-3">
                <div className="flex items-start justify-between gap-3">
                  <div className="flex items-center gap-2.5">
                    <div className="w-10 h-10 rounded-2xl bg-[#19B35B] text-white flex items-center justify-center shrink-0">
                      <ScanFace className="w-5.5 h-5.5" />
                    </div>
                    <div>
                      <div className="text-[14.5px] font-extrabold text-[#111827] dark:text-white">
                        احراز هویت فوری با تذکره الکترونیکی
                      </div>
                      <div className="text-[12px] font-semibold text-[#16A34A] dark:text-[#22C55E]">
                        بازنشانی فوری · بدون نیاز به انتظار
                      </div>
                    </div>
                  </div>
                </div>
                <p className="text-[12.5px] text-[#4B5563] dark:text-[#9CA3AF] leading-relaxed">
                  با تطبیق بیومتریک چهره و شماره تذکره الکترونیکی ثبت‌شده شما ({toPersianDigits(tazkiraNumber)})، هویت شما فوراً تأیید شده و می‌توانید گذرواژه جدید تعیین کنید.
                </p>
                <button
                  type="button"
                  onClick={() => {
                    setBiometricVerified(false);
                    setTwoFactorStage('forgot_biometric');
                  }}
                  className="w-full py-2.5 rounded-xl bg-[#19B35B] hover:bg-[#16A34A] text-white text-[13.5px] font-bold active:scale-[0.99] transition-all"
                >
                  شروع تطبیق بیومتریک و تذکره
                </button>
              </div>

              {/* Option 2: Standard 7-Day Cooldown Security Reset */}
              <div className="rounded-[20px] border border-[#E5E7EB] dark:border-white/[0.08] bg-[#F9FAFB] dark:bg-[#141816] p-4 space-y-3">
                <div className="flex items-center gap-2.5">
                  <div className="w-10 h-10 rounded-2xl bg-[#6B7280]/15 text-[#374151] dark:text-white flex items-center justify-center shrink-0">
                    <ShieldCheck className="w-5.5 h-5.5" />
                  </div>
                  <div>
                    <div className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                      درخواست بازنشانی زمان‌دار (۷ روزه)
                    </div>
                    <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99]">
                      استاندارد امنیتی در صورت عدم دسترسی به بیومتریک
                    </div>
                  </div>
                </div>
                <p className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                  در این روش، یک دوره انتظار امنیتی ۷ روزه آغاز می‌شود و اعلان آن به تمام نشست‌های فعال شما ارسال می‌گردد. پس از ۷ روز، گذرواژه دو مرحله‌ای بدون حذف موجودی شما بازنشانی می‌شود.
                </p>
                <button
                  type="button"
                  onClick={() => {
                    setPendingResetDaysRemaining(7);
                    setTwoFactorStage('verify_pw');
                  }}
                  className="w-full py-2.5 rounded-xl border border-[#D1D5DB] dark:border-white/15 bg-white dark:bg-[#121218] text-[#111827] dark:text-white text-[13px] font-bold active:scale-[0.99] transition-all"
                >
                  ثبت درخواست بازنشانی ۷ روزه
                </button>
              </div>
            </div>
          </div>

          <div className="pt-6 pb-1 text-center">
            <button
              type="button"
              onClick={() => setTwoFactorStage('verify_pw')}
              className="text-[13.5px] font-semibold text-[#6B7280] hover:text-[#111827] dark:hover:text-white"
            >
              بازگشت به صفحه ورود گذرواژه
            </button>
          </div>
        </div>
      );
    }

    // ==========================================================================
    // STAGE K: 'forgot_biometric' — Instant e-Tazkira & Biometric Recovery Check
    // ==========================================================================
    if (twoFactorStage === 'forgot_biometric') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <button
                type="button"
                onClick={() => setTwoFactorStage('forgot_no_email')}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <span className="text-[12px] font-bold text-[#16A34A] bg-[#16A34A]/10 px-3 py-1 rounded-full">
                تطبیق با تذکره الکترونیکی
              </span>
            </div>

            <div className="mt-6 mb-5 flex flex-col items-center">
              <div
                className={`w-28 h-28 rounded-[32px] border-2 flex items-center justify-center transition-all ${
                  biometricVerified
                    ? 'border-[#19B35B] bg-[#19B35B]/12 text-[#19B35B]'
                    : 'border-[#19B35B]/50 bg-[#F3F4F6] dark:bg-white/[0.05] text-[#111827] dark:text-white'
                }`}
              >
                {biometricVerified ? (
                  <Check className="w-13 h-13" strokeWidth={2.5} />
                ) : (
                  <ScanFace className="w-13 h-13 text-[#19B35B]" strokeWidth={1.8} />
                )}
              </div>
            </div>

            <div className="text-center px-3 space-y-2 mb-6">
              <h2 className="text-[20px] font-bold text-[#111827] dark:text-white">
                {biometricVerified
                  ? 'هویت شما با موفقیت تأیید شد'
                  : 'تأیید بیومتریک صاحب حساب'}
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                {biometricVerified
                  ? 'مشخصات بیومتریک شما با اطلاعات تذکره الکترونیکی تطابق کامل دارد. اکنون می‌توانید گذرواژه جدید تعیین کنید.'
                  : 'برای بازنشانی فوری گذرواژه دو مرحله‌ای، حسگر اثر انگشت یا تشخیص چهره دستگاه خود را تأیید کنید.'}
              </p>
            </div>

            <div className="rounded-[18px] bg-[#F9FAFB] dark:bg-[#141816] border border-[#ECEEF2] dark:border-white/[0.07] p-4 space-y-2.5 text-[13px]">
              <div className="flex items-center justify-between">
                <span className="text-[#6B7280]">صاحب حساب:</span>
                <span className="font-bold text-[#111827] dark:text-white">
                  {firstName} {lastName}
                </span>
              </div>
              <div className="flex items-center justify-between pt-2 border-t border-[#ECEEF2] dark:border-white/[0.06]">
                <span className="text-[#6B7280]">شماره تذکره الکترونیکی:</span>
                <span className="font-mono-tabular font-bold text-[#111827] dark:text-white" dir="ltr">
                  {toPersianDigits(tazkiraNumber)}
                </span>
              </div>
            </div>
          </div>

          <div className="mt-auto pt-12 pb-2">
            {!biometricVerified ? (
              <button
                type="button"
                onClick={() => setBiometricVerified(true)}
                className="w-full h-13 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white font-bold text-[15px] shadow-sm active:scale-[0.99] transition-all"
              >
                اسکن و تأیید هویت بیومتریک
              </button>
            ) : (
              <button
                type="button"
                onClick={() => {
                  setNewTwoFactorPw('');
                  setConfirmTwoFactorPw('');
                  setDraftHint('');
                  setTwoFactorError('');
                  setTwoFactorStage('forgot_reset_pw');
                }}
                className="w-full h-13 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white font-bold text-[15px] shadow-sm active:scale-[0.99] transition-all"
              >
                ادامه و تنظیم گذرواژه جدید
              </button>
            )}
          </div>
        </div>
      );
    }

    // ==========================================================================
    // STAGE G (Default when 2FA is active): 'verify_pw' — Unlock Gate (Exact Match to image_e1bce01e.png!)
    // Focus Mode Fix:
    // - CSS selector 1 (button 1: «گذرواژه را فراموش کرده‌اید؟») aligned to the RIGHT (`text-right pr-2`)!
    // - CSS selector 2 (button 2: green floating circle arrow `←`) aligned to the LEFT!
    // ==========================================================================
    return (
      <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
        <div>
          {/* Top Bar */}
          <div className="flex items-center justify-between mb-4">
            <button
              type="button"
              onClick={() => setSubView('security')}
              className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
              aria-label="بازگشت به حریم خصوصی و امنیت"
            >
              <ArrowRight className="w-5.5 h-5.5" />
            </button>
            <div className="w-10" />
          </div>

          {/* Golden Key & Padlock Illustration */}
          <div className="mt-3 mb-5">
            <TwoFactorPadlockIllustrationSvg />
          </div>

          <div className="text-center px-3 space-y-2.5 mb-8">
            <h2 className="text-[20px] font-bold text-[#111827] dark:text-white">
              گذرواژه شما
            </h2>
            <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
              تأیید دو مرحله‌ای فعال شد. حساب کاربری شما با یک گذرواژه اضافه محافظت می‌شود.
            </p>
          </div>

          {/* Floating-Label Green Bordered Password Input (Exact Match to image_e1bce01e.png) */}
          <div className="space-y-3">
            <div
              dir="ltr"
              className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5 flex items-center justify-between gap-3"
            >
              <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                گذرواژه را وارد کنید
              </span>
              <input
                type={showTwoFactorPw ? 'text' : 'password'}
                dir="ltr"
                value={twoFactorPasswordInput}
                onChange={(e) => setTwoFactorPasswordInput(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter') {
                    setTwoFactorBanner('');
                    setTwoFactorStage('manage');
                  }
                }}
                placeholder={twoFactorHint === 'سال تولد' ? 'year' : twoFactorHint}
                className="flex-1 text-left text-[15.5px] font-normal text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF]"
              />
              <button
                type="button"
                onClick={() => setShowTwoFactorPw((s) => !s)}
                className="text-[#6B7280] hover:text-[#111827] dark:hover:text-white shrink-0"
                aria-label="نمایش گذرواژه"
              >
                {showTwoFactorPw ? (
                  <EyeOff className="w-4.5 h-4.5" />
                ) : (
                  <Eye className="w-4.5 h-4.5" />
                )}
              </button>
            </div>

            {/* If a 7-Day Timed Reset is active, display status card with 1-tap cancel */}
            {pendingResetDaysRemaining !== null && (
              <div className="rounded-2xl bg-[#FEF3C7] dark:bg-[#78350F]/30 border border-[#F59E0B]/30 px-3.5 py-2.5 flex items-center justify-between gap-2 text-[12px]">
                <span className="font-semibold text-[#92400E] dark:text-[#FCD34D]">
                  بازنشانی زمان‌دار فعال ({toPersianDigits(pendingResetDaysRemaining)} روز مانده)
                </span>
                <button
                  type="button"
                  onClick={() => setPendingResetDaysRemaining(null)}
                  className="font-extrabold text-[#B45309] dark:text-[#FBBF24] underline shrink-0"
                >
                  لغو درخواست
                </button>
              </div>
            )}
          </div>
        </div>

        {/* Bottom Action Row:
            - button 1 («گذرواژه را فراموش کرده‌اید؟») positioned on the RIGHT side (`text-right pr-2`)
            - button 2 (Floating Green Arrow) positioned on the LEFT side */}
        <div className="mt-auto pt-24 pb-1 flex items-center justify-between">
          <button
            type="button"
            onClick={() => {
              setForgotOtpInput('482910');
              setForgotOtpError('');
              setForgotOtpResentNotice('');
              setTwoFactorStage('forgot_email_otp');
            }}
            className="text-right pr-2 py-2 text-[14.5px] font-semibold text-[#16A34A] dark:text-[#22C55E] hover:opacity-80 active:scale-[0.98] transition-all"
          >
            گذرواژه را فراموش کرده‌اید؟
          </button>

          <button
            type="button"
            onClick={() => {
              setTwoFactorBanner('');
              setTwoFactorStage('manage');
            }}
            aria-label="تأیید گذرواژه"
            className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md shadow-[#19B35B]/25 active:scale-95 transition-transform shrink-0"
          >
            <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
          </button>
        </div>
      </div>
    );
  }

  // ============================================================================
  // 2. COMPLETE PASSCODE LOCK FLOW (sec_passcode)
  // ============================================================================
  if (subView === 'sec_passcode') {
    // STAGE A: 'unset' — Not Yet Set (Matches image_71217ec9.png!)
    if (passcodeStage === 'unset') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-6">
              <button
                type="button"
                onClick={() => setSubView('security')}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت به حریم خصوصی و امنیت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <div className="w-10" />
            </div>

            <div className="mt-12 mb-6">
              <PasscodeVaultIllustrationSvg />
            </div>

            <div className="text-center px-3 space-y-3">
              <h2 className="text-[21px] font-bold text-[#111827] dark:text-white">
                قفل با گذرواژه
              </h2>
              <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.75]">
                هنگامی که یک گذرواژه تنظیم شود، یک آیکون قفل در بالای صفحه اصلی شما ظاهر می‌شود. برای قفل کردن برنامه پی‌بانک خود، بر روی آن بزنید.
              </p>
            </div>
          </div>

          <div className="mt-auto pt-16 pb-1">
            <button
              type="button"
              onClick={() => {
                setDraftPin('');
                setConfirmPinInput('');
                setPinError('');
                setPasscodeStage('create_pin');
              }}
              className="w-full h-13 rounded-full bg-[#19B35B] hover:bg-[#16A34A] active:scale-[0.99] text-white font-bold text-[15px] shadow-sm transition-all"
            >
              فعال کردن گذرواژه
            </button>
          </div>
        </div>
      );
    }

    // STAGE B & C: 'create_pin' & 'confirm_pin' — Interactive 4-Digit PIN Setup / Change
    if (passcodeStage === 'create_pin' || passcodeStage === 'confirm_pin') {
      const isConfirm = passcodeStage === 'confirm_pin';
      const currentVal = isConfirm ? confirmPinInput : draftPin;

      const handlePinDigit = (digit: string) => {
        if (currentVal.length >= 4) return;
        const next = currentVal + digit;
        setPinError('');
        if (!isConfirm) {
          setDraftPin(next);
          if (next.length === 4) {
            setTimeout(() => {
              setConfirmPinInput('');
              setPasscodeStage('confirm_pin');
            }, 180);
          }
        } else {
          setConfirmPinInput(next);
          if (next.length === 4) {
            if (next === draftPin) {
              setTimeout(() => {
                setPinDigits(next);
                setPinCodeLock(true);
                setPasscodeBanner('گذرواژه ۴ رقمی برنامه با موفقیت فعال شد ✓');
                setPasscodeStage('manage');
              }, 180);
            } else {
              setPinError('گذرواژه واردشده مطابقت ندارد. دوباره تلاش کنید.');
              setConfirmPinInput('');
            }
          }
        }
      };

      const handleBackspace = () => {
        setPinError('');
        if (isConfirm) {
          setConfirmPinInput((p) => p.slice(0, -1));
        } else {
          setDraftPin((p) => p.slice(0, -1));
        }
      };

      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <button
                type="button"
                onClick={() =>
                  setPasscodeStage(
                    isConfirm
                      ? 'create_pin'
                      : pinCodeLock
                        ? 'manage'
                        : 'unset'
                  )
                }
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <h2 className="text-[16px] font-bold text-[#111827] dark:text-white">
                {isConfirm ? 'تأیید گذرواژه' : 'تنظیم گذرواژه'}
              </h2>
              <div className="w-10" />
            </div>

            <div className="text-center px-3 pt-3 space-y-2 mb-6">
              <h3 className="text-[19px] font-bold text-[#111827] dark:text-white">
                {isConfirm
                  ? 'گذرواژه ۴ رقمی را دوباره وارد کنید'
                  : 'یک پین ۴ رقمی وارد کنید'}
              </h3>
              <p className="text-[13px] text-[#6B7280] dark:text-[#8E8E99]">
                {isConfirm
                  ? 'برای اطمینان از درستی کد، همان ۴ رقم را دوباره وارد نمایید.'
                  : 'از این کد ۴ رقمی برای باز کردن قفل برنامه پی‌بانک استفاده می‌شود.'}
              </p>
            </div>

            {/* 4 Interactive PIN Boxes */}
            <div className="flex items-center justify-center gap-3 mb-4" dir="ltr">
              {[0, 1, 2, 3].map((idx) => {
                const filled = idx < currentVal.length;
                return (
                  <div
                    key={idx}
                    className={`w-12 h-13 rounded-2xl border-2 flex items-center justify-center text-xl font-black transition-all ${
                      filled
                        ? 'border-[#19B35B] bg-[#19B35B]/10 text-[#111827] dark:text-white scale-105'
                        : 'border-black/15 dark:border-white/15 bg-white dark:bg-[#141816] text-[#9CA3AF]'
                    }`}
                  >
                    {filled ? '●' : ''}
                  </div>
                );
              })}
            </div>

            {pinError && (
              <p className="text-xs font-bold text-[#EF4444] text-center mb-2">
                {pinError}
              </p>
            )}
          </div>

          {/* Numeric Keypad (LTR layout 1-9, 0) */}
          <div className="grid grid-cols-3 gap-2.5 max-w-[290px] mx-auto w-full pt-4 pb-2" dir="ltr">
            {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((d) => (
              <button
                key={d}
                type="button"
                onClick={() => handlePinDigit(d)}
                className="h-13 rounded-2xl bg-[#F3F4F6] dark:bg-[#1E1E28] text-[20px] font-bold text-[#111827] dark:text-white active:scale-95 transition-transform"
              >
                {toPersianDigits(d)}
              </button>
            ))}
            <div />
            <button
              type="button"
              onClick={() => handlePinDigit('0')}
              className="h-13 rounded-2xl bg-[#F3F4F6] dark:bg-[#1E1E28] text-[20px] font-bold text-[#111827] dark:text-white active:scale-95 transition-transform"
            >
              {toPersianDigits('0')}
            </button>
            <button
              type="button"
              onClick={handleBackspace}
              aria-label="پاک کردن"
              className="h-13 rounded-2xl bg-[#F3F4F6] dark:bg-[#1E1E28] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
            >
              <Delete className="w-5 h-5" />
            </button>
          </div>
        </div>
      );
    }

    // STAGE D: 'manage' — Active Passcode Management (When Passcode is Set!)
    return (
      <div className="pt-3 space-y-3.5 pb-6">
        <div className="flex items-center justify-between px-1">
          <button
            type="button"
            onClick={() => setSubView('security')}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.07] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
            aria-label="بازگشت به حریم خصوصی و امنیت"
          >
            <ArrowRight className="w-5 h-5" />
          </button>
          <h2 className="text-[17px] font-extrabold text-[#111827] dark:text-white">
            قفل با گذرواژه
          </h2>
          <div className="w-10" />
        </div>

        {passcodeBanner && (
          <div className="rounded-2xl bg-[#16A34A]/10 border border-[#16A34A]/20 px-4 py-2.5 text-xs font-bold text-[#16A34A] dark:text-[#22C55E] text-center">
            {passcodeBanner}
          </div>
        )}

        {/* Card 1: Change or Disable Passcode */}
        <div className="bg-white dark:bg-[#141816] rounded-[22px] overflow-hidden border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] divide-y divide-[#ECEEF2] dark:divide-white/[0.06]">
          <button
            type="button"
            onClick={() => {
              setDraftPin('');
              setConfirmPinInput('');
              setPinError('');
              setPasscodeBanner('');
              setPasscodeStage('create_pin');
            }}
            className="w-full px-5 py-4 text-right text-[15px] font-medium text-[#111827] dark:text-white block hover:bg-black/[0.015]"
          >
            تغییر گذرواژه
          </button>

          <button
            type="button"
            onClick={() => {
              setPinCodeLock(false);
              setPasscodeBanner('');
              setPasscodeStage('unset');
            }}
            className="w-full px-5 py-4 text-right text-[15px] font-medium text-[#EF4444] block hover:bg-black/[0.015]"
          >
            خاموش کردن گذرواژه
          </button>
        </div>

        {/* Card 2: Auto-Lock & Biometric Unlock Settings */}
        <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-3.5">
          <div className="flex items-center justify-between">
            <span className="text-[14.5px] font-medium text-[#111827] dark:text-white">
              قفل خودکار
            </span>
            <div className="flex items-center gap-1.5">
              {(
                [
                  { id: '1', label: '۱ دقیقه' },
                  { id: '5', label: '۵ دقیقه' },
                  { id: '60', label: '۱ ساعت' },
                  { id: 'off', label: 'خاموش' },
                ] as const
              ).map((item) => (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setAutoLockMinutes(item.id)}
                  className={`h-7.5 px-2.5 rounded-xl text-[12px] font-bold transition-colors ${
                    autoLockMinutes === item.id
                      ? 'bg-[#19B35B] text-white'
                      : 'bg-[#F3F4F6] dark:bg-[#1C221F] text-[#6B7280]'
                  }`}
                >
                  {item.label}
                </button>
              ))}
            </div>
          </div>

          <div className="pt-3 border-t border-[#ECEEF2] dark:border-white/[0.06] flex items-center justify-between">
            <span className="text-[14.5px] font-medium text-[#111827] dark:text-white">
              باز کردن با اثر انگشت / تشخیص چهره
            </span>
            <button
              type="button"
              onClick={() => {
                triggerHaptic('selection');
                const next = !biometricUnlock;
                setBiometricUnlock(next);
                onUpdateUser({ fingerprintEnabled: next });
              }}
              className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center ${
                biometricUnlock
                  ? 'bg-[#215928] dark:bg-[#A8E66B] justify-start'
                  : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
              }`}
            >
              <span className="w-5.5 h-5.5 rounded-full bg-white dark:bg-[#0B1F0E] shadow-xs" />
            </button>
          </div>
        </div>

        <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
          پین فعلی شما فعال است ({toPersianDigits(pinDigits)}). در صورت عدم استفاده از برنامه به مدت تعیین‌شده، پی‌بانک به صورت خودکار قفل می‌شود.
        </div>
      </div>
    );
  }

  // ============================================================================
  // 3. COMPLETE PASSKEYS MANAGEMENT SCREEN (sec_passkeys — Registered State)
  // ============================================================================
  if (subView === 'sec_passkeys') {
    return (
      <div className="pt-3 space-y-4 pb-6 relative">
        <div className="flex items-center justify-between px-1">
          <button
            type="button"
            onClick={() => setSubView('security')}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.07] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
            aria-label="بازگشت به حریم خصوصی و امنیت"
          >
            <ArrowRight className="w-5 h-5" />
          </button>
          <h2 className="text-[17px] font-extrabold text-[#111827] dark:text-white">
            کلیدهای عبور
          </h2>
          <div className="w-10" />
        </div>

        <div className="pt-2">
          <PasskeyCoinsIllustrationSvg />
        </div>

        <div className="text-center px-3 space-y-1.5">
          <h3 className="text-[18px] font-bold text-[#111827] dark:text-white">
            کلیدهای عبور ثبت‌شده شما
          </h3>
          <p className="text-[13px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
            با استفاده از کلید عبور، می‌توانید بدون نیاز به پیام (اس‌ام‌اس) یا گذرواژه، فقط با تشخیص چهره یا اثر انگشت وارد حساب پی‌بانک خود شوید.
          </p>
        </div>

        {/* Registered Passkeys List Card */}
        <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] divide-y divide-[#ECEEF2] dark:divide-white/[0.06]">
          {passkeysList.map((pk) => (
            <div
              key={pk.id}
              className="py-3.5 first:pt-1 flex items-center justify-between gap-3"
            >
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded-full bg-[#19B35B]/12 text-[#19B35B] flex items-center justify-center shrink-0">
                  <KeyRound className="w-5 h-5" />
                </div>
                <div>
                  <div className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                    {pk.name}
                  </div>
                  <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99]">
                    {pk.platform} · {pk.createdAt}
                  </div>
                </div>
              </div>

              <button
                type="button"
                onClick={() => {
                  const next = passkeysList.filter((item) => item.id !== pk.id);
                  setPasskeysList(next);
                  if (next.length === 0) {
                    setSubView('security');
                  }
                }}
                className="h-8 px-3 rounded-xl bg-[#EF4444]/10 text-[#EF4444] text-xs font-bold flex items-center gap-1"
              >
                <Trash2 className="w-3.5 h-3.5" />
                <span>حذف</span>
              </button>
            </div>
          ))}

          {/* Add New Passkey Row */}
          <button
            type="button"
            onClick={() => {
              const nextNum = passkeysList.length + 1;
              setPasskeysList((prev) => [
                ...prev,
                {
                  id: `pk-${Date.now()}`,
                  name:
                    nextNum === 1
                      ? 'کلید عبور iCloud Keychain'
                      : `کلید عبور دستگاه #${toPersianDigits(nextNum)}`,
                  platform: 'تشخیص چهره / بیومتریک',
                  createdAt: 'ایجاد شده امروز',
                },
              ]);
            }}
            className="w-full pt-3.5 pb-1 flex items-center gap-2.5 text-right text-[14.5px] font-bold text-[#16A34A] dark:text-[#22C55E]"
          >
            <Plus className="w-4.5 h-4.5" />
            <span>افزودن کلید عبور جدید</span>
          </button>
        </div>
      </div>
    );
  }

  // ============================================================================
  // 4. COMPLETE LOGIN EMAIL FLOW (sec_email)
  // ============================================================================
  if (subView === 'sec_email') {
    if (emailStage === 'manage' && securityEmail) {
      return (
        <div className="pt-3 space-y-3.5 pb-6">
          <div className="flex items-center justify-between px-1">
            <button
              type="button"
              onClick={() => setSubView('security')}
              className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.07] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
              aria-label="بازگشت به حریم خصوصی و امنیت"
            >
              <ArrowRight className="w-5 h-5" />
            </button>
            <h2 className="text-[17px] font-extrabold text-[#111827] dark:text-white">
              ایمیل ورود
            </h2>
            <div className="w-10" />
          </div>

          {emailSavedNotice && (
            <div className="rounded-2xl bg-[#16A34A]/10 border border-[#16A34A]/20 px-4 py-2.5 text-xs font-bold text-[#16A34A] dark:text-[#22C55E] text-center">
              {emailSavedNotice}
            </div>
          )}

          {/* Current Registered Email Card */}
          <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-2.5">
            <div className="flex items-center justify-between">
              <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                آدرس ایمیل فعلی
              </span>
              <span className="px-2.5 py-0.5 rounded-full bg-[#19B35B]/12 text-[#16A34A] text-[12px] font-bold">
                تأیید شده ✓
              </span>
            </div>
            <div
              className="text-[15.5px] font-bold font-mono-tabular text-[#111827] dark:text-white text-left"
              dir="ltr"
            >
              {securityEmail}
            </div>
          </div>

          {/* Actions Card (Change Email / Remove Email) */}
          <div className="bg-white dark:bg-[#141816] rounded-[22px] overflow-hidden border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] divide-y divide-[#ECEEF2] dark:divide-white/[0.06]">
            <button
              type="button"
              onClick={() => {
                setEmailInput('');
                setEmailError('');
                setEmailSavedNotice('');
                setEmailStage('enter_email');
              }}
              className="w-full px-5 py-4 text-right text-[15px] font-medium text-[#111827] dark:text-white block hover:bg-black/[0.015]"
            >
              تغییر آدرس ایمیل ورود
            </button>

            <button
              type="button"
              onClick={() => {
                setSecurityEmail('');
                setEmailInput('');
                setEmailSavedNotice('');
                setEmailStage('enter_email');
              }}
              className="w-full px-5 py-4 text-right text-[15px] font-medium text-[#EF4444] block hover:bg-black/[0.015]"
            >
              حذف ایمیل ورود
            </button>
          </div>

          <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
            هنگام ورود به حساب کاربری پی‌بانک در دستگاه جدید، کد تأیید ورود به این آدرس ایمیل ارسال می‌شود.
          </div>
        </div>
      );
    }

    if (emailStage === 'verify_code') {
      return (
        <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
          <div className="space-y-5">
            <div className="flex items-center justify-between">
              <button
                type="button"
                onClick={() => setEmailStage('enter_email')}
                className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
                aria-label="بازگشت"
              >
                <ArrowRight className="w-5.5 h-5.5" />
              </button>
              <h2 className="text-[16px] font-bold text-[#111827] dark:text-white">
                تأیید ایمیل
              </h2>
              <div className="w-10" />
            </div>

            <div className="text-center pt-3 space-y-2 px-3">
              <div className="mb-3">
                <EmailOtpVerificationIllustrationSvg />
              </div>
              <h3 className="text-[19px] font-bold text-[#111827] dark:text-white">
                کد تأیید را وارد کنید
              </h3>
              <p className="text-[13px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                ما یک کد ۵ رقمی به آدرس{' '}
                <span className="font-mono-tabular font-bold text-[#111827] dark:text-white" dir="ltr">
                  {emailInput}
                </span>{' '}
                ارسال کردیم.
              </p>
            </div>

            <div>
              <div
                dir="ltr"
                className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5"
              >
                <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                  کد ۵ رقمی
                </span>
                <input
                  type="text"
                  maxLength={5}
                  dir="ltr"
                  value={emailOtpInput}
                  onChange={(e) =>
                    setEmailOtpInput(e.target.value.replace(/\D/g, '').slice(0, 5))
                  }
                  placeholder="52914"
                  className="w-full text-center tracking-[0.35em] text-[18px] font-bold font-mono-tabular text-[#111827] dark:text-white bg-transparent focus:outline-none"
                />
              </div>
            </div>
          </div>

          <div className="mt-auto flex items-center justify-end pt-16 pb-1">
            <button
              type="button"
              onClick={() => {
                setSecurityEmail(emailInput.trim());
                setEmailSavedNotice('آدرس ایمیل ورود با موفقیت تغییر یافت ✓');
                setEmailStage('manage');
              }}
              aria-label="تأیید و ذخیره ایمیل"
              className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md active:scale-95 transition-transform"
            >
              <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
            </button>
          </div>
        </div>
      );
    }

    // Default / Unset or Changing Email Input ('enter_email')
    return (
      <div className="-mx-5 -mt-1 px-6 pt-4 pb-7 bg-white dark:bg-[#121218] flex-1 min-h-[calc(100dvh-4px)] flex flex-col justify-between">
        <div className="space-y-5">
          <div className="flex items-center justify-between">
            <button
              type="button"
              onClick={() => {
                if (securityEmail) {
                  setEmailStage('manage');
                } else {
                  setSubView('security');
                }
              }}
              className="w-10 h-10 rounded-full text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform"
              aria-label="بازگشت"
            >
              <ArrowRight className="w-5.5 h-5.5" />
            </button>
            <h2 className="text-[16px] font-bold text-[#111827] dark:text-white">
              {securityEmail ? 'تغییر ایمیل ورود' : 'تنظیم ایمیل ورود'}
            </h2>
            <div className="w-10" />
          </div>

          <div className="text-center pt-3 space-y-2 px-3">
            <div className="mb-3">
              <RecoveryEmailKeyIllustrationSvg />
            </div>
            <h3 className="text-[19px] font-bold text-[#111827] dark:text-white">
              {securityEmail ? 'ایمیل جدید خود را وارد کنید' : 'افزودن ایمیل ورود'}
            </h3>
            <p className="text-[13px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
              یک کد تأیید ۵ رقمی به این ایمیل ارسال خواهد شد تا به حساب پی‌بانک شما متصل شود.
            </p>
          </div>

          <div className="space-y-2">
            <div
              dir="ltr"
              className="relative rounded-[12px] border-[1.8px] border-[#19B35B] bg-white dark:bg-[#121218] px-4 py-3.5"
            >
              <span className="absolute -top-2.5 left-3.5 px-1.5 bg-white dark:bg-[#121218] text-[12px] font-medium text-[#19B35B]">
                ایمیل شما
              </span>
              <input
                type="email"
                dir="ltr"
                value={emailInput}
                onChange={(e) => {
                  setEmailInput(e.target.value);
                  setEmailError('');
                }}
                placeholder="yourname@gmail.com"
                className="w-full text-left text-[15px] font-medium font-mono-tabular text-[#111827] dark:text-white bg-transparent focus:outline-none placeholder:text-[#9CA3AF]"
              />
            </div>
            {emailError && (
              <p className="text-xs font-bold text-[#EF4444] text-center">
                {emailError}
              </p>
            )}
          </div>
        </div>

        <div className="mt-auto flex items-center justify-end pt-16 pb-1">
          <button
            type="button"
            onClick={() => {
              if (!emailInput.trim().includes('@')) {
                setEmailError('لطفاً یک آدرس ایمیل معتبر وارد کنید.');
                return;
              }
              setEmailOtpInput('52914');
              setEmailStage('verify_code');
            }}
            aria-label="ادامه و دریافت کد"
            className="w-14 h-14 rounded-full bg-[#19B35B] hover:bg-[#16A34A] text-white flex items-center justify-center shadow-md active:scale-95 transition-transform"
          >
            <ArrowLeft className="w-6 h-6" strokeWidth={2.4} />
          </button>
        </div>
      </div>
    );
  }

  // ============================================================================
  // 5. DEDICATED BLOCKED USERS SCREEN (sec_blocked — List + Contact Picker)
  // ============================================================================
  if (subView === 'sec_blocked') {
    return (
      <div className="pt-3 space-y-3.5 pb-6">
        <div className="flex items-center justify-between px-1">
          <button
            type="button"
            onClick={() => {
              if (showBlockUserPicker) {
                setShowBlockUserPicker(false);
              } else {
                setSubView('security');
              }
            }}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.07] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
            aria-label="بازگشت"
          >
            <ArrowRight className="w-5 h-5" />
          </button>
          <h2 className="text-[17px] font-extrabold text-[#111827] dark:text-white">
            {showBlockUserPicker ? 'انتخاب کاربر برای مسدود کردن' : 'کاربران مسدود'}
          </h2>
          <div className="w-10" />
        </div>

        {showBlockUserPicker ? (
          <div className="space-y-3.5">
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-3.5 border border-black/[0.03] dark:border-white/[0.07] flex items-center gap-2">
              <input
                type="text"
                value={newBlockedInput}
                onChange={(e) => setNewBlockedInput(e.target.value)}
                placeholder="نام، شماره موبایل یا @آیدی..."
                className="flex-1 h-9 px-3 rounded-xl bg-[#F3F4F6] dark:bg-[#1C221F] text-xs font-bold text-[#111827] dark:text-white focus:outline-none"
              />
              <button
                type="button"
                onClick={() => {
                  if (!newBlockedInput.trim()) return;
                  setBlockedUsers((prev) => [
                    ...prev,
                    {
                      id: `b-${Date.now()}`,
                      name: newBlockedInput.trim(),
                      phoneOrId: 'مسدود شده توسط شما',
                    },
                  ]);
                  setNewBlockedInput('');
                  setShowBlockUserPicker(false);
                }}
                className="h-9 px-3.5 rounded-xl bg-[#19B35B] text-white text-xs font-bold shrink-0"
              >
                افزودن
              </button>
            </div>

            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4 border border-black/[0.03] dark:border-white/[0.07] divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
              <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] pb-2">
                انتخاب از مخاطبین
              </div>
              {EXCEPTION_CONTACT_CANDIDATES.map((c) => {
                const alreadyBlocked = blockedUsers.some(
                  (u) => u.name === c.name
                );
                return (
                  <button
                    key={c.id}
                    type="button"
                    disabled={alreadyBlocked}
                    onClick={() => {
                      setBlockedUsers((prev) => [
                        ...prev,
                        { id: `b-${c.id}`, name: c.name, phoneOrId: c.phone },
                      ]);
                      setShowBlockUserPicker(false);
                    }}
                    className="w-full py-3 flex items-center justify-between text-right disabled:opacity-40"
                  >
                    <div>
                      <div className="text-[14.5px] font-medium text-[#111827] dark:text-white">
                        {c.name}
                      </div>
                      <div
                        className="text-[12px] font-mono-tabular text-[#6B7280]"
                        dir="ltr"
                      >
                        {c.phone}
                      </div>
                    </div>
                    <span className="text-xs font-bold text-[#EF4444]">
                      {alreadyBlocked ? 'مسدود شده' : 'مسدود کردن'}
                    </span>
                  </button>
                );
              })}
            </div>
          </div>
        ) : (
          <>
            {/* Top Action Row: مسدود کردن کاربر */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] px-5 py-1 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
              <button
                type="button"
                onClick={() => setShowBlockUserPicker(true)}
                className="w-full py-3.5 flex items-center gap-3 text-right text-[15px] font-medium text-[#16A34A] dark:text-[#22C55E]"
              >
                <Plus className="w-5 h-5" />
                <span>مسدود کردن کاربر</span>
              </button>
            </div>

            <p className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
              کاربران مسدود شده نمی‌توانند از طریق پی‌بانک برای شما درخواست وجه بفرستند یا اطلاعات پروفایل شما را ببینند.
            </p>

            {/* Blocked Users List */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4 border border-black/[0.03] dark:border-white/[0.07] divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
              {blockedUsers.length === 0 ? (
                <div className="py-6 text-center text-xs text-[#6B7280]">
                  هیچ کاربری در لیست مسدودها قرار ندارد.
                </div>
              ) : (
                blockedUsers.map((u) => (
                  <div
                    key={u.id}
                    className="py-3 first:pt-1 last:pb-1 flex items-center justify-between gap-3"
                  >
                    <div className="flex items-center gap-3">
                      <div className="w-10 h-10 rounded-full bg-[#EF4444]/12 text-[#EF4444] font-bold text-xs flex items-center justify-center">
                        {u.name.slice(0, 1)}
                      </div>
                      <div>
                        <div className="text-[14.5px] font-medium text-[#111827] dark:text-white">
                          {u.name}
                        </div>
                        <div
                          className="text-[12px] font-mono-tabular text-[#6B7280] dark:text-[#8E8E99]"
                          dir="ltr"
                        >
                          {u.phoneOrId}
                        </div>
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() =>
                        setBlockedUsers((prev) =>
                          prev.filter((item) => item.id !== u.id)
                        )
                      }
                      className="h-8 px-3 rounded-xl bg-[#EF4444]/10 text-[#EF4444] text-xs font-bold"
                    >
                      حذف مسدودیت
                    </button>
                  </div>
                ))
              )}
            </div>
          </>
        )}
      </div>
    );
  }

  // ============================================================================
  // 6A. DEDICATED PRIVACY EXCEPTIONS CONTACT PICKER (priv_exceptions)
  // ============================================================================
  if (subView === 'priv_exceptions') {
    const currentField = privacySettings[activePrivacyField];
    const selectedIds =
      activeExceptionMode === 'always'
        ? currentField.alwaysAllowIds
        : currentField.neverAllowIds;

    const allContacts = [
      ...EXCEPTION_CONTACT_CANDIDATES,
      ...customExceptionContacts,
    ];
    const filteredContacts = allContacts.filter(
      (c) =>
        !exceptionSearchQuery.trim() ||
        c.name.includes(exceptionSearchQuery.trim()) ||
        c.phone.includes(exceptionSearchQuery.trim())
    );

    const toggleExceptionContact = (contactId: string) => {
      setPrivacySettings((prev) => {
        const listKey =
          activeExceptionMode === 'always' ? 'alwaysAllowIds' : 'neverAllowIds';
        const existing = prev[activePrivacyField][listKey];
        const nextList = existing.includes(contactId)
          ? existing.filter((id) => id !== contactId)
          : [...existing, contactId];
        return {
          ...prev,
          [activePrivacyField]: {
            ...prev[activePrivacyField],
            [listKey]: nextList,
          },
        };
      });
    };

    const clearAllExceptions = () => {
      const listKey =
        activeExceptionMode === 'always' ? 'alwaysAllowIds' : 'neverAllowIds';
      setPrivacySettings((prev) => ({
        ...prev,
        [activePrivacyField]: {
          ...prev[activePrivacyField],
          [listKey]: [],
        },
      }));
    };

    return (
      <div className="pt-3 space-y-3.5 pb-8">
        <div className="flex items-center justify-between px-1">
          <button
            type="button"
            onClick={() => {
              setExceptionSearchQuery('');
              setSubView('priv_detail');
            }}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.07] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
            aria-label="بازگشت"
          >
            <ArrowRight className="w-5 h-5" />
          </button>
          <h2 className="text-[17px] font-extrabold text-[#111827] dark:text-white">
            {activeExceptionMode === 'always'
              ? 'همیشه اجازه داده شود'
              : 'هرگز اجازه داده نشود'}
          </h2>
          <button
            type="button"
            onClick={() => {
              setExceptionSearchQuery('');
              setSubView('priv_detail');
            }}
            className="h-10 px-4 rounded-full bg-[#19B35B] text-white text-xs font-bold shadow-2xs active:scale-95 transition-transform"
          >
            ذخیره ({toPersianDigits(selectedIds.length)})
          </button>
        </div>

        {/* Search & Add Custom User Bar */}
        <div className="bg-white dark:bg-[#141816] rounded-[22px] p-3 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] flex items-center gap-2">
          <input
            type="text"
            value={exceptionSearchQuery}
            onChange={(e) => setExceptionSearchQuery(e.target.value)}
            placeholder="جستجوی نام، شماره موبایل یا افزودن کاربر جدید..."
            className="flex-1 h-9 px-3 rounded-xl bg-[#F3F4F6] dark:bg-[#1C221F] text-xs font-medium text-[#111827] dark:text-white focus:outline-none"
          />
          {exceptionSearchQuery.trim() && filteredContacts.length === 0 && (
            <button
              type="button"
              onClick={() => {
                const newId = `c-custom-${Date.now()}`;
                const trimmed = exceptionSearchQuery.trim();
                setCustomExceptionContacts((prev) => [
                  ...prev,
                  {
                    id: newId,
                    name: trimmed,
                    phone: 'کاربر افزوده‌شده',
                  },
                ]);
                toggleExceptionContact(newId);
                setExceptionSearchQuery('');
              }}
              className="h-9 px-3 rounded-xl bg-[#19B35B] text-white text-xs font-bold shrink-0"
            >
              + افزودن
            </button>
          )}
        </div>

        <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
          {filteredContacts.map((contact) => {
            const isChecked = selectedIds.includes(contact.id);
            return (
              <button
                key={contact.id}
                type="button"
                onClick={() => toggleExceptionContact(contact.id)}
                className="w-full py-3.5 first:pt-1 last:pb-1 flex items-center justify-between text-right"
              >
                <div className="flex items-center gap-3">
                  <div
                    className={`w-10 h-10 rounded-full flex items-center justify-center font-bold text-xs shrink-0 transition-colors ${
                      isChecked
                        ? 'bg-[#19B35B]/15 text-[#16A34A] dark:text-[#22C55E]'
                        : 'bg-[#F3F4F6] dark:bg-[#1C221F] text-[#6B7280]'
                    }`}
                  >
                    {contact.name.slice(0, 1)}
                  </div>
                  <div>
                    <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                      {contact.name}
                    </div>
                    <div
                      className="text-[12px] font-mono-tabular text-[#6B7280]"
                      dir="ltr"
                    >
                      {contact.phone}
                    </div>
                  </div>
                </div>

                <span
                  className={`w-5.5 h-5.5 rounded-full border-2 flex items-center justify-center transition-colors ${
                    isChecked
                      ? 'border-[#19B35B] bg-[#19B35B] text-white'
                      : 'border-[#CBD5E1] dark:border-[#52525E]'
                  }`}
                >
                  {isChecked && <Check className="w-3.5 h-3.5" strokeWidth={3} />}
                </span>
              </button>
            );
          })}
        </div>

        {selectedIds.length > 0 && (
          <div className="bg-white dark:bg-[#141816] rounded-[22px] px-5 py-1 border border-black/[0.03] dark:border-white/[0.07]">
            <button
              type="button"
              onClick={clearAllExceptions}
              className="w-full py-3.5 flex items-center justify-between text-right text-[14.5px] font-bold text-[#EF4444]"
            >
              <span>حذف همه استثناها ({toPersianDigits(selectedIds.length)} کاربر)</span>
              <Trash2 className="w-4.5 h-4.5" />
            </button>
          </div>
        )}
      </div>
    );
  }

  // ============================================================================
  // 6B. DEDICATED PRIVACY DETAIL SUB-SCREEN (Exact Match to image_e3687d2f.png!)
  //     With Complete Multi-State Controls for Phone, LastSeen, Avatar, Birthdate, Bio!
  // ============================================================================
  if (subView === 'priv_detail') {
    const fieldMeta: Record<
      PrivacyFieldKey,
      {
        pageTitle: string;
        questionTitle: string;
        helperText: string;
      }
    > = {
      phone: {
        pageTitle: 'شماره موبایل',
        questionTitle: 'چه کسانی می‌توانند شماره موبایل مرا مشاهده کنند؟',
        helperText:
          'کاربرانی که شماره شما را به مخاطبین خود اضافه کنند، فقط در صورتی آن را در پی‌بانک می‌بینند که در مخاطبین شما باشند.',
      },
      lastSeen: {
        pageTitle: 'آخرین بازدید و آنلاین بودن',
        questionTitle: 'چه کسانی می‌توانند زمان آخرین بازدید مرا مشاهده کنند؟',
        helperText:
          'اگر زمان آخرین بازدید خود را مخفی کنید، زمان آخرین بازدید سایر کاربران را نیز نخواهید دید و به جای آن یک زمان تقریبی («به زودی» یا «در این هفته») نمایش داده می‌شود.',
      },
      avatar: {
        pageTitle: 'عکس‌های پروفایل',
        questionTitle: 'چه کسانی می‌توانند عکس‌های پروفایل مرا مشاهده کنند؟',
        helperText:
          'می‌توانید مشخص کنید چه کسانی تصویر پروفایل اصلی شما را ببینند و در صورت محدود کردن، یک تصویر عمومی مجزا برای سایر کاربران انتخاب نمایید.',
      },
      birthdate: {
        pageTitle: 'تاریخ تولد',
        questionTitle: 'چه کسانی می‌توانند تاریخ تولد مرا مشاهده کنند؟',
        helperText:
          'تاریخ تولد رسمی شما از تذکره الکترونیکی دریافت شده است؛ نمایش یا عدم نمایش آن و همچنین نمایش سال تولد در پروفایل کاملاً در اختیار شماست.',
      },
      bio: {
        pageTitle: 'بیوگرافی',
        questionTitle: 'چه کسانی می‌توانند بیوگرافی مرا مشاهده کنند؟',
        helperText:
          'می‌توانید مشخص کنید چه کسانی متن معرفی (بیوگرافی) شما را هنگام مشاهده پروفایل یا انتقال وجه ببینند.',
      },
    };

    const currentField = privacySettings[activePrivacyField];
    const meta = fieldMeta[activePrivacyField];
    const allContacts = [
      ...EXCEPTION_CONTACT_CANDIDATES,
      ...customExceptionContacts,
    ];
    const resolveContactNames = (ids: string[]) =>
      ids
        .map((id) => allContacts.find((c) => c.id === id)?.name)
        .filter(Boolean)
        .join('، ');

    return (
      <div className="pt-3 space-y-3.5 pb-8">
        {/* Top Header */}
        <div className="flex items-center justify-between px-1">
          <button
            type="button"
            onClick={() => {
              setShowPublicAvatarPicker(false);
              setSubView('security');
            }}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.07] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
            aria-label="بازگشت به حریم خصوصی و امنیت"
          >
            <ArrowRight className="w-5 h-5" />
          </button>
          <h2 className="text-[17px] font-extrabold text-[#111827] dark:text-white">
            {meta.pageTitle}
          </h2>
          <div className="w-10" />
        </div>

        {/* CARD 1: چه کسانی می‌توانند ... مشاهده کنند؟ (3 Radio Options — Exact Match to image_e3687d2f.png) */}
        <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
          <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2">
            {meta.questionTitle}
          </div>

          <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
            {(['همه', 'مخاطبین من', 'هیچ‌کس'] as const).map((option) => {
              const selected = currentField.whoCanSee === option;
              return (
                <button
                  key={option}
                  type="button"
                  onClick={() =>
                    setPrivacySettings((prev) => ({
                      ...prev,
                      [activePrivacyField]: {
                        ...prev[activePrivacyField],
                        whoCanSee: option,
                      },
                    }))
                  }
                  className="w-full py-3.5 first:pt-2.5 last:pb-1 flex items-center justify-between text-right"
                >
                  <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                    {option}
                  </span>

                  {/* Telegram-style Green Radio Circle on the Left */}
                  <span
                    className={`w-[21px] h-[21px] rounded-full border-2 flex items-center justify-center transition-colors ${
                      selected
                        ? 'border-[#19B35B]'
                        : 'border-[#9CA3AF] dark:border-[#52525E]'
                    }`}
                  >
                    {selected && (
                      <span className="w-2.5 h-2.5 rounded-full bg-[#19B35B]" />
                    )}
                  </span>
                </button>
              );
            })}
          </div>
        </div>

        {/* FIELD-SPECIFIC CARD 2A: Phone Number Discovery (Shown when Phone is 'مخاطبین من' or 'هیچ‌کس' — Matches image_e3687d2f.png!) */}
        {activePrivacyField === 'phone' && currentField.whoCanSee !== 'همه' && (
          <div className="space-y-2">
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
              <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2">
                چه کسانی می‌توانند مرا از طریق شماره‌ام پیدا کنند؟
              </div>

              <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                {(['همه', 'مخاطبین من'] as const).map((option) => {
                  const selected = privacySettings.phone.whoCanFind === option;
                  return (
                    <button
                      key={option}
                      type="button"
                      onClick={() =>
                        setPrivacySettings((prev) => ({
                          ...prev,
                          phone: {
                            ...prev.phone,
                            whoCanFind: option,
                          },
                        }))
                      }
                      className="w-full py-3.5 first:pt-2.5 last:pb-1 flex items-center justify-between text-right"
                    >
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        {option}
                      </span>
                      <span
                        className={`w-[21px] h-[21px] rounded-full border-2 flex items-center justify-center transition-colors ${
                          selected
                            ? 'border-[#19B35B]'
                            : 'border-[#9CA3AF] dark:border-[#52525E]'
                        }`}
                      >
                        {selected && (
                          <span className="w-2.5 h-2.5 rounded-full bg-[#19B35B]" />
                        )}
                      </span>
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
              {privacySettings.phone.whoCanFind === 'همه'
                ? 'افراد می‌توانند با جستجوی شماره موبایل شما در بخش انتقال وجه، نام و حساب پی‌بانک شما را پیدا کنند (حتی اگر شماره شما نمایش داده نشود).'
                : meta.helperText}
            </div>
          </div>
        )}

        {/* FIELD-SPECIFIC CARD 2B: Last Seen & Online Status Controls + Live Preview (For 'آخرین بازدید و آنلاین بودن') */}
        {activePrivacyField === 'lastSeen' && (
          <div className="space-y-2">
            {currentField.whoCanSee !== 'همه' && (
              <div className="bg-white dark:bg-[#141816] rounded-[22px] px-5 py-3.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] flex items-center justify-between gap-3">
                <div>
                  <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                    مخفی کردن وضعیت «آنلاین» و زمان مشاهده
                  </div>
                  <div className="text-[12px] text-[#6B7280] mt-0.5">
                    {privacySettings.lastSeen.hideOnlineStatus
                      ? 'نمایش به دیگران: «آخرین بازدید به زودی»'
                      : 'هنگام استفاده از برنامه، وضعیت «آنلاین» نمایش داده می‌شود'}
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() =>
                    setPrivacySettings((prev) => ({
                      ...prev,
                      lastSeen: {
                        ...prev.lastSeen,
                        hideOnlineStatus: !prev.lastSeen.hideOnlineStatus,
                      },
                    }))
                  }
                  className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                    privacySettings.lastSeen.hideOnlineStatus
                      ? 'bg-[#19B35B] justify-start'
                      : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                  }`}
                >
                  <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                </button>
              </div>
            )}

            {/* Live Status Preview Card */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] flex items-center justify-between">
              <div className="flex items-center gap-3">
                <UserAvatarRender
                  avatarId={user.avatarId}
                  customAvatarUrl={user.customAvatarUrl}
                  fallbackName={firstName}
                  sizeClass="w-10 h-10"
                />
                <div>
                  <div className="text-[14px] font-bold text-[#111827] dark:text-white">
                    {firstName} {lastName}
                  </div>
                  <div className="text-[12px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                    {currentField.whoCanSee === 'همه'
                      ? 'آنلاین · آخرین بازدید همین الان'
                      : privacySettings.lastSeen.hideOnlineStatus
                        ? 'آخرین بازدید به زودی'
                        : 'آنلاین (زمان دقیق فقط برای مجازها)'}
                  </div>
                </div>
              </div>
              <span className="px-2.5 py-1 rounded-full bg-[#F3F4F6] dark:bg-[#1C221F] text-[12px] font-bold text-[#6B7280]">
                پیش‌نمایش
              </span>
            </div>

            <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
              {meta.helperText}
            </div>
          </div>
        )}

        {/* FIELD-SPECIFIC CARD 2C: Bio Live Preview & Direct Edit (For 'بیوگرافی') */}
        {activePrivacyField === 'bio' && (
          <div className="space-y-2">
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                  متن بیوگرافی فعلی شما
                </span>
                <span className="text-[12px] font-mono-tabular text-[#6B7280]">
                  {toPersianDigits(Math.max(0, 70 - bioInput.length))} کاراکتر باقی‌مانده
                </span>
              </div>
              <input
                type="text"
                maxLength={70}
                value={bioInput}
                onChange={(e) => setBioInput(e.target.value)}
                placeholder="چند کلمه درباره خودتان بنویسید..."
                className="w-full text-[14.5px] font-medium text-[#111827] dark:text-white bg-[#F3F4F6] dark:bg-[#1C221F] rounded-xl px-3.5 py-2.5 focus:outline-none"
              />
            </div>

            <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
              {meta.helperText}
            </div>
          </div>
        )}

        {/* FIELD-SPECIFIC CARD 2D: Multi-State Public Profile Photo Manager (For 'عکس‌های پروفایل' when restricted) */}
        {activePrivacyField === 'avatar' && currentField.whoCanSee !== 'همه' && (
          <div className="space-y-2">
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-3">
              {/* State 1: Not yet set OR State 3: Already set */}
              {!privacySettings.avatar.hasPublicAvatar ? (
                <button
                  type="button"
                  onClick={() => setShowPublicAvatarPicker((v) => !v)}
                  className="w-full py-1.5 flex items-center justify-between text-right"
                >
                  <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-full bg-[#19B35B]/12 text-[#16A34A] dark:text-[#22C55E] flex items-center justify-center shrink-0">
                      <Camera className="w-5 h-5" />
                    </div>
                    <div>
                      <div className="text-[15px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                        تنظیم عکس پروفایل عمومی
                      </div>
                      <div className="text-[12px] text-[#6B7280]">
                        تصویری که به افراد خارج از لیست مجاز نمایش داده می‌شود
                      </div>
                    </div>
                  </div>
                  <ChevronLeft className="w-4 h-4 text-[#9CA3AF]" />
                </button>
              ) : (
                <div className="space-y-3">
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-3">
                      <UserAvatarRender
                        avatarId={privacySettings.avatar.publicAvatarId}
                        fallbackName={firstName}
                        sizeClass="w-12 h-12"
                      />
                      <div>
                        <div className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                          عکس پروفایل عمومی فعال است ✓
                        </div>
                        <div className="text-[12px] text-[#6B7280]">
                          افراد غیرمجاز این تصویر را به جای عکس اصلی شما می‌بینند
                        </div>
                      </div>
                    </div>
                  </div>

                  <div className="pt-2.5 border-t border-[#ECEEF2] dark:border-white/[0.06] flex items-center justify-between gap-2">
                    <button
                      type="button"
                      onClick={() => setShowPublicAvatarPicker((v) => !v)}
                      className="text-[13.5px] font-bold text-[#16A34A] dark:text-[#22C55E]"
                    >
                      تغییر عکس عمومی
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        setShowPublicAvatarPicker(false);
                        setPrivacySettings((prev) => ({
                          ...prev,
                          avatar: {
                            ...prev.avatar,
                            hasPublicAvatar: false,
                          },
                        }));
                      }}
                      className="text-[13.5px] font-bold text-[#EF4444]"
                    >
                      حذف عکس عمومی
                    </button>
                  </div>
                </div>
              )}

              {/* State 2: Selecting / Changing Public Avatar */}
              {showPublicAvatarPicker && (
                <div className="pt-3 border-t border-[#ECEEF2] dark:border-white/[0.06] space-y-2.5">
                  <div className="text-[12.5px] font-bold text-[#111827] dark:text-white">
                    نمایش حرف اول نام به عنوان تصویر عمومی:
                  </div>
                  <button
                    type="button"
                    onClick={() => {
                      setPrivacySettings((prev) => ({
                        ...prev,
                        avatar: {
                          ...prev.avatar,
                          hasPublicAvatar: true,
                          publicAvatarId: 'monogram',
                        },
                      }));
                      setShowPublicAvatarPicker(false);
                    }}
                    className="w-full p-3 rounded-2xl border border-[#19B35B] bg-[#19B35B]/8 flex items-center justify-between transition-all"
                  >
                    <div className="flex items-center gap-2.5">
                      <UserAvatarRender
                        fallbackName={firstName}
                        sizeClass="w-10 h-10"
                      />
                      <span className="text-[12px] font-bold text-[#111827] dark:text-white">
                        حرف اول نام ({(firstName || 'U').trim().charAt(0).toUpperCase()})
                      </span>
                    </div>
                    <span className="text-[12px] font-extrabold text-[#19B35B]">
                      فعال‌سازی
                    </span>
                  </button>
                </div>
              )}
            </div>

            <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
              {meta.helperText}
            </div>
          </div>
        )}

        {/* FIELD-SPECIFIC CARD 2E: Birthdate Year Visibility & Live Profile Preview (For 'تاریخ تولد') */}
        {activePrivacyField === 'birthdate' && (
          <div className="space-y-2">
            <div className="bg-white dark:bg-[#141816] rounded-[22px] px-5 py-3.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] flex items-center justify-between">
              <div>
                <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                  نمایش سال تولد در پروفایل
                </div>
                <div className="text-[12px] text-[#6B7280] mt-0.5">
                  {privacySettings.birthdate.showBirthYear
                    ? 'نمایش کامل: ۲۴ ثور ۱۳۷۶ (۲۹ ساله)'
                    : 'نمایش بدون سال: ۲۴ ثور'}
                </div>
              </div>
              <button
                type="button"
                onClick={() =>
                  setPrivacySettings((prev) => ({
                    ...prev,
                    birthdate: {
                      ...prev.birthdate,
                      showBirthYear: !prev.birthdate.showBirthYear,
                    },
                  }))
                }
                className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center ${
                  privacySettings.birthdate.showBirthYear
                    ? 'bg-[#19B35B] justify-start'
                    : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                }`}
              >
                <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
              </button>
            </div>

            <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
              {meta.helperText}
            </div>
          </div>
        )}

        {((activePrivacyField === 'phone' && currentField.whoCanSee === 'همه') ||
          (activePrivacyField === 'avatar' && currentField.whoCanSee === 'همه')) && (
          <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
            {meta.helperText}
          </div>
        )}

        {/* CARD 3: افزودن استثناها (Exact Match to Bottom Card of image_e3687d2f.png!) */}
        <div className="space-y-2">
          <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
            <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2">
              افزودن استثناها
            </div>

            <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
              {currentField.whoCanSee !== 'همه' && (
                <button
                  type="button"
                  onClick={() => {
                    setActiveExceptionMode('always');
                    setSubView('priv_exceptions');
                  }}
                  className="w-full py-3 first:pt-2 last:pb-1 flex items-center justify-between text-right"
                >
                  <div>
                    <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                      همیشه اجازه داده شود
                    </div>
                    {currentField.alwaysAllowIds.length > 0 && (
                      <div className="text-[12px] text-[#6B7280] mt-0.5">
                        {resolveContactNames(currentField.alwaysAllowIds)}
                      </div>
                    )}
                  </div>
                  <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E] shrink-0">
                    {currentField.alwaysAllowIds.length > 0
                      ? `${toPersianDigits(currentField.alwaysAllowIds.length)} کاربر`
                      : 'افزودن'}
                  </span>
                </button>
              )}

              {currentField.whoCanSee !== 'هیچ‌کس' && (
                <button
                  type="button"
                  onClick={() => {
                    setActiveExceptionMode('never');
                    setSubView('priv_exceptions');
                  }}
                  className="w-full py-3 first:pt-2 last:pb-1 flex items-center justify-between text-right"
                >
                  <div>
                    <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                      هرگز اجازه داده نشود
                    </div>
                    {currentField.neverAllowIds.length > 0 && (
                      <div className="text-[12px] text-[#6B7280] mt-0.5">
                        {resolveContactNames(currentField.neverAllowIds)}
                      </div>
                    )}
                  </div>
                  <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E] shrink-0">
                    {currentField.neverAllowIds.length > 0
                      ? `${toPersianDigits(currentField.neverAllowIds.length)} کاربر`
                      : 'افزودن'}
                  </span>
                </button>
              )}
            </div>
          </div>

          <div className="px-3 text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-[1.7]">
            می‌توانید کاربران یا گروه‌هایی که نمی‌خواهید از تنظیمات بالا پیروی کنند را به عنوان استثنا اضافه کنید.
          </div>
        </div>
      </div>
    );
  }

  // ============================================================================
  // DEDICATED USERNAME EDIT SCREEN (Matches Telegram 'نام کاربری' Reference)
  // ============================================================================
  if (subView === 'username_edit') {
    const cleanHandle = (usernameInput || user.username || 'yousef_af')
      .trim()
      .replace(/^@/, '')
      .toLowerCase();

    return (
      <div className="pt-3 space-y-4">
        <div className="flex items-center justify-between px-1">
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setUsernameError('');
              setSubView('account');
            }}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center active:scale-95 transition-transform"
            aria-label="بازگشت به حساب کاربری"
          >
            <ArrowRight className="w-5 h-5" />
          </button>

          <h2 className="text-[17px] font-black text-[#111512] dark:text-[#F3F5F2]">
            نام کاربری
          </h2>

          <button
            type="button"
            onClick={() => {
              triggerHaptic('success');
              handleSaveUsername();
            }}
            className="h-10 px-4 rounded-full pbank-btn-primary text-[12.5px] font-black active:scale-95 transition-transform"
          >
            ذخیره
          </button>
        </div>

        <div className="pbank-surface-card rounded-[24px] p-4.5 space-y-3">
          <div className="flex items-center justify-between">
            <span className="text-[13px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
              تنظیم نام کاربری
            </span>
            <span className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B]">
              {cleanHandle.length >= 5 ? 'آزاد و قابل ثبت ✓' : 'حداقل ۵ حرف'}
            </span>
          </div>

          <div
            className="flex items-center justify-between gap-2 pt-1 pb-2 border-b border-[#ECEEEB] dark:border-[#202723]"
            dir="ltr"
          >
            <span className="text-[15px] font-bold text-[#505A53] dark:text-[#9EA9A1] select-none">
              pbank.af/
            </span>
            <input
              type="text"
              value={usernameInput}
              onChange={(e) => {
                setUsernameInput(e.target.value.replace(/[^a-zA-Z0-9_]/g, ''));
                setUsernameError('');
              }}
              placeholder="username"
              className="flex-1 text-right text-[15px] font-bold font-mono-tabular text-[#111512] dark:text-[#F3F5F2] bg-transparent focus:outline-none"
            />
          </div>

          {/* Direct Copy Payment Link Action */}
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              if (navigator.clipboard) {
                navigator.clipboard
                  .writeText(`https://pbank.af/${cleanHandle}`)
                  .catch(() => {});
              }
              setCopiedUsernameLink(true);
              setTimeout(() => setCopiedUsernameLink(false), 2000);
            }}
            className="w-full py-2.5 px-3.5 rounded-2xl bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-between text-[12.5px] font-bold text-[#111512] dark:text-[#F3F5F2] active:scale-[0.99] transition-all"
          >
            <span className="font-mono-tabular text-[#215928] dark:text-[#A8E66B]" dir="ltr">
              pbank.af/{cleanHandle}
            </span>
            <span className="inline-flex items-center gap-1.5 text-[#215928] dark:text-[#A8E66B]">
              {copiedUsernameLink ? (
                <>
                  <Check className="w-3.5 h-3.5" />
                  <span>لینک کپی شد</span>
                </>
              ) : (
                <>
                  <Copy className="w-3.5 h-3.5" />
                  <span>کپی لینک دریافت پول</span>
                </>
              )}
            </span>
          </button>

          {usernameError && (
            <p className="text-[12px] font-bold text-[#B91C1C] dark:text-[#F87171] pt-1">
              {usernameError}
            </p>
          )}
        </div>

        <div className="px-2 space-y-3 text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
          <p>
            شما می‌توانید در <span className="font-bold text-[#111512] dark:text-[#F3F5F2]">پی‌بانک</span> برای خود یک نام کاربری انتخاب کنید. با این کار، افراد می‌توانند بدون نیاز به شماره موبایل یا شماره حساب شما، با استفاده از این نام کاربری شما را پیدا کرده و برایتان فوری پول ارسال کنند.
          </p>
          <p>
            شما می‌توانید از کاراکترهای <span className="font-mono-tabular font-bold" dir="ltr">a–z</span>، <span className="font-mono-tabular font-bold" dir="ltr">0–9</span> و زیرخط استفاده کنید. حداقل طول مجاز ۵ کاراکتر است.
          </p>
        </div>
      </div>
    );
  }

  // ============================================================================
  // DEDICATED ACCOUNT SCREEN (Matches Telegram 'حساب کاربری' Reference)
  // ============================================================================
  if (subView === 'account') {
    const remainingBioChars = Math.max(0, 70 - bioInput.length);
    const fullAccountShareText = `مشخصات حساب رسمی پی‌بانک (افغانی)\nصاحب حساب: ${firstName} ${lastName}\nشماره حساب (IBAN): ${ibanNumber}\nشناسه پی‌بانک: @${user.username || 'yousef_af'}\nشماره موبایل: ${formattedPhone}`;

    return (
      <div className="pt-3 space-y-3.5 pb-6">
        <div className="flex items-center justify-between px-1">
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setSubView('main');
            }}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center active:scale-95 transition-transform"
            aria-label="بازگشت به حساب من"
          >
            <ArrowRight className="w-5 h-5" />
          </button>

          <h2 className="text-[17px] font-black text-[#111512] dark:text-[#F3F5F2]">
            حساب کاربری
          </h2>

          <button
            type="button"
            onClick={() => {
              triggerHaptic('success');
              onUpdateUser({ bio: bioInput.trim() });
              setSavedToast(true);
              setTimeout(() => setSavedToast(false), 1600);
            }}
            className="h-10 px-4 rounded-full pbank-btn-primary text-[12.5px] font-black active:scale-95 transition-transform"
          >
            {savedToast ? 'ذخیره شد ✓' : 'ذخیره'}
          </button>
        </div>

        {/* CARD 1: نام شما (First Name & Last Name — Auto-populated from e-Tazkira & Read-Only) */}
        <div className="pbank-surface-card rounded-[24px] p-4.5 space-y-3">
          <div className="flex items-center justify-between gap-2">
            <span className="text-[13px] font-extrabold text-[#215928] dark:text-[#A8E66B] whitespace-nowrap">
              نام صاحب حساب
            </span>
            <span className="inline-flex items-center gap-1 text-[12px] font-semibold text-[#505A53] dark:text-[#9EA9A1] whitespace-nowrap shrink-0">
              <Lock className="w-3.5 h-3.5 shrink-0" />
              <span>
                {user.isKycVerified
                  ? 'تأییدشده با تذکره'
                  : 'نیازمند تأیید تذکره'}
              </span>
            </span>
          </div>

          <div className="divide-y divide-[#ECEEEB] dark:divide-[#202723]">
            <div className="py-3 flex items-center justify-between">
              <span className="text-[13.5px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
                {user.isKycVerified ? 'نام' : 'شناسه موقت'}
              </span>
              <span
                dir={user.isKycVerified ? 'rtl' : 'ltr'}
                className="text-[15px] font-bold font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
              >
                {firstName}
              </span>
            </div>

            <div className="pt-3 pb-1 flex items-center justify-between">
              <span className="text-[13.5px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
                نام خانوادگی
              </span>
              <span className="text-[15px] font-bold text-[#111512] dark:text-[#F3F5F2]">
                {user.isKycVerified ? lastName : 'پس از تأیید تذکره ثبت می‌شود'}
              </span>
            </div>
          </div>

          {!user.isKycVerified && (
            <button
              type="button"
              onClick={handleInstantTazkiraVerify}
              className="w-full min-h-[48px] rounded-full pbank-btn-primary text-[13.5px] font-extrabold flex items-center justify-center gap-2"
            >
              <ShieldCheck className="w-4.5 h-4.5" />
              <span>تأیید هویت با تذکره الکترونیکی</span>
            </button>
          )}
        </div>

        {/* CARD 2: بیوگرافی شما (Refined Personal Bio + Natural Description) */}
        <div className="space-y-1.5">
          <div className="pbank-surface-card rounded-[24px] p-4 flex items-center justify-between gap-3">
            <input
              type="text"
              maxLength={70}
              value={bioInput}
              onChange={(e) => setBioInput(e.target.value)}
              placeholder="بیوگرافی شما..."
              className="flex-1 text-[14.5px] font-medium text-[#111512] dark:text-[#F3F5F2] bg-transparent focus:outline-none"
            />
            <span className="text-[12px] font-mono-tabular font-semibold text-[#505A53] dark:text-[#9EA9A1] shrink-0">
              {toPersianDigits(remainingBioChars)}
            </span>
          </div>
          <div className="px-3 text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
            می‌توانید یک جمله کوتاه درباره شخصیت، دیدگاه یا حرفه خودتان بنویسید و دکمه «ذخیره» را بزنید.
          </div>
        </div>

        {/* CARD 3: اطلاعات شما */}
        <div className="space-y-2">
          <div className="pbank-surface-card rounded-[24px] p-4.5">
            <div className="flex items-center justify-between mb-2">
              <span className="text-[13px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                اطلاعات حساب و هویت
              </span>
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setShowAccountCertificateSheet(true);
                }}
                className="inline-flex items-center gap-1 text-[12px] font-extrabold text-[#215928] dark:text-[#A8E66B] hover:opacity-80"
              >
                <FileText className="w-3.5 h-3.5" />
                <span>گواهی رسمی حساب</span>
              </button>
            </div>

            <div className="divide-y divide-[#ECEEEB] dark:divide-[#202723]">
              <div className="py-3 flex items-center justify-between gap-3.5">
                <div className="flex items-center gap-3.5 min-w-0">
                  <div className="w-10 h-10 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
                    <Phone className="w-4.5 h-4.5" strokeWidth={2} />
                  </div>
                  <div className="min-w-0">
                    <div
                      className="text-[14.5px] font-bold font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                      dir="ltr"
                    >
                      {formattedPhone}
                    </div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                      شماره موبایل ثبت‌شده
                    </div>
                  </div>
                </div>
                <Lock className="w-4 h-4 text-[#66716A] shrink-0" />
              </div>

              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setSubView('username_edit');
                }}
                className="w-full py-3 flex items-center justify-between gap-3.5 text-right active:opacity-80"
              >
                <div className="flex items-center gap-3.5 min-w-0">
                  <div className="w-10 h-10 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shrink-0">
                    <AtSign className="w-4.5 h-4.5" strokeWidth={2} />
                  </div>
                  <div className="min-w-0">
                    <div
                      className="text-[14.5px] font-bold font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                      dir="ltr"
                    >
                      @{user.username || 'yousef_af'}
                    </div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                      نام کاربری و لینک دریافت پول
                    </div>
                  </div>
                </div>
                <ChevronLeft className="w-4 h-4 text-[#66716A] shrink-0" />
              </button>

              <div className="py-3 flex items-center justify-between gap-3.5">
                <div className="flex items-center gap-3.5 min-w-0">
                  <div className="w-10 h-10 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shrink-0">
                    <Cake className="w-4.5 h-4.5" strokeWidth={2} />
                  </div>
                  <div className="min-w-0">
                    <div className="text-[14.5px] font-bold text-[#111512] dark:text-[#F3F5F2]">
                      {birthDateFa}
                    </div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                      تاریخ تولد (استخراج‌شده از تذکره)
                    </div>
                  </div>
                </div>
                <Lock className="w-4 h-4 text-[#66716A] shrink-0" />
              </div>

              <div className="py-3 flex items-center justify-between gap-3.5">
                <div className="flex items-center gap-3.5 min-w-0">
                  <div className="w-10 h-10 rounded-2xl bg-[#111512] dark:bg-[#A8E66B] text-[#A8E66B] dark:text-[#0B1F0E] flex items-center justify-center shrink-0">
                    <Landmark className="w-4.5 h-4.5" strokeWidth={2} />
                  </div>
                  <div className="min-w-0">
                    <div
                      className="text-[13px] font-bold font-mono-tabular text-[#111512] dark:text-[#F3F5F2] truncate"
                      dir="ltr"
                    >
                      {ibanNumber}
                    </div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                      شماره حساب افغانی (IBAN)
                    </div>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('selection');
                    handleCopyIban();
                  }}
                  className="h-8.5 px-3 rounded-xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[12px] font-extrabold text-[#215928] dark:text-[#A8E66B] flex items-center gap-1 shrink-0 active:scale-95 transition-transform"
                >
                  {copiedIban ? (
                    <>
                      <Check className="w-3.5 h-3.5" />
                      <span>کپی شد</span>
                    </>
                  ) : (
                    <>
                      <Copy className="w-3.5 h-3.5" />
                      <span>کپی</span>
                    </>
                  )}
                </button>
              </div>

              <div className="pt-3 pb-1 flex items-center justify-between gap-3.5">
                <div className="flex items-center gap-3.5 min-w-0">
                  <div className="w-10 h-10 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
                    <ShieldCheck className="w-4.5 h-4.5" strokeWidth={2} />
                  </div>
                  <div className="min-w-0">
                    <div
                      className="text-[13.5px] font-bold font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                      dir="ltr"
                    >
                      {toPersianDigits(tazkiraNumber)}
                    </div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1]">
                      شماره تذکره الکترونیکی (e-Tazkira)
                    </div>
                  </div>
                </div>
                <Lock className="w-4 h-4 text-[#66716A] shrink-0" />
              </div>
            </div>

            {/* 2-Column Account Share & Official IBAN Certificate Actions */}
            <div className="grid grid-cols-2 gap-2 pt-3.5 mt-3 border-t border-[#ECEEEB] dark:border-[#202723]">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  if (navigator.clipboard) {
                    navigator.clipboard.writeText(fullAccountShareText).catch(() => {});
                  }
                  setCopiedAccountSummary(true);
                  setTimeout(() => setCopiedAccountSummary(false), 2200);
                }}
                className="h-11 rounded-2xl bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] text-[12.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center gap-1.5 active:scale-[0.98] transition-all"
              >
                <Share2 className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
                <span>
                  {copiedAccountSummary ? 'مشخصات کپی شد ✓' : 'کپی مشخصات حساب'}
                </span>
              </button>

              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setShowAccountCertificateSheet(true);
                }}
                className="h-11 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[12.5px] font-extrabold text-[#215928] dark:text-[#A8E66B] flex items-center justify-center gap-1.5 active:scale-[0.98] transition-all"
              >
                <FileText className="w-4 h-4" />
                <span>گواهی شماره حساب</span>
              </button>
            </div>
          </div>

          <div className="px-3 text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
            در قسمت{' '}
            <button
              type="button"
              onClick={() => {
                setActivePrivacyField('birthdate');
                setSubView('priv_detail');
              }}
              className="font-extrabold text-[#215928] dark:text-[#A8E66B]"
            >
              تنظیمات حریم خصوصی
            </button>{' '}
            انتخاب کنید که چه کسانی بتوانند تاریخ تولد و بیوگرافی شما را ببینند.
          </div>
        </div>

        {/* OFFICIAL IBAN & ACCOUNT CERTIFICATE BOTTOM SHEET */}
        {showAccountCertificateSheet && (
          <div
            role="dialog"
            aria-modal="true"
            aria-label="گواهی رسمی شماره حساب پی‌بانک"
            className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
            onClick={() => setShowAccountCertificateSheet(false)}
          >
            <div
              onClick={(e) => e.stopPropagation()}
              className="w-full max-w-[420px] rounded-t-[28px] bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] px-5 pt-4 pb-8 space-y-4 shadow-2xl"
            >
              <div className="flex items-center justify-between">
                <button
                  type="button"
                  onClick={() => setShowAccountCertificateSheet(false)}
                  className="w-8 h-8 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1]"
                  aria-label="بستن"
                >
                  <X className="w-4 h-4" />
                </button>
                <div className="w-10 h-1 rounded-full bg-[#DCE0DA] dark:bg-[#272F2A]" />
                <div className="w-8" />
              </div>

              {/* Brushed Platinum Official Certificate Card */}
              <div className="pbank-platinum-card rounded-[22px] p-4.5 text-[#F3F5F2] space-y-3.5">
                <div className="flex items-center justify-between gap-2 border-b border-white/15 pb-3">
                  <div className="flex items-center gap-2.5 min-w-0">
                    <div className="w-9 h-9 rounded-xl bg-[#A8E66B]/18 border border-[#A8E66B]/35 text-[#A8E66B] font-black text-[15px] flex items-center justify-center shrink-0">
                      P
                    </div>
                    <div className="min-w-0">
                      <div className="text-[14px] font-black truncate">
                        گواهی رسمی حساب بانکی
                      </div>
                      <div className="text-[12px] text-[#9EA9A1] truncate">
                        پیشگام بانک افغانستان · IBAN رسمی
                      </div>
                    </div>
                  </div>
                  <span className="px-2.5 py-1 rounded-full bg-[#A8E66B]/18 text-[#A8E66B] text-[12px] font-extrabold whitespace-nowrap shrink-0">
                    معتبر ✓
                  </span>
                </div>

                <div className="space-y-2 text-[13px]">
                  <div className="flex items-center justify-between">
                    <span className="text-[#9EA9A1]">صاحب حساب:</span>
                    <span className="font-bold text-white">
                      {firstName} {lastName}
                    </span>
                  </div>
                  <div className="flex items-center justify-between">
                    <span className="text-[#9EA9A1]">واحد پول و نوع حساب:</span>
                    <span className="font-bold text-white">
                      حساب جاری افغانی (AFN)
                    </span>
                  </div>
                  <div className="flex items-center justify-between">
                    <span className="text-[#9EA9A1]">شناسه دریافت فوری:</span>
                    <span className="font-mono-tabular font-bold text-[#A8E66B]" dir="ltr">
                      @{user.username || 'yousef_af'}
                    </span>
                  </div>
                  <div className="pt-2 border-t border-white/12 space-y-1">
                    <div className="text-[12px] text-[#9EA9A1]">
                      شماره حساب استاندارد بانکی (IBAN):
                    </div>
                    <div
                      className="text-[14px] font-mono-tabular font-black tracking-wider text-left text-[#A8E66B]"
                      dir="ltr"
                    >
                      {ibanNumber}
                    </div>
                  </div>
                </div>
              </div>

              <div className="grid grid-cols-2 gap-2.5">
                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('success');
                    if (navigator.clipboard) {
                      navigator.clipboard.writeText(fullAccountShareText).catch(() => {});
                    }
                    setCopiedAccountSummary(true);
                    setTimeout(() => setCopiedAccountSummary(false), 2200);
                  }}
                  className="h-12 rounded-full pbank-btn-primary text-[13.5px] font-black flex items-center justify-center gap-1.5"
                >
                  <Copy className="w-4 h-4" />
                  <span>
                    {copiedAccountSummary ? 'کپی شد ✓' : 'کپی متن گواهی'}
                  </span>
                </button>

                <button
                  type="button"
                  onClick={() => {
                    setShowAccountCertificateSheet(false);
                    if (onOpenQr) onOpenQr();
                  }}
                  className="h-12 rounded-full pbank-btn-secondary text-[13.5px] font-extrabold flex items-center justify-center gap-1.5"
                >
                  <QrCode className="w-4 h-4" />
                  <span>نمایش کد QR</span>
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    );
  }

  // ============================================================================
  // SUB-VIEW SCREENS (Security Main, KYC, Cards, Appearance, Notifications, Devices, Language, Premium, FAQ)
  // ============================================================================
  if (subView !== 'main') {
    const titles: Record<
      Exclude<
        ProfileSubView,
        | 'main'
        | 'account'
        | 'username_edit'
        | 'sec_2fa'
        | 'sec_passcode'
        | 'sec_passkeys'
        | 'sec_email'
        | 'sec_blocked'
        | 'priv_detail'
        | 'priv_exceptions'
      >,
      string
    > = {
      kyc: 'وضعیت احراز هویت',
      cards: 'کارت‌ها و سقف تراکنش',
      security: 'حریم خصوصی و امنیت',
      appearance: 'تنظیمات ظاهر',
      notifications: 'اعلان‌ها و صداها',
      notif_history: 'تاریخچه اعلان‌ها',
      devices: 'دستگاه‌ها',
      language: 'زبان و فرمت نمایش',
      premium: 'پی‌بانک پریمیوم',
      support: 'پشتیبانی ۲۴ ساعته',
      support_chat: 'گفتگوی آنلاین پشتیبانی',
      faq: 'پرسش‌های متداول',
    };

    return (
      <div className="pt-3 pb-8 space-y-3.5 relative">
        {/* Minimal Sub-View Header */}
        <div className="flex items-center justify-between px-1">
          <button
            type="button"
            onClick={() => {
              if (subView === 'notif_history') {
                setSubView('notifications');
              } else if (subView === 'support_chat') {
                setSubView('support');
              } else {
                setSubView('main');
              }
            }}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.07] text-[#111827] dark:text-white flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
            aria-label="بازگشت"
          >
            <ArrowRight className="w-5 h-5" />
          </button>
          <h2 className="text-[17px] font-extrabold text-[#111827] dark:text-white">
            {titles[subView]}
          </h2>
          <div className="w-10" />
        </div>

        {/* ========================================================================
            PRIVACY & SECURITY MAIN LIST (Exact Match to image_702787e1.png!)
           ======================================================================== */}
        {subView === 'security' && (
          <div className="space-y-3.5 pb-4">
            {/* CARD 1: امنیت (Exact Telegram Layout & Indented Dividers) */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  امنیت
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  {/* 1. تأیید دو مرحله‌ای */}
                  <button
                    type="button"
                    onClick={() => {
                      setTwoFactorPasswordInput('');
                      setTwoFactorBanner('');
                      setTwoFactorStage(twoFactorEnabled ? 'verify_pw' : 'unset');
                      setSubView('sec_2fa');
                    }}
                    className="w-full py-3.5 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5">
                      <ShieldCheck
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        تأیید دو مرحله‌ای
                      </span>
                    </div>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {twoFactorEnabled ? 'فعال' : 'غیرفعال'}
                    </span>
                  </button>

                  {/* 2. قفل با گذرواژه */}
                  <button
                    type="button"
                    onClick={() => {
                      setPasscodeBanner('');
                      setPasscodeStage(pinCodeLock ? 'manage' : 'unset');
                      setSubView('sec_passcode');
                    }}
                    className="w-full py-3.5 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5">
                      <Lock
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        قفل با گذرواژه
                      </span>
                    </div>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {pinCodeLock ? 'فعال' : 'غیرفعال'}
                    </span>
                  </button>

                  {/* 3. کلیدهای عبور */}
                  <button
                    type="button"
                    onClick={() => {
                      if (passkeysList.length === 0) {
                        setIsPasskeySheetOpen(true);
                      } else {
                        setSubView('sec_passkeys');
                      }
                    }}
                    className="w-full py-3.5 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5">
                      <KeyRound
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        کلیدهای عبور
                      </span>
                    </div>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {passkeysList.length > 0
                        ? `${toPersianDigits(passkeysList.length)} فعال`
                        : 'غیرفعال'}
                    </span>
                  </button>

                  {/* 4. ایمیل ورود */}
                  <button
                    type="button"
                    onClick={() => {
                      setEmailInput(securityEmail);
                      setEmailSavedNotice('');
                      setEmailStage(securityEmail ? 'manage' : 'enter_email');
                      setSubView('sec_email');
                    }}
                    className="w-full py-3.5 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5">
                      <Mail
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        ایمیل ورود
                      </span>
                    </div>
                    <span
                      className="text-[14px] font-medium font-mono-tabular text-[#16A34A] dark:text-[#22C55E]"
                      dir="ltr"
                    >
                      {maskEmail(securityEmail)}
                    </span>
                  </button>

                  {/* 5. کاربران مسدود */}
                  <button
                    type="button"
                    onClick={() => {
                      setShowBlockUserPicker(false);
                      setSubView('sec_blocked');
                    }}
                    className="w-full py-3.5 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5">
                      <Hand
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        کاربران مسدود
                      </span>
                    </div>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {blockedUsers.length > 0
                        ? toPersianDigits(blockedUsers.length)
                        : 'هیچ‌کس'}
                    </span>
                  </button>

                  {/* 6. دستگاه‌ها */}
                  <button
                    type="button"
                    onClick={() => setSubView('devices')}
                    className="w-full pt-3.5 pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5">
                      <Laptop
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        دستگاه‌ها
                      </span>
                    </div>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {toPersianDigits(1 + activeSessions.length)}
                    </span>
                  </button>
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                لیست دستگاه‌هایی که در آن‌ها داخل حساب کاربری پی‌بانک خود هستید را بررسی کنید.
              </div>
            </div>

            {/* CARD 2: حریم خصوصی (Exact Match to image_702787e1.png!) */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  حریم خصوصی
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  {(
                    [
                      { key: 'phone', label: 'شماره موبایل' },
                      { key: 'lastSeen', label: 'آخرین بازدید و آنلاین بودن' },
                      { key: 'avatar', label: 'عکس‌های پروفایل' },
                      { key: 'birthdate', label: 'تاریخ تولد' },
                      { key: 'bio', label: 'بیوگرافی' },
                    ] as const
                  ).map((row) => (
                    <button
                      key={row.key}
                      type="button"
                      onClick={() => {
                        triggerHaptic('selection');
                        setActivePrivacyField(row.key);
                        setSubView('priv_detail');
                      }}
                      className="w-full py-3.5 first:pt-2.5 last:pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                    >
                      <span className="text-[15px] font-medium text-[#111512] dark:text-[#F3F5F2]">
                        {row.label}
                      </span>
                      <span className="text-[14px] font-bold text-[#215928] dark:text-[#A8E66B]">
                        {formatPrivacySummary(row.key)}
                      </span>
                    </button>
                  ))}
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                مشخص کنید چه کسانی می‌توانند اطلاعات پروفایل شما را ببینند یا از طریق شماره موبایل شما را پیدا کنند.
              </div>
            </div>

            {/* CARD 3: محافظت از اطلاعات مالی و صفحه (Banking Privacy) */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#215928] dark:text-[#A8E66B] mb-1.5">
                  محافظت از اطلاعات مالی
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="py-3 first:pt-2 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111512] dark:text-[#F3F5F2]">
                        مخفی‌سازی موجودی حساب
                      </div>
                      <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] mt-0.5">
                        پوشاندن مبلغ موجودی افغانی با ستاره در صفحه خانه
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => {
                        triggerHaptic('selection');
                        if (onToggleHideBalance) {
                          onToggleHideBalance();
                        } else {
                          setHideBalanceOnStartup((v) => !v);
                        }
                      }}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        (onToggleHideBalance ? hideBalance : hideBalanceOnStartup)
                          ? 'bg-[#215928] dark:bg-[#A8E66B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white dark:bg-[#0B1F0E] shadow-xs" />
                    </button>
                  </div>

                  <div className="pt-3 pb-1 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        محافظت در برابر اسکرین‌شات امنیتی
                      </div>
                      <div className="text-[12px] text-[#6B7280] mt-0.5">
                        جلوگیری از ثبت تصویر صفحه در بخش‌های رمز و اطلاعات کارت
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setScreenshotProtection((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        screenshotProtection
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>
                </div>
              </div>
            </div>

            {/* CARD 4: حذف حساب کاربری من (Telegram Standard Account Self-Destruct / Banking Dormancy) */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  وضعیت عدم فعالیت حساب کاربری
                </div>

                <button
                  type="button"
                  onClick={() => setShowSelfDestructSheet(true)}
                  className="w-full pt-2 pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                >
                  <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                    اگر آنلاین نباشم به مدت
                  </span>
                  <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                    {accountSelfDestructMonths === '6'
                      ? '۶ ماه'
                      : accountSelfDestructMonths === '12'
                        ? '۱ سال'
                        : accountSelfDestructMonths === '18'
                          ? '۱۸ ماه'
                          : accountSelfDestructMonths === '24'
                            ? '۲ سال'
                            : 'هرگز (حساب دائمی)'}
                  </span>
                </button>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                اگر در این بازه زمانی حداقل یک بار وارد حساب کاربری خود نشوید، دسترسی‌های عمومی و نشست‌های ابری شما به صورت خودکار راکد و مسدود می‌شوند (موجودی بانکی شما همواره نزد بانک محفوظ می‌ماند).
              </div>
            </div>
          </div>
        )}

        {/* ACCOUNT INACTIVITY / SELF-DESTRUCT PERIOD BOTTOM SHEET */}
        {showSelfDestructSheet && (
          <div
            role="dialog"
            aria-modal="true"
            aria-label="تنظیم بازه عدم فعالیت حساب"
            className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
            onClick={() => setShowSelfDestructSheet(false)}
          >
            <div
              onClick={(e) => e.stopPropagation()}
              className="w-full max-w-[420px] rounded-t-[30px] bg-white dark:bg-[#181820] px-6 pt-5 pb-8 space-y-4 shadow-2xl"
            >
              <div className="flex items-center justify-between">
                <button
                  type="button"
                  onClick={() => setShowSelfDestructSheet(false)}
                  className="w-8 h-8 rounded-full bg-black/5 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                  aria-label="بستن"
                >
                  <X className="w-4 h-4" />
                </button>
                <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20" />
                <div className="w-8" />
              </div>

              <div className="text-center space-y-1">
                <h3 className="text-[17px] font-bold text-[#111827] dark:text-white">
                  بازه زمانی عدم فعالیت حساب
                </h3>
                <p className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99]">
                  پس از چه مدت عدم ورود، حساب در وضعیت حفاظت راکد قرار بگیرد؟
                </p>
              </div>

              <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.06]">
                {(
                  [
                    { id: '6', label: '۶ ماه' },
                    { id: '12', label: '۱ سال' },
                    { id: '18', label: '۱۸ ماه' },
                    { id: '24', label: '۲ سال' },
                    { id: 'never', label: 'هرگز (حساب بانکی دائمی)' },
                  ] as const
                ).map((opt) => {
                  const selected = accountSelfDestructMonths === opt.id;
                  return (
                    <button
                      key={opt.id}
                      type="button"
                      onClick={() => {
                        setAccountSelfDestructMonths(opt.id);
                        setShowSelfDestructSheet(false);
                      }}
                      className="w-full py-3.5 flex items-center justify-between text-right"
                    >
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        {opt.label}
                      </span>
                      <span
                        className={`w-[21px] h-[21px] rounded-full border-2 flex items-center justify-center ${
                          selected
                            ? 'border-[#19B35B]'
                            : 'border-[#9CA3AF] dark:border-[#52525E]'
                        }`}
                      >
                        {selected && (
                          <span className="w-2.5 h-2.5 rounded-full bg-[#19B35B]" />
                        )}
                      </span>
                    </button>
                  );
                })}
              </div>
            </div>
          </div>
        )}

        {/* PASSKEY BOTTOM SHEET MODAL (Exact Match to image_9381dd6a.png!) */}
        {isPasskeySheetOpen && (
          <div
            role="dialog"
            aria-modal="true"
            aria-label="ایجاد کلید عبور"
            className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
            onClick={() => setIsPasskeySheetOpen(false)}
          >
            <div
              onClick={(e) => e.stopPropagation()}
              className="w-full max-w-[420px] rounded-t-[30px] bg-white dark:bg-[#181820] px-6 pt-5 pb-8 space-y-5 shadow-2xl animate-in slide-in-from-bottom duration-200"
            >
              <div className="flex items-center justify-between">
                <button
                  type="button"
                  onClick={() => setIsPasskeySheetOpen(false)}
                  className="w-8 h-8 rounded-full bg-black/5 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                  aria-label="بستن"
                >
                  <X className="w-4 h-4" />
                </button>
                <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20" />
                <div className="w-8" />
              </div>

              <PasskeyCoinsIllustrationSvg />

              <div className="text-center space-y-1.5">
                <h3 className="text-[19px] font-bold text-[#111827] dark:text-white">
                  از حساب کاربری خود محافظت کنید
                </h3>
                <p className="text-[13.5px] text-[#6B7280] dark:text-[#8E8E99]">
                  با اطمینان وارد شوید و حساب کاربری خود را امن نگه دارید.
                </p>
              </div>

              {/* 3 Feature Rows with Monochrome Outline Icons on Left */}
              <div className="space-y-5 pt-1">
                <div className="flex items-start justify-between gap-4">
                  <div className="text-right flex-1">
                    <div className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                      ایجاد کلید عبور
                    </div>
                    <div className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5 leading-relaxed">
                      برای ورود آسان و امن به حساب کاربری خود، یک کلید عبور ایجاد کنید.
                    </div>
                  </div>
                  <KeyRound
                    className="w-6 h-6 text-[#111827] dark:text-white shrink-0 mt-0.5"
                    strokeWidth={1.8}
                  />
                </div>

                <div className="flex items-start justify-between gap-4">
                  <div className="text-right flex-1">
                    <div className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                      ورود به حساب کاربری با تشخیص چهره
                    </div>
                    <div className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5 leading-relaxed">
                      برای ورود به حساب کاربری، از چهره، اثر انگشت یا قفل صفحه خود استفاده کنید.
                    </div>
                  </div>
                  <ScanFace
                    className="w-6 h-6 text-[#111827] dark:text-white shrink-0 mt-0.5"
                    strokeWidth={1.8}
                  />
                </div>

                <div className="flex items-start justify-between gap-4">
                  <div className="text-right flex-1">
                    <div className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                      ذخیره امن کلید عبور
                    </div>
                    <div className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5 leading-relaxed">
                      کلید عبور شما به صورت امن در سرویس ابری مورد نظر شما ذخیره می‌شود.
                    </div>
                  </div>
                  <Lock
                    className="w-6 h-6 text-[#111827] dark:text-white shrink-0 mt-0.5"
                    strokeWidth={1.8}
                  />
                </div>
              </div>

              <button
                type="button"
                onClick={() => {
                  setPasskeysList([
                    {
                      id: `pk-${Date.now()}`,
                      name: 'کلید عبور iCloud Keychain',
                      platform: 'تشخیص چهره / اثر انگشت',
                      createdAt: 'ایجاد شده امروز',
                    },
                  ]);
                  setIsPasskeySheetOpen(false);
                  setSubView('sec_passkeys');
                }}
                className="w-full h-13 rounded-full bg-[#19B35B] hover:bg-[#16A34A] active:scale-[0.99] text-white font-bold text-[15px] shadow-sm transition-all"
              >
                ایجاد کلید عبور
              </button>
            </div>
          </div>
        )}

        {/* ========================================================================
            MULTI-LEVEL KYC VERIFICATION SCREEN (وضعیت احراز هویت)
           ======================================================================== */}
        {subView === 'kyc' && (
          <div className="space-y-4 pb-7">
            {/* CARD 1: کارت دیجیتال تذکره الکترونیکی (e-Tazkira Official Identity Pass) */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-3">
                <div className="flex items-center justify-between">
                  <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                    کارت دیجیتال تذکره الکترونیکی
                  </span>
                  {user.isKycVerified ? (
                    <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-[#19B35B]/12 text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                      <Check className="w-3.5 h-3.5" strokeWidth={2.5} />
                      <span>تأیید رسمی</span>
                    </span>
                  ) : (
                    <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-amber-500/15 text-[12px] font-bold text-amber-600 dark:text-amber-400">
                      <span>در انتظار اسکن تذکره</span>
                    </span>
                  )}
                </div>

                {/* User Identity Header Box */}
                <div className="rounded-2xl bg-[#F8FAFC] dark:bg-[#1C221F] p-3.5 border border-black/[0.04] dark:border-white/[0.06] flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3 min-w-0">
                    <UserAvatarRender
                      avatarId={user.avatarId}
                      customAvatarUrl={user.customAvatarUrl}
                      fallbackName={`${firstName} ${lastName}`.trim()}
                      sizeClass="w-12 h-12"
                    />
                    <div className="min-w-0">
                      <div className="flex items-center gap-1.5">
                        <span className="text-[15.5px] font-black text-[#111827] dark:text-white truncate">
                          {`${firstName} ${lastName}`.trim()}
                        </span>
                        {user.isKycVerified && (
                          <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                        )}
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        {!user.isKycVerified
                          ? 'سطح ۱ · فقط دریافت پول و تغییر عکس فعال است'
                          : kycTier === 3
                            ? 'سطح ۳ · تأیید کامل بیومتریک و تذکره'
                            : 'سطح ۲ · تأییدشده با تذکره الکترونیکی'}
                      </div>
                    </div>
                  </div>

                  <div className="text-left shrink-0">
                    <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99]">
                      سطح حساب
                    </div>
                    <div className="text-[15px] font-black text-[#16A34A] dark:text-[#22C55E]">
                      {toPersianDigits(kycTier)} از ۳
                    </div>
                  </div>
                </div>

                {!user.isKycVerified && (
                  <button
                    type="button"
                    onClick={handleInstantTazkiraVerify}
                    className="w-full h-12.5 rounded-full pbank-btn-primary font-extrabold text-[13.5px] flex items-center justify-center gap-2"
                  >
                    <ShieldCheck className="w-4.5 h-4.5" />
                    <span>
                      {kycStatus === 'pending'
                        ? 'مشاهده وضعیت پرونده در پشتیبانی'
                        : kycStatus === 'rejected'
                          ? 'اصلاح مدرک اعلام‌شده توسط پشتیبانی'
                          : 'شروع مراحل احراز هویت با تذکره الکترونیکی'}
                    </span>
                  </button>
                )}

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="py-3 flex items-center justify-between text-[13.5px]">
                    <span className="text-[#6B7280] dark:text-[#8E8E99]">
                      شماره تذکره الکترونیکی (e-Tazkira)
                    </span>
                    <span
                      className="font-mono-tabular font-bold text-[#111827] dark:text-white"
                      dir="ltr"
                    >
                      {user.isKycVerified
                        ? toPersianDigits(tazkiraNumber)
                        : kycStatus === 'pending'
                          ? 'در حال بررسی توسط پشتیبانی'
                          : 'تأیید نشده'}
                    </span>
                  </div>

                  <div className="py-3 flex items-center justify-between text-[13.5px]">
                    <span className="text-[#6B7280] dark:text-[#8E8E99]">
                      تاریخ تولد ثبت‌شده
                    </span>
                    <span className="font-bold text-[#111827] dark:text-white">
                      {birthDateFa}
                    </span>
                  </div>

                  <div className="py-3 flex items-center justify-between text-[13.5px]">
                    <span className="text-[#6B7280] dark:text-[#8E8E99]">
                      مرجع بررسی و تأیید
                    </span>
                    <span className="font-medium text-[#111827] dark:text-white">
                      واحد پشتیبانی و احراز هویت پی‌بانک
                    </span>
                  </div>

                  <div className="pt-3 pb-1 flex items-center justify-between text-[13.5px]">
                    <span className="text-[#6B7280] dark:text-[#8E8E99]">
                      وضعیت ارسال پول
                    </span>
                    <span
                      className={`font-bold ${
                        user.isKycVerified
                          ? 'text-[#16A34A] dark:text-[#22C55E]'
                          : 'text-amber-600 dark:text-amber-400'
                      }`}
                    >
                      {!user.isKycVerified
                        ? kycStatus === 'pending'
                          ? 'در انتظار تأیید کارشناس پشتیبانی'
                          : 'مسدود تا تأیید پشتیبانی (فقط دریافت فعال است)'
                        : kycTier === 3
                          ? 'فعال تا ۲,۰۰۰,۰۰۰ افغانی'
                          : 'فعال تا ۵۰۰,۰۰۰ افغانی'}
                    </span>
                  </div>
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                مشخصات هویتی شما پس از ارسال تصاویر تذکره الکترونیکی و تأیید توسط کارشناس پشتیبانی پی‌بانک، جایگزین شناسه موقت می‌شود.
              </div>
            </div>

            {/* CARD 2: مقایسه و ارتقای سطوح احراز هویت */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2">
                  سطوح کاربری و سقف‌های مجاز پی‌بانک
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  {[
                    {
                      tier: 1 as const,
                      title: 'سطح ۱ · تأیید سیم‌کارت',
                      daily: '۵۰,۰۰۰ افغانی',
                      monthly: '۵۰۰,۰۰۰ افغانی',
                      desc: 'تأیید مالکیت شماره موبایل فعال در افغانستان',
                    },
                    {
                      tier: 2 as const,
                      title: 'سطح ۲ · تذکره الکترونیکی (e-Tazkira)',
                      daily: '۵۰۰,۰۰۰ افغانی',
                      monthly: '۵,۰۰۰,۰۰۰ افغانی',
                      desc: 'بررسی و تأیید تذکره الکترونیکی و چهره زنده توسط پشتیبانی',
                    },
                    {
                      tier: 3 as const,
                      title: 'سطح ۳ · حساب تجاری و سقف ویژه',
                      daily: '۲,۰۰۰,۰۰۰ افغانی',
                      monthly: '۱۰,۰۰۰,۰۰۰ افغانی',
                      desc: 'بالاترین سقف انتقال بانکی، تسویه فوری تجاری و پشتیبانی ویژه',
                    },
                  ].map((item) => {
                    const completed = kycTier >= item.tier;
                    const isCurrent = kycTier === item.tier;
                    return (
                      <div
                        key={item.tier}
                        className="py-3.5 first:pt-2 last:pb-1 space-y-2.5"
                      >
                        <div className="flex items-start justify-between gap-3">
                          <div className="flex items-start gap-3 min-w-0">
                            <div
                              className={`w-7 h-7 rounded-full flex items-center justify-center text-[12px] font-black shrink-0 mt-0.5 ${
                                completed
                                  ? 'bg-[#19B35B] text-white'
                                  : 'bg-[#F3F4F6] dark:bg-[#252532] text-[#6B7280]'
                              }`}
                            >
                              {completed ? (
                                <Check className="w-4 h-4" strokeWidth={2.5} />
                              ) : (
                                toPersianDigits(item.tier)
                              )}
                            </div>
                            <div className="min-w-0">
                              <div className="flex items-center gap-2">
                                <span className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                                  {item.title}
                                </span>
                                {isCurrent && (
                                  <span className="px-2 py-0.5 rounded-md bg-[#19B35B]/12 text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                                    سطح فعلی
                                  </span>
                                )}
                              </div>
                              <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5 leading-relaxed">
                                {item.desc}
                              </div>
                            </div>
                          </div>

                          {completed && (
                            <span className="text-[12.5px] font-bold text-[#16A34A] dark:text-[#22C55E] shrink-0">
                              تکمیل شده
                            </span>
                          )}
                        </div>

                        <div className="mr-10 grid grid-cols-2 gap-2 rounded-xl bg-[#F8FAFC] dark:bg-[#1C221F] px-3 py-2 text-[12px]">
                          <div>
                            <span className="text-[#6B7280] dark:text-[#8E8E99]">
                              سقف روزانه:{' '}
                            </span>
                            <span className="font-bold text-[#111827] dark:text-white">
                              {item.daily}
                            </span>
                          </div>
                          <div>
                            <span className="text-[#6B7280] dark:text-[#8E8E99]">
                              سقف ماهانه:{' '}
                            </span>
                            <span className="font-bold text-[#111827] dark:text-white">
                              {item.monthly}
                            </span>
                          </div>
                        </div>

                        {!completed && (
                          <div className="mr-10 pt-1">
                            <button
                              type="button"
                              onClick={() => {
                                if (!user.isKycVerified || item.tier === 2) {
                                  handleInstantTazkiraVerify();
                                } else {
                                  setBiometricScanningStep('ready');
                                  setShowBiometricKycSheet(true);
                                }
                              }}
                              className="w-full h-10.5 rounded-xl bg-[#19B35B] hover:bg-[#16A34A] text-white text-[13px] font-bold flex items-center justify-center gap-2 active:scale-[0.99] transition-all"
                            >
                              <ScanFace className="w-4 h-4" />
                              <span>
                                {!user.isKycVerified || item.tier === 2
                                  ? kycStatus === 'pending'
                                    ? 'مشاهده پرونده در پشتیبانی'
                                    : 'ارسال مدارک به پشتیبانی برای سطح ۲'
                                  : 'درخواست ارتقا به سطح ۳'}
                              </span>
                            </button>
                          </div>
                        )}
                      </div>
                    );
                  })}
                </div>
              </div>
            </div>

            {/* BIOMETRIC LEVEL 3 UPGRADE BOTTOM SHEET */}
            {showBiometricKycSheet && (
              <div
                role="dialog"
                aria-modal="true"
                aria-label="ارتقا به سطح ۳ بیومتریک"
                className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
                onClick={() => setShowBiometricKycSheet(false)}
              >
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="w-full max-w-[420px] rounded-t-[30px] bg-white dark:bg-[#181820] px-6 pt-5 pb-8 space-y-5 shadow-2xl text-center"
                >
                  <div className="flex items-center justify-between">
                    <button
                      type="button"
                      onClick={() => setShowBiometricKycSheet(false)}
                      className="w-8 h-8 rounded-full bg-black/5 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                      aria-label="بستن"
                    >
                      <X className="w-4 h-4" />
                    </button>
                    <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20" />
                    <div className="w-8" />
                  </div>

                  {/* Interactive Biometric Viewfinder Frame */}
                  <div className="relative w-28 h-28 mx-auto rounded-full border-2 border-dashed border-[#19B35B] flex items-center justify-center bg-[#19B35B]/[0.06]">
                    <ScanFace className="w-12 h-12 text-[#19B35B]" strokeWidth={1.6} />
                    {biometricScanningStep === 'done' && (
                      <div className="absolute -bottom-1 -right-1 w-8 h-8 rounded-full bg-[#19B35B] text-white flex items-center justify-center shadow-md">
                        <Check className="w-4.5 h-4.5" strokeWidth={2.5} />
                      </div>
                    )}
                  </div>

                  <div className="space-y-1.5">
                    <h3 className="text-[17.5px] font-bold text-[#111827] dark:text-white">
                      {biometricScanningStep === 'done'
                        ? 'تطبیق بیومتریک با موفقیت انجام شد ✓'
                        : 'تأیید بیومتریک چهره زنده (سطح ۳)'}
                    </h3>
                    <p className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                      {biometricScanningStep === 'done'
                        ? 'تصویر چهره شما با اطلاعات تذکره الکترونیکی مطابقت دارد. سقف انتقال روزانه شما اکنون ۲,۰۰۰,۰۰۰ افغانی است.'
                        : 'با تطبیق تصویر زنده چهره شما با عکس ثبت‌شده در تذکره الکترونیکی، سقف انتقال روزانه حسابتان به ۲,۰۰۰,۰۰۰ افغانی ارتقا می‌یابد.'}
                    </p>
                  </div>

                  <div className="bg-[#F3F4F6] dark:bg-[#1C221F] rounded-2xl p-3.5 text-right space-y-2 text-[12.5px]">
                    <div className="flex items-center justify-between">
                      <span className="text-[#6B7280] dark:text-[#9CA3AF]">
                        شماره تذکره مرجع
                      </span>
                      <span
                        className="font-mono-tabular font-bold text-[#111827] dark:text-white"
                        dir="ltr"
                      >
                        {toPersianDigits(tazkiraNumber)}
                      </span>
                    </div>
                    <div className="flex items-center justify-between">
                      <span className="text-[#6B7280] dark:text-[#9CA3AF]">
                        سقف روزانه پس از ارتقا
                      </span>
                      <span className="font-bold text-[#16A34A] dark:text-[#22C55E]">
                        ۲,۰۰۰,۰۰۰ افغانی
                      </span>
                    </div>
                  </div>

                  {biometricScanningStep !== 'done' ? (
                    <button
                      type="button"
                      onClick={() => {
                        setBiometricScanningStep('done');
                        onUpdateUser({
                          isKycVerified: true,
                          kycTier: 3,
                        });
                      }}
                      className="w-full h-12.5 rounded-2xl bg-[#19B35B] hover:bg-[#16A34A] text-white font-bold text-[14.5px] active:scale-[0.99] transition-all"
                    >
                      شروع اسکن چهره و فعال‌سازی سطح ۳
                    </button>
                  ) : (
                    <button
                      type="button"
                      onClick={() => setShowBiometricKycSheet(false)}
                      className="w-full h-12.5 rounded-2xl bg-[#19B35B] text-white font-bold text-[14.5px]"
                    >
                      تأیید و بازگشت
                    </button>
                  )}
                </div>
              </div>
            )}
          </div>
        )}

        {/* ========================================================================
            CARDS & LIMITS (کارت سفید پی‌بانک — الهام‌گرفته از کارت سفید بلوبانک + اسکن QR)
           ======================================================================== */}
        {subView === 'cards' && (
          <WhiteCardSection
            firstName={firstName}
            lastName={lastName}
            username={user.username || 'yousef_af'}
            ibanNumber={ibanNumber}
            isKycVerified={Boolean(user.isKycVerified)}
            kycTier={(kycTier as 1 | 2 | 3) || 1}
            onNavigateToKyc={() => setSubView('kyc')}
          />
        )}

        {/* ========================================================================
            APPEARANCE SETTINGS (تنظیمات ظاهر — بدون پیش‌نمایش، منطبق با الگوی استاندارد و تمیز)
           ======================================================================== */}
        {subView === 'appearance' && (
          <div className="space-y-4 pb-7">
            {/* CARD 1: حالت نمایش صفحه */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2">
                  حالت نمایش صفحه
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  {(
                    [
                      {
                        id: 'light' as const,
                        title: 'روشن (روز)',
                        sub: 'پس‌زمینه روشن و استاندارد پی‌بانک',
                      },
                      {
                        id: 'dark' as const,
                        title: 'تیره (شب)',
                        sub: 'رنگ‌بندی تیره و ملایم برای مطالعه در شب',
                      },
                      {
                        id: 'amoled' as const,
                        title: 'مشکی مطلق (AMOLED)',
                        sub: 'خاموشی کامل پیکسل‌ها و کاهش مصرف باتری',
                      },
                    ] as const
                  ).map((m) => {
                    const active = themeMode === m.id;
                    return (
                      <button
                        key={m.id}
                        type="button"
                        onClick={() => setActiveTheme(m.id)}
                        className="w-full py-3 first:pt-2 last:pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                      >
                        <div>
                          <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                            {m.title}
                          </div>
                          <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                            {m.sub}
                          </div>
                        </div>

                        <span
                          className={`w-[21px] h-[21px] rounded-full border-2 flex items-center justify-center shrink-0 ${
                            active
                              ? 'border-[#19B35B]'
                              : 'border-[#9CA3AF] dark:border-[#52525E]'
                          }`}
                        >
                          {active && (
                            <span className="w-2.5 h-2.5 rounded-full bg-[#19B35B]" />
                          )}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                پوسته برنامه در تمام بخش‌ها با حفظ هویت پلاتینیوم و سبز پسته پی‌بانک تنظیم می‌شود.
              </div>
            </div>

            {/* CARD 2: تغییر خودکار به حالت شب */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  تغییر خودکار پوسته
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="py-3 first:pt-2 last:pb-1 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        حالت شب خودکار
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        {autoNightEnabled
                          ? autoNightMode === 'scheduled'
                            ? 'فعال از غروب تا طلوع آفتاب'
                            : autoNightMode === 'system'
                              ? 'هماهنگ با تنظیمات سیستم اندروید'
                              : `فعال در شارژ باتری زیر ${toPersianDigits(batteryThreshold)}٪`
                          : 'غیرفعال'}
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setAutoNightEnabled((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        autoNightEnabled
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  {autoNightEnabled &&
                    (
                      [
                        {
                          id: 'scheduled' as const,
                          label: 'بر اساس غروب و طلوع آفتاب',
                          meta: '۱۷:۱۵ تا ۰۶:۱۰',
                        },
                        {
                          id: 'system' as const,
                          label: 'هماهنگ با پوسته سیستم گوشی',
                          meta: 'اندروید',
                        },
                        {
                          id: 'battery' as const,
                          label: 'هنگام کاهش شارژ باتری زیر ۲۰٪',
                          meta: 'مشکی مطلق',
                        },
                      ] as const
                    ).map((opt) => {
                      const selected = autoNightMode === opt.id;
                      return (
                        <button
                          key={opt.id}
                          type="button"
                          onClick={() => setAutoNightMode(opt.id)}
                          className="w-full py-3.5 last:pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                        >
                          <span className="text-[14.5px] font-medium text-[#111827] dark:text-white">
                            {opt.label}
                          </span>
                          <div className="flex items-center gap-2.5 shrink-0">
                            <span className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99]">
                              {opt.meta}
                            </span>
                            <span
                              className={`w-[20px] h-[20px] rounded-full border-2 flex items-center justify-center ${
                                selected
                                  ? 'border-[#19B35B]'
                                  : 'border-[#9CA3AF] dark:border-[#52525E]'
                              }`}
                            >
                              {selected && (
                                <span className="w-2.5 h-2.5 rounded-full bg-[#19B35B]" />
                              )}
                            </span>
                          </div>
                        </button>
                      );
                    })}
                </div>
              </div>
            </div>

            {/* CARD 3: آیکون برنامه */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="flex items-center justify-between mb-3">
                  <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                    آیکون برنامه
                  </span>
                  {appIconNotice && (
                    <span className="text-[12px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {appIconNotice}
                    </span>
                  )}
                </div>

                <div className="grid grid-cols-4 gap-2">
                  {(
                    [
                      {
                        id: 'classic_purple' as const,
                        label: 'اصلی',
                      },
                      {
                        id: 'obsidian_purple' as const,
                        label: 'تیره',
                      },
                      {
                        id: 'crystal_purple' as const,
                        label: 'روشن',
                      },
                      {
                        id: 'royal_gold' as const,
                        label: 'طلایی',
                      },
                    ] as const
                  ).map((item) => {
                    const active = selectedAppIcon === item.id;
                    return (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => {
                          setSelectedAppIcon(item.id);
                          setAppIconNotice(`آیکون «${item.label}» انتخاب شد`);
                          setTimeout(() => setAppIconNotice(''), 2200);
                        }}
                        className={`py-2.5 px-1 rounded-2xl border flex flex-col items-center gap-2 transition-all active:scale-95 ${
                          active
                            ? 'border-[#19B35B] bg-[#19B35B]/[0.06] dark:bg-[#19B35B]/[0.12]'
                            : 'border-transparent hover:bg-black/[0.02] dark:hover:bg-white/[0.03]'
                        }`}
                      >
                        <PBankLauncherIconSvg
                          variant={item.id}
                          className="w-13 h-13"
                        />
                        <span
                          className={`text-[12.5px] ${
                            active
                              ? 'font-bold text-[#16A34A] dark:text-[#22C55E]'
                              : 'font-medium text-[#111827] dark:text-white'
                          }`}
                        >
                          {item.label}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                شکل ظاهری آیکون پی‌بانک در صفحه اصلی گوشی خود را انتخاب کنید.
              </div>
            </div>

            {/* CARD 4: اندازه متن و خوانایی */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="flex items-center justify-between mb-3">
                  <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                    اندازه متن
                  </span>
                  <span className="text-[13px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                    {fontScale === 90
                      ? 'کوچک'
                      : fontScale === 100
                        ? 'استاندارد'
                        : fontScale === 110
                          ? 'درشت'
                          : 'خیلی درشت'}
                  </span>
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="pb-3.5">
                    <div className="flex items-center gap-3.5 px-1">
                      <span className="text-[13px] font-medium text-[#6B7280] select-none">
                        الف
                      </span>

                      <div className="relative flex-1 h-7 flex items-center">
                        <div className="w-full h-1 rounded-full bg-[#E5E7EB] dark:bg-[#2E2E3A] overflow-hidden">
                          <div
                            className="h-full bg-[#19B35B] transition-all duration-200"
                            style={{
                              width:
                                fontScale === 90
                                  ? '0%'
                                  : fontScale === 100
                                    ? '33.33%'
                                    : fontScale === 110
                                      ? '66.66%'
                                      : '100%',
                            }}
                          />
                        </div>

                        <div className="absolute inset-0 flex items-center justify-between">
                          {(
                            [
                              { val: 90 as const, label: 'کوچک' },
                              { val: 100 as const, label: 'استاندارد' },
                              { val: 110 as const, label: 'درشت' },
                              { val: 120 as const, label: 'خیلی درشت' },
                            ] as const
                          ).map((step) => {
                            const isSelected = fontScale === step.val;
                            const isPassed = fontScale >= step.val;
                            return (
                              <button
                                key={step.val}
                                type="button"
                                onClick={() => setFontScale(step.val)}
                                aria-label={step.label}
                                className="w-7 h-7 flex items-center justify-center focus:outline-none"
                              >
                                <span
                                  className={`rounded-full transition-all ${
                                    isSelected
                                      ? 'w-4.5 h-4.5 bg-[#19B35B] ring-4 ring-[#19B35B]/20'
                                      : isPassed
                                        ? 'w-2.5 h-2.5 bg-[#19B35B]'
                                        : 'w-2.5 h-2.5 bg-[#CBD5E1] dark:bg-[#4B5563]'
                                  }`}
                                />
                              </button>
                            );
                          })}
                        </div>
                      </div>

                      <span className="text-[19px] font-bold text-[#111827] dark:text-white select-none">
                        الف
                      </span>
                    </div>
                  </div>

                  <div className="pt-3.5 pb-1 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        درشت‌نمایی مبالغ بانکی
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        نمایش برجسته‌تر موجودی افغانی و ارقام رسیدها
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setBoldAmounts((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        boldAmounts
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>
                </div>
              </div>
            </div>

            {/* CARD 5: پویانمایی و عملکرد */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  پویانمایی و عملکرد
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="py-3 first:pt-2 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        پویانمایی روان ۱۲۰ هرتز
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        حرکت نرم صفحات در نمایشگرهای سریع
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setHighRefreshRate((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        highRefreshRate
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  <div className="pt-3 pb-1 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        کاهش افکت‌های شیشه‌ای
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        بهینه‌سازی سرعت و کاهش مصرف باتری
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setReducedBlur((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        reducedBlur
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>
                </div>
              </div>
            </div>
          </div>
        )}

        {/* ========================================================================
            NOTIFICATIONS & SOUNDS (اعلان‌ها و صداها — سبک اختصاصی نئوبانک دری، بدون پیش‌نمایش و بدون پیامک/دنگ)
           ======================================================================== */}
        {subView === 'notifications' && (
          <div className="space-y-4 pb-7">
            {/* CARD 1: مرکز اعلان‌ها */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  مرکز اعلان‌ها
                </div>

                <button
                  type="button"
                  onClick={() => setSubView('notif_history')}
                  className="w-full pt-2 pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                >
                  <div className="flex items-center gap-3.5">
                    <Bell
                      className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                      strokeWidth={1.8}
                    />
                    <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                      تاریخچه اعلان‌ها
                    </span>
                  </div>

                  <div className="flex items-center gap-1.5">
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {unreadNotifCount > 0
                        ? `${toPersianDigits(unreadNotifCount)} پیام جدید`
                        : `${toPersianDigits(notificationHistory.length)} پیام`}
                    </span>
                    <ChevronLeft className="w-4 h-4 text-[#9CA3AF]" />
                  </div>
                </button>
              </div>

              <div className="px-3 text-[12px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                تمام رسیدهای واریز، انتقال وجه، خرید کریدت موبایل، پرداخت بل برق و پیام‌های امنیتی حسابتان در این بخش نگهداری می‌شود.
              </div>
            </div>

            {/* CARD 2: اعلان‌های مالی */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  اعلان‌های مالی
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  {/* 1. اعلان لحظه‌ای تراکنش‌ها */}
                  <div className="py-3 first:pt-2 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        اعلان لحظه‌ای تراکنش‌ها
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        با هر تغییر در موجودی حساب، همان ثانیه باخبر شوید
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setTxPushAlerts((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        txPushAlerts
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  {/* 2. واریز و دریافت پول */}
                  <div className="py-3 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        واریز و دریافت پول
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        وقتی مبلغی به حسابتان می‌نشیند
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setDepositAlerts((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        depositAlerts
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  {/* 3. برداشت، کریدت و پرداخت بل */}
                  <div className="py-3 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        برداشت، کریدت و پرداخت بل برق
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        وقتی از حسابتان خرید، کریدت موبایل یا انتقال انجام می‌شود
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setWithdrawAlerts((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        withdrawAlerts
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  {/* 4. گزارش هوشمند آخر هفته */}
                  <div className="pt-3 pb-1 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        گزارش هوشمند آخر هفته
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        مرور خلاصه دخل‌وخرج هفتگی در هر پنج‌شنبه شب
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setWeeklySummaryAlerts((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        weeklySummaryAlerts
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                تمامی اعلان‌های مالی پی‌بانک به صورت فوری و رایگان در همان لحظه تراکنش برایتان فرستاده می‌شوند.
              </div>
            </div>

            {/* CARD 3: حریم خصوصی در صفحه قفل */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  حریم خصوصی در صفحه قفل
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="py-3 first:pt-2 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        نمایش مبلغ تراکنش
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        مبلغ واریز یا برداشت روی صفحه قفل گوشی دیده شود
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setShowAmountOnLockScreen((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        showAmountOnLockScreen
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  <div className="py-3 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        نمایش نام فرستنده یا گیرنده
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        نام طرف مقابل در متن اعلان نوشته شود
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setShowSenderNameOnLockScreen((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        showSenderNameOnLockScreen
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  <div className="pt-3 pb-1 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        نمایش موجودی حساب در اعلان
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        موجودی جدید پس از هر تراکنش در اعلان بیاید
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setShowBalanceAfterTxOnLockScreen((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        showBalanceAfterTxOnLockScreen
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                اگر نمایش مبلغ را خاموش کنید، روی صفحه قفل فقط پیام «تراکنش جدید در پی‌بانک ثبت شد» دیده می‌شود تا اطرافیان مبلغ و موجودی شما را نبینند.
              </div>
            </div>

            {/* CARD 4: صدای اعلان و لرزش */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  صدای اعلان و لرزش
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  {(
                    [
                      {
                        id: 'pbank_coin' as const,
                        title: 'سکه پی‌بانک (پیش‌فرض)',
                      },
                      {
                        id: 'crystal_bell' as const,
                        title: 'زنگ کریستالی',
                      },
                      {
                        id: 'modern_tap' as const,
                        title: 'ضربه ملایم',
                      },
                      {
                        id: 'silent' as const,
                        title: 'بی‌صدا',
                      },
                    ] as const
                  ).map((tone) => {
                    const active = notifSoundVariant === tone.id;
                    return (
                      <button
                        key={tone.id}
                        type="button"
                        onClick={() => {
                          setNotifSoundVariant(tone.id);
                          playPBankNotificationTone(tone.id);
                        }}
                        className="w-full py-3.5 first:pt-2.5 flex items-center justify-between gap-3 text-right active:opacity-75"
                      >
                        <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                          {tone.title}
                        </span>
                        <span
                          className={`w-[21px] h-[21px] rounded-full border-2 flex items-center justify-center shrink-0 ${
                            active
                              ? 'border-[#19B35B]'
                              : 'border-[#9CA3AF] dark:border-[#52525E]'
                          }`}
                        >
                          {active && (
                            <span className="w-2.5 h-2.5 rounded-full bg-[#19B35B]" />
                          )}
                        </span>
                      </button>
                    );
                  })}

                  {/* Vibration row */}
                  <button
                    type="button"
                    onClick={() => {
                      const order: PBankVibrationPattern[] = [
                        'standard',
                        'short',
                        'double',
                        'off',
                      ];
                      const next =
                        order[(order.indexOf(vibrationPattern) + 1) % order.length];
                      setVibrationPattern(next);
                    }}
                    className="w-full py-3.5 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                      لرزش گوشی (ویبره)
                    </span>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {vibrationPattern === 'standard'
                        ? 'استاندارد'
                        : vibrationPattern === 'short'
                          ? 'کوتاه'
                          : vibrationPattern === 'double'
                            ? 'دو ضربه‌ای'
                            : 'خاموش'}
                    </span>
                  </button>

                  {/* In-App Sounds */}
                  <div className="pt-3.5 pb-1 flex items-center justify-between gap-3">
                    <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                      صداهای درون‌برنامه‌ای
                    </span>
                    <button
                      type="button"
                      onClick={() => setInAppSoundsHaptics((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        inAppSoundsHaptics
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                با انتخاب هر گزینه، صدای همان زنگ برایتان پخش می‌شود.
              </div>
            </div>

            {/* CARD 5: آرامش شبانه و امنیت */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  آرامش شبانه و امنیت حساب
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="py-3 first:pt-2 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        سکوت شبانه
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        از ساعت ۱۱ شب تا ۷ صبح اعلان‌ها بی‌صدا می‌مانند
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setQuietHoursEnabled((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        quietHoursEnabled
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  {quietHoursEnabled && (
                    <div className="py-3 flex items-center justify-between gap-3">
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        پخش هشدارهای امنیتی در شب
                      </span>
                      <button
                        type="button"
                        onClick={() => setAllowSecurityInQuietHours((v) => !v)}
                        className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                          allowSecurityInQuietHours
                            ? 'bg-[#19B35B] justify-start'
                            : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                        }`}
                      >
                        <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                      </button>
                    </div>
                  )}

                  <div className="py-3 flex items-center justify-between gap-3">
                    <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                      هشدار تراکنش‌های درشت (+۵۰,۰۰۰ افغانی)
                    </span>
                    <button
                      type="button"
                      onClick={() => setLargeTxAlerts((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        largeTxAlerts
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  <div className="py-3 flex items-center justify-between gap-3">
                    <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                      هشدار ورود رمز اشتباه
                    </span>
                    <button
                      type="button"
                      onClick={() => setFailedPinAlerts((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        failedPinAlerts
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  <div className="pt-3.5 pb-1 flex items-center justify-between gap-3">
                    <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                      هشدار ورود از دستگاه جدید
                    </span>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      همیشه فعال
                    </span>
                  </div>
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                هشدارهای امنیتی حساب برای محافظت از سرمایه شما همیشه فعال هستند و هیچ‌گاه متوقف نمی‌شوند.
              </div>
            </div>
          </div>
        )}

        {/* ========================================================================
            DEDICATED NOTIFICATION HISTORY CENTER (تاریخچه اعلان‌ها — subView === 'notif_history')
           ======================================================================== */}
        {subView === 'notif_history' && (
          <div className="space-y-4 pb-7">
            {/* Search & Category Filters Card */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-3">
              <div className="flex items-center justify-between">
                <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                  فیلتر و جستجو
                </span>

                {unreadNotifCount > 0 ? (
                  <button
                    type="button"
                    onClick={() =>
                      setNotificationHistory((prev) =>
                        prev.map((n) => ({ ...n, isRead: true }))
                      )
                    }
                    className="text-[12.5px] font-medium text-[#16A34A] dark:text-[#22C55E] active:opacity-75"
                  >
                    خواندن همه ({toPersianDigits(unreadNotifCount)})
                  </button>
                ) : (
                  <span className="text-[12px] text-[#6B7280] dark:text-[#8E8E99]">
                    همه خوانده شده
                  </span>
                )}
              </div>

              <div className="relative">
                <input
                  type="text"
                  value={notifSearchQuery}
                  onChange={(e) => setNotifSearchQuery(e.target.value)}
                  placeholder="جستجو در عنوان، مبلغ یا نام مخاطب..."
                  className="w-full h-10 px-3.5 rounded-xl bg-[#F3F4F6] dark:bg-[#1C221F] text-[13px] text-[#111827] dark:text-white placeholder:text-[#9CA3AF] focus:outline-none"
                />
                {notifSearchQuery && (
                  <button
                    type="button"
                    onClick={() => setNotifSearchQuery('')}
                    className="absolute left-2.5 top-1/2 -translate-y-1/2 w-5 h-5 rounded-full bg-black/10 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                  >
                    <X className="w-3 h-3" />
                  </button>
                )}
              </div>

              <div className="grid grid-cols-4 gap-1.5">
                {(
                  [
                    { id: 'all' as const, label: 'همه' },
                    { id: 'deposit' as const, label: 'واریزها' },
                    { id: 'withdraw' as const, label: 'برداشت‌ها' },
                    { id: 'security' as const, label: 'امنیتی' },
                  ] as const
                ).map((tab) => {
                  const active = notifHistoryFilter === tab.id;
                  return (
                    <button
                      key={tab.id}
                      type="button"
                      onClick={() => setNotifHistoryFilter(tab.id)}
                      className={`h-8.5 rounded-xl text-[12px] font-medium transition-colors ${
                        active
                          ? 'bg-[#19B35B] text-white font-bold'
                          : 'bg-[#F3F4F6] dark:bg-[#1C221F] text-[#6B7280] dark:text-[#9CA3AF]'
                      }`}
                    >
                      {tab.label}
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Grouped Notification List */}
            {(() => {
              const q = notifSearchQuery.trim().toLowerCase();
              const filtered = notificationHistory.filter((item) => {
                if (
                  notifHistoryFilter !== 'all' &&
                  item.category !== notifHistoryFilter
                ) {
                  return false;
                }
                if (!q) return true;
                return (
                  item.title.toLowerCase().includes(q) ||
                  item.body.toLowerCase().includes(q) ||
                  (item.counterparty &&
                    item.counterparty.toLowerCase().includes(q)) ||
                  (item.amountFa && item.amountFa.toLowerCase().includes(q))
                );
              });

              if (filtered.length === 0) {
                return (
                  <div className="bg-white dark:bg-[#141816] rounded-[22px] p-8 text-center border border-black/[0.03] dark:border-white/[0.07] space-y-2">
                    <div className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                      اعلانی پیدا نشد
                    </div>
                    <div className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99]">
                      در این بخش هنوز پیامی ثبت نشده است.
                    </div>
                  </div>
                );
              }

              const groups: Array<'امروز' | 'دیروز' | 'این هفته'> = [
                'امروز',
                'دیروز',
                'این هفته',
              ];

              return groups.map((grp) => {
                const groupItems = filtered.filter((i) => i.dateGroup === grp);
                if (groupItems.length === 0) return null;

                return (
                  <div
                    key={grp}
                    className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]"
                  >
                    <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                      {grp}
                    </div>

                    <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                      {groupItems.map((item) => (
                        <div
                          key={item.id}
                          onClick={() => {
                            setNotificationHistory((prev) =>
                              prev.map((n) =>
                                n.id === item.id ? { ...n, isRead: true } : n
                              )
                            );
                          }}
                          className="py-3.5 first:pt-2.5 last:pb-1 flex items-start justify-between gap-3 cursor-pointer"
                        >
                          <div className="min-w-0 flex-1 space-y-1">
                            <div className="flex items-center justify-between gap-2">
                              <div className="flex items-center gap-2 min-w-0">
                                {!item.isRead && (
                                  <span className="w-2 h-2 rounded-full bg-[#19B35B] shrink-0" />
                                )}
                                <span className="text-[15px] font-medium text-[#111827] dark:text-white truncate">
                                  {item.title}
                                </span>
                              </div>

                              {item.amountFa && (
                                <span
                                  className={`text-[14px] font-medium shrink-0 ${
                                    item.isPositive
                                      ? 'text-[#16A34A] dark:text-[#22C55E]'
                                      : 'text-[#111827] dark:text-white'
                                  }`}
                                >
                                  {item.amountFa}
                                </span>
                              )}
                            </div>

                            <p className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                              {item.body}
                            </p>

                            <div className="flex items-center justify-between pt-0.5 text-[12px] text-[#9CA3AF]">
                              <span>
                                {item.timeFa} · {item.tagFa}
                              </span>

                              <button
                                type="button"
                                onClick={(e) => {
                                  e.stopPropagation();
                                  setNotificationHistory((prev) =>
                                    prev.filter((n) => n.id !== item.id)
                                  );
                                }}
                                className="text-[#9CA3AF] hover:text-[#EF4444] transition-colors"
                              >
                                حذف
                              </button>
                            </div>
                          </div>
                        </div>
                      ))}
                    </div>
                  </div>
                );
              });
            })()}
          </div>
        )}

        {/* ========================================================================
            ACTIVE DEVICES (دستگاه‌ها — بدون کارت اتصال دسکتاپ، ساده و تمیز)
           ======================================================================== */}
        {subView === 'devices' && (
          <div className="space-y-4 pb-7">
            {/* CARD 1: این دستگاه */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="flex items-center justify-between mb-2">
                  <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                    این دستگاه
                  </span>
                  <span className="inline-flex items-center gap-1.5 text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                    <span className="w-2 h-2 rounded-full bg-[#19B35B]" />
                    <span>نشست فعلی</span>
                  </span>
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="py-2.5 first:pt-1 flex items-center justify-between gap-3">
                    <div className="flex items-center gap-3.5 min-w-0">
                      <div className="w-11 h-11 rounded-full bg-[#19B35B] text-white flex items-center justify-center shrink-0">
                        <Smartphone className="w-5.5 h-5.5" strokeWidth={2} />
                      </div>
                      <div className="min-w-0">
                        <div className="text-[15px] font-bold text-[#111827] dark:text-white truncate">
                          Samsung Galaxy S24 Ultra
                        </div>
                        <div className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                          پی‌بانک اندروید ۱۰.۴ · کابل، افغانستان
                        </div>
                        <div
                          className="text-[12px] font-mono-tabular text-[#9CA3AF] mt-0.5 text-right"
                          dir="ltr"
                        >
                          IP: 103.215.44.12
                        </div>
                      </div>
                    </div>
                  </div>

                  {activeSessions.length > 0 && (
                    <button
                      type="button"
                      onClick={() => setShowTerminateAllConfirm(true)}
                      className="w-full pt-3.5 pb-1 flex items-center justify-between gap-3 text-right text-[#EF4444] active:opacity-75"
                    >
                      <div className="flex items-center gap-3">
                        <Hand className="w-[20px] h-[20px] shrink-0" strokeWidth={2} />
                        <span className="text-[15px] font-medium">
                          خاتمه دادن به همه نشست‌های دیگر
                        </span>
                      </div>
                      <span className="text-[12.5px] font-bold">
                        {toPersianDigits(activeSessions.length)} دستگاه
                      </span>
                    </button>
                  )}
                </div>
              </div>

              {activeSessions.length > 0 && (
                <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                  از تمام دستگاه‌های متصل به جز همین گوشی خارج می‌شوید.
                </div>
              )}
            </div>

            {/* CARD 2: دستگاه‌های فعال دیگر */}
            {activeSessions.length > 0 ? (
              <div className="space-y-2">
                <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                  <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                    دستگاه‌های متصل
                  </div>

                  <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                    {activeSessions.map((sess) => (
                      <button
                        key={sess.id}
                        type="button"
                        onClick={() => setSelectedSessionId(sess.id)}
                        className="w-full py-3.5 first:pt-2.5 last:pb-1 flex items-start justify-between gap-3 text-right active:opacity-75"
                      >
                        <div className="flex items-center gap-3.5 min-w-0">
                          <div
                            className={`w-10.5 h-10.5 rounded-full ${sess.iconBg} text-white flex items-center justify-center shrink-0`}
                          >
                            {sess.device.includes('iPad') ? (
                              <Laptop className="w-5 h-5" strokeWidth={2} />
                            ) : (
                              <Smartphone className="w-5 h-5" strokeWidth={2} />
                            )}
                          </div>
                          <div className="min-w-0">
                            <div className="text-[15px] font-medium text-[#111827] dark:text-white truncate">
                              {sess.device}
                            </div>
                            <div className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] truncate mt-0.5">
                              {sess.app} · {sess.location}
                            </div>
                            <div className="text-[12px] font-medium text-[#16A34A] dark:text-[#22C55E] mt-0.5">
                              {sess.allowTransfers
                                ? 'مجاز به انتقال وجه'
                                : 'فقط مشاهده موجودی'}
                            </div>
                          </div>
                        </div>

                        <span className="text-[12px] text-[#9CA3AF] shrink-0 mt-0.5">
                          {sess.shortTime}
                        </span>
                      </button>
                    ))}
                  </div>
                </div>

                <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                  برای دیدن جزئیات کامل، تغییر اجازه انتقال پول یا خروج از هر دستگاه، روی نام آن بزنید.
                </div>
              </div>
            ) : (
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-5 border border-black/[0.03] dark:border-white/[0.07] text-center space-y-1">
                <div className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                  فقط همین گوشی به حساب شما وصل است
                </div>
                <div className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99]">
                  هیچ دستگاه دیگری به حساب پی‌بانک شما دسترسی ندارد.
                </div>
              </div>
            )}

            {/* CARD 3: خاتمه خودکار نشست‌های غیرفعال و حفاظت دستگاه جدید */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  خاتمه خودکار و امنیت نشست‌ها
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <button
                    type="button"
                    onClick={() => setShowAutoTerminateSheet(true)}
                    className="w-full py-3 first:pt-2 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                      اگر غیرفعال باشد به مدت
                    </span>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {sessionAutoTerminateMonths === '1w'
                        ? '۱ هفته'
                        : sessionAutoTerminateMonths === '1'
                          ? '۱ ماه'
                          : sessionAutoTerminateMonths === '3'
                            ? '۳ ماه'
                            : '۶ ماه'}
                    </span>
                  </button>

                  <div className="py-3 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        محدودیت ۲۴ ساعته دستگاه جدید
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        جلوگیری از انتقال مبالغ درشت در ۲۴ ساعت اول اتصال دستگاه جدید
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setNewDeviceTransferGuard((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        newDeviceTransferGuard
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  <div className="pt-3 pb-1 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        تأیید بیومتریک برای نشست جدید
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        الزام تأیید چهره یا اثر انگشت هنگام ورود روی گوشی دیگر
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setNewDeviceBiometricGuard((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        newDeviceBiometricGuard
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                اگر در این بازه زمانی از دستگاهی وارد حساب خود نشوید، نشست پی‌بانک در آن دستگاه به صورت خودکار بسته می‌شود.
              </div>
            </div>

            {/* SHEET 1: جزئیات دستگاه متصل (Session Detail Bottom Sheet) */}
            {selectedSessionId && (
              <div
                role="dialog"
                aria-modal="true"
                aria-label="جزئیات دستگاه متصل"
                className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
                onClick={() => setSelectedSessionId(null)}
              >
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="w-full max-w-[420px] rounded-t-[30px] bg-white dark:bg-[#181820] px-6 pt-5 pb-8 space-y-4 shadow-2xl"
                >
                  {(() => {
                    const sess = activeSessions.find(
                      (s) => s.id === selectedSessionId
                    );
                    if (!sess) return null;
                    return (
                      <>
                        <div className="flex items-center justify-between">
                          <button
                            type="button"
                            onClick={() => setSelectedSessionId(null)}
                            className="w-8 h-8 rounded-full bg-black/5 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                            aria-label="بستن"
                          >
                            <X className="w-4 h-4" />
                          </button>
                          <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20" />
                          <div className="w-8" />
                        </div>

                        <div className="text-center space-y-1">
                          <div
                            className={`w-16 h-16 rounded-full ${sess.iconBg} text-white flex items-center justify-center mx-auto mb-2 shadow-sm`}
                          >
                            <Smartphone className="w-8 h-8" />
                          </div>
                          <h3 className="text-[18px] font-bold text-[#111827] dark:text-white">
                            {sess.device}
                          </h3>
                          <p className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99]">
                            {sess.lastActive}
                          </p>
                        </div>

                        <div className="bg-[#F3F4F6] dark:bg-[#1C221F] rounded-[20px] px-4 py-3 divide-y divide-black/[0.06] dark:divide-white/[0.06] text-[13px]">
                          <div className="py-2.5 first:pt-1 flex items-center justify-between">
                            <span className="text-[#6B7280] dark:text-[#9CA3AF]">
                              برنامه
                            </span>
                            <span className="font-medium text-[#111827] dark:text-white">
                              {sess.app}
                            </span>
                          </div>
                          <div className="py-2.5 flex items-center justify-between">
                            <span className="text-[#6B7280] dark:text-[#9CA3AF]">
                              سیستم‌عامل
                            </span>
                            <span
                              className="font-medium text-[#111827] dark:text-white"
                              dir="ltr"
                            >
                              {sess.os}
                            </span>
                          </div>
                          <div className="py-2.5 flex items-center justify-between">
                            <span className="text-[#6B7280] dark:text-[#9CA3AF]">
                              موقعیت مکانی
                            </span>
                            <span className="font-medium text-[#111827] dark:text-white">
                              {sess.location}
                            </span>
                          </div>
                          <div className="py-2.5 last:pb-1 flex items-center justify-between">
                            <span className="text-[#6B7280] dark:text-[#9CA3AF]">
                              آدرس IP
                            </span>
                            <span
                              className="font-mono-tabular font-medium text-[#111827] dark:text-white"
                              dir="ltr"
                            >
                              {sess.ip}
                            </span>
                          </div>
                        </div>

                        {/* Banking Permission Toggle Inside Device Sheet */}
                        <div className="bg-[#F3F4F6] dark:bg-[#1C221F] rounded-[20px] px-4 py-3.5 flex items-center justify-between gap-3">
                          <div>
                            <div className="text-[14px] font-medium text-[#111827] dark:text-white">
                              اجازه انتقال پول از این دستگاه
                            </div>
                            <div className="text-[12px] text-[#6B7280] dark:text-[#9CA3AF] mt-0.5">
                              {sess.allowTransfers
                                ? 'امکان ارسال وجه و پرداخت بل برق فعال است'
                                : 'فقط مشاهده موجودی و تاریخچه مجاز است'}
                            </div>
                          </div>
                          <button
                            type="button"
                            onClick={() =>
                              setActiveSessions((prev) =>
                                prev.map((item) =>
                                  item.id === sess.id
                                    ? {
                                        ...item,
                                        allowTransfers: !item.allowTransfers,
                                      }
                                    : item
                                )
                              )
                            }
                            className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                              sess.allowTransfers
                                ? 'bg-[#19B35B] justify-start'
                                : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                            }`}
                          >
                            <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                          </button>
                        </div>

                        <button
                          type="button"
                          onClick={() => {
                            setActiveSessions((prev) =>
                              prev.filter((s) => s.id !== sess.id)
                            );
                            setSelectedSessionId(null);
                          }}
                          className="w-full h-12 rounded-2xl bg-[#EF4444] hover:bg-[#DC2626] text-white font-bold text-[14.5px] active:scale-[0.99] transition-all"
                        >
                          خروج از این دستگاه
                        </button>
                      </>
                    );
                  })()}
                </div>
              </div>
            )}

            {/* SHEET 2: بازه خاتمه خودکار نشست‌های غیرفعال (Auto-Terminate Radio Sheet) */}
            {showAutoTerminateSheet && (
              <div
                role="dialog"
                aria-modal="true"
                aria-label="خاتمه خودکار نشست‌های غیرفعال"
                className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
                onClick={() => setShowAutoTerminateSheet(false)}
              >
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="w-full max-w-[420px] rounded-t-[30px] bg-white dark:bg-[#181820] px-6 pt-5 pb-8 space-y-4 shadow-2xl"
                >
                  <div className="flex items-center justify-between">
                    <button
                      type="button"
                      onClick={() => setShowAutoTerminateSheet(false)}
                      className="w-8 h-8 rounded-full bg-black/5 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                      aria-label="بستن"
                    >
                      <X className="w-4 h-4" />
                    </button>
                    <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20" />
                    <div className="w-8" />
                  </div>

                  <div className="text-center space-y-1">
                    <h3 className="text-[17px] font-bold text-[#111827] dark:text-white">
                      خاتمه خودکار نشست‌های غیرفعال
                    </h3>
                    <p className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99]">
                      پس از چه مدت عدم فعالیت، دسترسی دستگاه‌های دیگر بسته شود؟
                    </p>
                  </div>

                  <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.06]">
                    {(
                      [
                        { id: '1w', label: '۱ هفته' },
                        { id: '1', label: '۱ ماه' },
                        { id: '3', label: '۳ ماه' },
                        { id: '6', label: '۶ ماه' },
                      ] as const
                    ).map((opt) => {
                      const selected = sessionAutoTerminateMonths === opt.id;
                      return (
                        <button
                          key={opt.id}
                          type="button"
                          onClick={() => {
                            setSessionAutoTerminateMonths(opt.id);
                            setShowAutoTerminateSheet(false);
                          }}
                          className="w-full py-3.5 flex items-center justify-between text-right"
                        >
                          <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                            {opt.label}
                          </span>
                          <span
                            className={`w-[21px] h-[21px] rounded-full border-2 flex items-center justify-center ${
                              selected
                                ? 'border-[#19B35B]'
                                : 'border-[#9CA3AF] dark:border-[#52525E]'
                            }`}
                          >
                            {selected && (
                              <span className="w-2.5 h-2.5 rounded-full bg-[#19B35B]" />
                            )}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              </div>
            )}

            {/* SHEET 3: تأیید خاتمه دادن به همه نشست‌های دیگر */}
            {showTerminateAllConfirm && (
              <div
                role="dialog"
                aria-modal="true"
                aria-label="خاتمه دادن به همه نشست‌ها"
                className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
                onClick={() => setShowTerminateAllConfirm(false)}
              >
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="w-full max-w-[420px] rounded-t-[30px] bg-white dark:bg-[#181820] px-6 pt-5 pb-8 space-y-4 shadow-2xl text-center"
                >
                  <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20 mx-auto" />
                  <div className="space-y-1.5 pt-1">
                    <h3 className="text-[17px] font-bold text-[#111827] dark:text-white">
                      خروج از سایر دستگاه‌ها؟
                    </h3>
                    <p className="text-[13px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                      آیا مطمئن هستید که می‌خواهید حساب پی‌بانک خود را در تمام دستگاه‌های دیگر به جز همین گوشی ببندید؟
                    </p>
                  </div>

                  <div className="grid grid-cols-2 gap-2.5 pt-2">
                    <button
                      type="button"
                      onClick={() => setShowTerminateAllConfirm(false)}
                      className="h-11.5 rounded-2xl bg-[#F3F4F6] dark:bg-[#252530] text-[#111827] dark:text-white font-bold text-[14px]"
                    >
                      انصراف
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        setActiveSessions([]);
                        setShowTerminateAllConfirm(false);
                      }}
                      className="h-11.5 rounded-2xl bg-[#EF4444] text-white font-bold text-[14px]"
                    >
                      خروج از همه
                    </button>
                  </div>
                </div>
              </div>
            )}
          </div>
        )}

        {/* ========================================================================
            LANGUAGE & REGIONAL FORMAT (زبان و فرمت نمایش — بدون پیش‌نمایش، کنترل‌های لمسی مستقیم)
           ======================================================================== */}
        {subView === 'language' && (
          <div className="space-y-4 pb-7">
            {langChangeNotice && (
              <div className="rounded-2xl bg-[#16A34A]/10 border border-[#16A34A]/20 px-4 py-2.5 text-xs font-bold text-[#16A34A] dark:text-[#22C55E] text-center">
                {langChangeNotice}
              </div>
            )}

            {/* CARD 1: زبان نمایش پی‌بانک */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2">
                  زبان نمایش پی‌بانک
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  {(
                    [
                      {
                        id: 'fa' as const,
                        badge: 'دری',
                        title: 'فارسی دری (افغانستان)',
                        native: 'فارسی دری · زبان رسمی و پیش‌فرض پی‌بانک',
                      },
                      {
                        id: 'ps' as const,
                        badge: 'پښتو',
                        title: 'پشتو (افغانستان)',
                        native: 'پښتو · د پی‌بانک رسمي ژبه',
                      },
                      {
                        id: 'en' as const,
                        badge: 'EN',
                        title: 'انگلیسی (بین‌المللی)',
                        native: 'English · International Banking',
                      },
                    ]
                  ).map((lang) => {
                    const selected = selectedLang === lang.id;
                    return (
                      <button
                        key={lang.id}
                        type="button"
                        onClick={() => {
                          setSelectedLang(lang.id);
                          setLangChangeNotice(
                            `زبان برنامه روی «${lang.title}» تنظیم شد.`
                          );
                          setTimeout(() => setLangChangeNotice(''), 2500);
                        }}
                        className="w-full py-3.5 first:pt-2 last:pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                      >
                        <div className="flex items-center gap-3.5 min-w-0">
                          <div
                            className={`w-10 h-10 rounded-2xl flex items-center justify-center text-[12px] font-black shrink-0 transition-colors ${
                              selected
                                ? 'bg-[#19B35B]/15 text-[#16A34A] dark:text-[#22C55E]'
                                : 'bg-[#F3F4F6] dark:bg-[#242432] text-[#6B7280] dark:text-[#9CA3AF]'
                            }`}
                          >
                            {lang.badge}
                          </div>
                          <div className="min-w-0">
                            <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                              {lang.title}
                            </div>
                            <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                              {lang.native}
                            </div>
                          </div>
                        </div>

                        <span
                          className={`w-[21px] h-[21px] rounded-full border-2 flex items-center justify-center shrink-0 transition-colors ${
                            selected
                              ? 'border-[#19B35B]'
                              : 'border-[#9CA3AF] dark:border-[#52525E]'
                          }`}
                        >
                          {selected && (
                            <span className="w-2.5 h-2.5 rounded-full bg-[#19B35B]" />
                          )}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                زبان منوها، پیام‌های امنیتی و رسیدهای تراکنش پی‌بانک را مشخص می‌کند.
              </div>
            </div>

            {/* CARD 2: شکل ارقام و تقویم بانکی (Direct Tactile Segmented Selectors) */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-4">
                <div>
                  <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2.5">
                    نمایش ارقام و مبالغ بانکی
                  </div>
                  <div className="grid grid-cols-2 gap-2">
                    {(
                      [
                        {
                          id: 'persian' as const,
                          title: 'ارقام فارسی دری',
                          sample: '۱۲۳٬۴۵۰ افغانی',
                        },
                        {
                          id: 'english' as const,
                          title: 'ارقام انگلیسی',
                          sample: '123,450 AFN',
                        },
                      ]
                    ).map((opt) => {
                      const active = numeralFormat === opt.id;
                      return (
                        <button
                          key={opt.id}
                          type="button"
                          onClick={() => setNumeralFormat(opt.id)}
                          className={`p-3 rounded-2xl border text-right transition-all ${
                            active
                              ? 'border-[#19B35B] bg-[#19B35B]/[0.06]'
                              : 'border-[#ECEEF2] dark:border-white/[0.07] bg-[#F8FAFC] dark:bg-[#1C221F]'
                          }`}
                        >
                          <div className="flex items-center justify-between mb-1">
                            <span className="text-[13.5px] font-bold text-[#111827] dark:text-white">
                              {opt.title}
                            </span>
                            {active && (
                              <Check
                                className="w-4 h-4 text-[#16A34A] dark:text-[#22C55E]"
                                strokeWidth={2.5}
                              />
                            )}
                          </div>
                          <div className="text-[12px] font-medium text-[#6B7280] dark:text-[#9CA3AF]">
                            {opt.sample}
                          </div>
                        </button>
                      );
                    })}
                  </div>
                </div>

                <div className="pt-3 border-t border-[#ECEEF2] dark:border-white/[0.05]">
                  <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2.5">
                    تقویم تاریخچه و رسیدها
                  </div>
                  <div className="grid grid-cols-2 gap-2">
                    {(
                      [
                        {
                          id: 'shamsi' as const,
                          title: 'هجری شمسی افغانی',
                          sample: '۲۷ عقرب ۱۴۰۵',
                        },
                        {
                          id: 'gregorian' as const,
                          title: 'تقویم میلادی',
                          sample: '17 Nov 2026',
                        },
                      ]
                    ).map((opt) => {
                      const active = calendarFormat === opt.id;
                      return (
                        <button
                          key={opt.id}
                          type="button"
                          onClick={() => setCalendarFormat(opt.id)}
                          className={`p-3 rounded-2xl border text-right transition-all ${
                            active
                              ? 'border-[#19B35B] bg-[#19B35B]/[0.06]'
                              : 'border-[#ECEEF2] dark:border-white/[0.07] bg-[#F8FAFC] dark:bg-[#1C221F]'
                          }`}
                        >
                          <div className="flex items-center justify-between mb-1">
                            <span className="text-[13.5px] font-bold text-[#111827] dark:text-white">
                              {opt.title}
                            </span>
                            {active && (
                              <Check
                                className="w-4 h-4 text-[#16A34A] dark:text-[#22C55E]"
                                strokeWidth={2.5}
                              />
                            )}
                          </div>
                          <div className="text-[12px] font-medium text-[#6B7280] dark:text-[#9CA3AF]">
                            {opt.sample}
                          </div>
                        </button>
                      );
                    })}
                  </div>
                </div>
              </div>
            </div>

            {/* CARD 3: خوانایی مبالغ و صورت‌حساب */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  خوانایی مبالغ و صورت‌حساب
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <div className="py-3 first:pt-2 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        نمایش معادل حروفی مبالغ
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        نوشتن مبلغ به حروف دری هنگام انتقال وجه برای جلوگیری از اشتباه
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setSpellOutAmounts((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        spellOutAmounts
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  <div className="py-3 flex items-center justify-between gap-3">
                    <div>
                      <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                        بومی‌سازی نام فروشگاه‌ها در صورت‌حساب
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        نمایش نام درگاه‌ها و پذیرندگان به خط فارسی دری در لیست تراکنش‌ها
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => setAutoTranslateMerchants((v) => !v)}
                      className={`w-11 h-6.5 rounded-full p-0.5 transition-colors flex items-center shrink-0 ${
                        autoTranslateMerchants
                          ? 'bg-[#19B35B] justify-start'
                          : 'bg-[#CBD5E1] dark:bg-[#3F3F4E] justify-end'
                      }`}
                    >
                      <span className="w-5.5 h-5.5 rounded-full bg-white shadow-xs" />
                    </button>
                  </div>

                  <button
                    type="button"
                    onClick={() =>
                      setWeekStartDay((prev) =>
                        prev === 'saturday' ? 'monday' : 'saturday'
                      )
                    }
                    className="w-full pt-3.5 pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                      روز اول هفته در گزارش‌های مالی
                    </span>
                    <span className="text-[14px] font-medium text-[#16A34A] dark:text-[#22C55E]">
                      {weekStartDay === 'saturday'
                        ? 'شنبه (رسمی افغانستان)'
                        : 'دوشنبه (بین‌المللی)'}
                    </span>
                  </button>
                </div>
              </div>
            </div>
          </div>
        )}

        {/* ========================================================================
            PBANK PREMIUM (پی‌بانک پریمیوم — یکپارچه با بخش خانه و مطابق DESIGN.md)
           ======================================================================== */}
        {subView === 'premium' && (
          <div className="space-y-4 pb-7">
            <div className="pbank-surface-card rounded-[24px] p-5 space-y-3.5">
              <div className="flex items-center justify-between gap-3">
                <div className="flex items-center gap-2">
                  <h3 className="text-[17px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    پی‌بانک پریمیوم
                  </h3>
                  <TelegramVerifiedBadgeSvg className="w-4.5 h-4.5 shrink-0" />
                </div>
                <span className="px-2.5 py-1 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] text-[12px] font-extrabold">
                  {premiumState.isActive ? 'اشتراک فعال' : '۵۵٪ تخفیف بسته ۶ ماهه'}
                </span>
              </div>

              <p className="text-[14px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                با فعال‌سازی اشتراک پی‌بانک پریمیوم، تیک آبی رسمی، هاله نورانی دور عکس پروفایل، رادار آنلاین مخفی و تمامی ۹ قابلیت ویژه پیشگامان برای حساب شما فعال می‌شود.
              </p>

              <button
                type="button"
                data-testid="profile-subview-premium-promo-banner"
                onClick={() => {
                  if (onOpenPremiumSheet) {
                    onOpenPremiumSheet();
                  }
                }}
                className="pbank-btn-primary w-full h-[52px] rounded-full text-[15px] font-extrabold flex items-center justify-center gap-2"
              >
                <span>
                  {premiumState.isActive
                    ? 'مدیریت اشتراک و تنظیمات پریمیوم'
                    : 'مشاهده تعرفه‌ها و فعال‌سازی پریمیوم'}
                </span>
              </button>
            </div>

            <div className="pbank-surface-card rounded-[24px] p-5">
              <div className="text-[16px] font-black text-[#111512] dark:text-[#F3F5F2] mb-2">
                ۹ قابلیت ویژه پی‌بانک پریمیوم
              </div>

              <div className="divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
                {PBANK_PREMIUM_CAPABILITIES.map((cap, idx) => (
                  <div
                    key={cap.id}
                    className="py-3 first:pt-1.5 last:pb-1 flex items-start justify-between gap-3"
                  >
                    <div className="min-w-0">
                      <div className="text-[15px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        {toPersianDigits(idx + 1)}. {cap.fullTitleFa}
                      </div>
                      <div className="text-[13.5px] text-[#505A53] dark:text-[#9EA9A1] mt-0.5 leading-relaxed">
                        {cap.benefitFa}
                      </div>
                    </div>
                    <span className="px-2.5 py-0.5 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] text-[12px] font-extrabold shrink-0 mt-1">
                      {premiumState.isActive ? 'فعال' : 'پریمیوم'}
                    </span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}

        {/* ========================================================================
            24/7 SUPPORT CENTER (پشتیبانی ۲۴ ساعته پی‌بانک — هماهنگ با الگوی تلگرام و بلوبانک)
           ======================================================================== */}
        {subView === 'support' && (
          <div className="space-y-4 pb-7">
            {copiedSupportInfo && (
              <div className="rounded-2xl bg-[#16A34A]/10 border border-[#16A34A]/20 px-4 py-2.5 text-xs font-bold text-[#16A34A] dark:text-[#22C55E] text-center">
                {copiedSupportInfo}
              </div>
            )}

            {/* CARD 1: مرکز گفتگوی زنده و ارتباط ۲۴ ساعته */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-3.5">
                <div className="flex items-center justify-between">
                  <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                    مرکز پشتیبانی ۲۴ ساعته پی‌بانک
                  </span>
                  <span className="inline-flex items-center gap-1.5 text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                    <span className="w-2 h-2 rounded-full bg-[#19B35B]" />
                    <span>پاسخگویی زیر ۱ دقیقه</span>
                  </span>
                </div>

                {/* Primary Live Concierge CTA Box */}
                <div className="rounded-2xl bg-[#F8FAFC] dark:bg-[#1C221F] p-3.5 border border-black/[0.04] dark:border-white/[0.06] space-y-3">
                  <div className="flex items-center gap-3">
                    <div className="relative w-11 h-11 rounded-full bg-[#111512] dark:bg-[#A8E66B] text-[#A8E66B] dark:text-[#0B1F0E] flex items-center justify-center font-black text-[15px] shrink-0">
                      ف
                      <span className="absolute bottom-0 right-0 w-3 h-3 rounded-full bg-[#19B35B] border-2 border-white dark:border-[#1C221F]" />
                    </div>
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-1.5">
                        <span className="text-[14.5px] font-bold text-[#111827] dark:text-white">
                          فرشته رحیمی · کارشناس ارشد حساب‌ها
                        </span>
                        <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                      </div>
                      <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                        پاسخگویی مستقیم به زبان‌های فارسی دری و پشتو
                      </div>
                    </div>
                  </div>

                  <button
                    type="button"
                    onClick={() => setSubView('support_chat')}
                    className="w-full h-11 rounded-xl bg-[#19B35B] hover:bg-[#16A34A] text-white font-bold text-[13.5px] flex items-center justify-center gap-2 active:scale-[0.99] transition-all"
                  >
                    <MessageCircle className="w-4.5 h-4.5" strokeWidth={2.2} />
                    <span>شروع گفتگوی آنلاین با کارشناس</span>
                  </button>
                </div>

                {/* Monochrome Telegram-Style Contact Rows */}
                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05] pt-1">
                  {/* تماس تلفنی کابل */}
                  <button
                    type="button"
                    onClick={() => {
                      if (navigator.clipboard) {
                        navigator.clipboard.writeText('1524').catch(() => {});
                      }
                      setCopiedSupportInfo('شماره مرکز تماس ۲۴ ساعته کابل (۱۵۲۴) کپی شد.');
                      setTimeout(() => setCopiedSupportInfo(''), 2800);
                    }}
                    className="w-full py-3.5 first:pt-2 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5 min-w-0">
                      <Phone
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <div className="min-w-0">
                        <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                          تماس مستقیم با مرکز کابل
                        </div>
                        <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                          خط ویژه چهاررقمی در سراسر افغانستان
                        </div>
                      </div>
                    </div>
                    <span
                      className="text-[15px] font-mono-tabular font-bold text-[#16A34A] dark:text-[#22C55E] shrink-0"
                      dir="ltr"
                    >
                      1524
                    </span>
                  </button>

                  {/* ایمیل رسمی */}
                  <button
                    type="button"
                    onClick={() => {
                      if (navigator.clipboard) {
                        navigator.clipboard.writeText('support@pbank.af').catch(() => {});
                      }
                      setCopiedSupportInfo('آدرس ایمیل رسمی support@pbank.af کپی شد.');
                      setTimeout(() => setCopiedSupportInfo(''), 2800);
                    }}
                    className="w-full py-3.5 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5 min-w-0">
                      <Mail
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <div className="min-w-0">
                        <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                          ایمیل رسمی پشتیبانی
                        </div>
                        <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                          ارسال مدارک و مکاتبات رسمی بانکی
                        </div>
                      </div>
                    </div>
                    <span
                      className="text-[13.5px] font-mono-tabular font-medium text-[#16A34A] dark:text-[#22C55E] shrink-0"
                      dir="ltr"
                    >
                      support@pbank.af
                    </span>
                  </button>

                  {/* دفتر مرکزی */}
                  <div className="pt-3.5 pb-1 flex items-center justify-between gap-3 text-right">
                    <div className="flex items-center gap-3.5 min-w-0">
                      <Landmark
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <div className="min-w-0">
                        <div className="text-[15px] font-medium text-[#111827] dark:text-white">
                          شعبه مرکزی پیشگام بانک
                        </div>
                        <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                          کابل، شهرنو، چهارراهی حاجی یعقوب
                        </div>
                      </div>
                    </div>
                    <span className="text-[12.5px] font-medium text-[#16A34A] dark:text-[#22C55E] shrink-0">
                      ۸ صبح تا ۴ عصر
                    </span>
                  </div>
                </div>
              </div>
            </div>

            {/* CARD 2: پیگیری تراکنش‌ها و تیکت‌های پشتیبانی */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="flex items-center justify-between mb-2">
                  <span className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                    درخواست‌ها و پیگیری‌های شما
                  </span>
                  <button
                    type="button"
                    onClick={() => {
                      setNewTicketBody('');
                      setShowNewTicketSheet(true);
                    }}
                    className="text-[12.5px] font-bold text-[#16A34A] dark:text-[#22C55E] flex items-center gap-1"
                  >
                    <Plus className="w-3.5 h-3.5" />
                    <span>ثبت درخواست جدید</span>
                  </button>
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  {supportTickets.map((t) => (
                    <button
                      key={t.id}
                      type="button"
                      onClick={() => {
                        setTicketFollowUpInput('');
                        setSelectedTicketId(t.id);
                      }}
                      className="w-full py-3.5 first:pt-2 last:pb-1 flex items-start justify-between gap-3 text-right active:opacity-75"
                    >
                      <div className="min-w-0 flex-1">
                        <div className="text-[14.5px] font-bold text-[#111827] dark:text-white truncate">
                          {t.title}
                        </div>
                        <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                          {t.categoryFa} · کد:{' '}
                          <span dir="ltr" className="font-mono-tabular">
                            {t.code}
                          </span>
                        </div>
                      </div>
                      <div className="text-left shrink-0">
                        <div className="text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                          {t.status === 'answered' ? 'پاسخ داده شد ✓' : 'در حال بررسی'}
                        </div>
                        <div className="text-[12px] text-[#9CA3AF] mt-0.5">
                          {t.dateFa}
                        </div>
                      </div>
                    </button>
                  ))}
                </div>
              </div>

              <div className="px-3 text-[12px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                روی هر درخواست بزنید تا پاسخ رسمی بانک را ببینید یا پیام تکمیلی بفرستید.
              </div>
            </div>

            {/* CARD 3: فوریت‌های امنیتی و پرسش‌های متداول */}
            <div className="space-y-2">
              <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
                <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1.5">
                  فوریت‌های امنیتی و راهنما
                </div>

                <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                  <button
                    type="button"
                    onClick={() => {
                      setCardFrozen(true);
                      setCopiedSupportInfo(
                        'کارت دیجیتال شما به صورت اضطراری قفل و مسدود موقت شد.'
                      );
                      setTimeout(() => setCopiedSupportInfo(''), 3500);
                    }}
                    className="w-full py-3 first:pt-2 flex items-center justify-between gap-3 text-right text-[#EF4444] active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5 min-w-0">
                      <Lock className="w-[21px] h-[21px] shrink-0" strokeWidth={1.8} />
                      <div className="min-w-0">
                        <div className="text-[15px] font-bold">
                          قفل اضطراری کارت و تراکنش‌ها
                        </div>
                        <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                          مسدودسازی فوری کارت در صورت مفقودی موبایل
                        </div>
                      </div>
                    </div>
                    <span className="text-[12px] font-bold shrink-0">
                      {cardFrozen ? 'قفل شد ✓' : 'قفل فوری'}
                    </span>
                  </button>

                  <button
                    type="button"
                    onClick={() => setSubView('faq')}
                    className="w-full pt-3.5 pb-1 flex items-center justify-between gap-3 text-right active:opacity-75"
                  >
                    <div className="flex items-center gap-3.5">
                      <HelpCircle
                        className="w-[21px] h-[21px] text-[#1F2937] dark:text-white shrink-0"
                        strokeWidth={1.8}
                      />
                      <span className="text-[15px] font-medium text-[#111827] dark:text-white">
                        پرسش‌های متداول پی‌بانک
                      </span>
                    </div>
                    <ChevronLeft className="w-4 h-4 text-[#9CA3AF]" />
                  </button>
                </div>
              </div>
            </div>

            {/* SHEET 1: ثبت تیکت پشتیبانی جدید */}
            {showNewTicketSheet && (
              <div
                role="dialog"
                aria-modal="true"
                aria-label="ثبت درخواست پشتیبانی"
                className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
                onClick={() => setShowNewTicketSheet(false)}
              >
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="w-full max-w-[420px] rounded-t-[30px] bg-white dark:bg-[#181820] px-6 pt-5 pb-8 space-y-4 shadow-2xl"
                >
                  <div className="flex items-center justify-between">
                    <button
                      type="button"
                      onClick={() => setShowNewTicketSheet(false)}
                      className="w-8 h-8 rounded-full bg-black/5 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                      aria-label="بستن"
                    >
                      <X className="w-4 h-4" />
                    </button>
                    <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20" />
                    <div className="w-8" />
                  </div>

                  <div className="text-center space-y-1">
                    <h3 className="text-[17px] font-bold text-[#111827] dark:text-white">
                      ثبت درخواست پشتیبانی
                    </h3>
                    <p className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99]">
                      موضوع و شرح درخواست خود را بنویسید تا کارشناسان بررسی کنند.
                    </p>
                  </div>

                  <div className="grid grid-cols-2 gap-2">
                    {[
                      'انتقال پول و حواله داخلی',
                      'خرید کریدت موبایل',
                      'احراز هویت حساب',
                      'کارت دیجیتال پی‌بانک',
                    ].map((cat) => (
                      <button
                        key={cat}
                        type="button"
                        onClick={() => setNewTicketCategory(cat)}
                        className={`p-2.5 rounded-xl text-[12px] font-bold border text-center transition-colors ${
                          newTicketCategory === cat
                            ? 'border-[#19B35B] bg-[#19B35B]/10 text-[#16A34A] dark:text-[#22C55E]'
                            : 'border-black/[0.06] dark:border-white/[0.08] text-[#6B7280] dark:text-[#8E8E99]'
                        }`}
                      >
                        {cat}
                      </button>
                    ))}
                  </div>

                  <textarea
                    rows={3}
                    value={newTicketBody}
                    onChange={(e) => setNewTicketBody(e.target.value)}
                    placeholder="توضیحات یا کد پیگیری تراکنش را وارد کنید..."
                    className="w-full rounded-2xl bg-[#F3F4F6] dark:bg-[#1C221F] p-3.5 text-[13.5px] text-[#111827] dark:text-white focus:outline-none resize-none"
                  />

                  <button
                    type="button"
                    disabled={!newTicketBody.trim()}
                    onClick={() => {
                      const body = newTicketBody.trim();
                      if (!body) return;
                      setSupportTickets((prev) => [
                        {
                          id: `t-${Date.now()}`,
                          code: 'PB-4108',
                          title: body.slice(0, 38),
                          categoryFa: newTicketCategory,
                          dateFa: 'همین لحظه',
                          status: 'answered',
                          userText: body,
                          bankReply:
                            'درخواست شما در مرکز پشتیبانی پی‌بانک ثبت گردید و وضعیت حساب و تراکنش شما بدون هیچ‌گونه مشکلی تأیید شد.',
                        },
                        ...prev,
                      ]);
                      setShowNewTicketSheet(false);
                    }}
                    className="w-full h-12 rounded-2xl bg-[#19B35B] disabled:opacity-40 text-white font-bold text-[14.5px] transition-all"
                  >
                    ثبت و ارسال درخواست
                  </button>
                </div>
              </div>
            )}

            {/* SHEET 2: مشاهده جزئیات و پاسخ تیکت + ارسال پیام تکمیلی */}
            {selectedTicketId && (
              <div
                role="dialog"
                aria-modal="true"
                aria-label="جزئیات درخواست پشتیبانی"
                className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
                onClick={() => setSelectedTicketId(null)}
              >
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="w-full max-w-[420px] rounded-t-[30px] bg-white dark:bg-[#181820] px-6 pt-5 pb-8 space-y-4 shadow-2xl"
                >
                  {(() => {
                    const ticket = supportTickets.find(
                      (item) => item.id === selectedTicketId
                    );
                    if (!ticket) return null;
                    return (
                      <>
                        <div className="flex items-center justify-between">
                          <button
                            type="button"
                            onClick={() => setSelectedTicketId(null)}
                            className="w-8 h-8 rounded-full bg-black/5 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                            aria-label="بستن"
                          >
                            <X className="w-4 h-4" />
                          </button>
                          <div className="w-10 h-1 rounded-full bg-black/15 dark:bg-white/20" />
                          <div className="w-8" />
                        </div>

                        <div className="space-y-1">
                          <div className="text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                            {ticket.categoryFa} · کد{' '}
                            <span dir="ltr" className="font-mono-tabular">
                              {ticket.code}
                            </span>
                          </div>
                          <h3 className="text-[16.5px] font-bold text-[#111827] dark:text-white">
                            {ticket.title}
                          </h3>
                        </div>

                        <div className="space-y-3 text-[13px] leading-relaxed">
                          <div className="rounded-2xl bg-[#F3F4F6] dark:bg-[#1C221F] p-3.5">
                            <div className="text-[12px] font-bold text-[#6B7280] dark:text-[#9CA3AF] mb-1">
                              پیام شما:
                            </div>
                            <div className="text-[#111827] dark:text-white">
                              {ticket.userText}
                            </div>
                          </div>

                          <div className="rounded-2xl bg-[#19B35B]/10 border border-[#19B35B]/20 p-3.5">
                            <div className="text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-1">
                              پاسخ رسمی پشتیبانی پی‌بانک:
                            </div>
                            <div className="text-[#111827] dark:text-white">
                              {ticket.bankReply}
                            </div>
                          </div>
                        </div>

                        {/* Follow-up reply input */}
                        <div className="flex items-center gap-2 pt-1">
                          <input
                            type="text"
                            value={ticketFollowUpInput}
                            onChange={(e) => setTicketFollowUpInput(e.target.value)}
                            placeholder="ارسال توضیح تکمیلی برای این درخواست..."
                            className="flex-1 h-11 rounded-2xl bg-[#F3F4F6] dark:bg-[#1C221F] px-3.5 text-[13px] text-[#111827] dark:text-white focus:outline-none"
                          />
                          <button
                            type="button"
                            disabled={!ticketFollowUpInput.trim()}
                            onClick={() => {
                              const extra = ticketFollowUpInput.trim();
                              if (!extra) return;
                              setSupportTickets((prev) =>
                                prev.map((item) =>
                                  item.id === ticket.id
                                    ? {
                                        ...item,
                                        userText: `${item.userText}\n• پیام تکمیلی: ${extra}`,
                                        bankReply:
                                          'پیام تکمیلی شما دریافت و در پرونده ثبت شد. کارشناس مربوطه نتیجه نهایی را تأیید نمود.',
                                      }
                                    : item
                                )
                              );
                              setTicketFollowUpInput('');
                            }}
                            className="h-11 px-4 rounded-2xl bg-[#19B35B] disabled:opacity-40 text-white font-bold text-[12.5px] shrink-0"
                          >
                            ارسال
                          </button>
                        </div>
                      </>
                    );
                  })()}
                </div>
              </div>
            )}
          </div>
        )}

        {/* ========================================================================
            DEDICATED NATIVE LIVE SUPPORT MESSENGER (گفتگوی آنلاین پشتیبانی — subView === 'support_chat')
           ======================================================================== */}
        {subView === 'support_chat' && (
          <div className="space-y-3.5 pb-6">
            {/* Agent Profile Banner Card */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-3.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] flex items-center justify-between gap-3">
              <div className="flex items-center gap-3 min-w-0">
                <div className="relative w-11 h-11 rounded-full bg-[#111512] dark:bg-[#A8E66B] text-[#A8E66B] dark:text-[#0B1F0E] flex items-center justify-center font-black text-[15px] shrink-0">
                  ف
                  <span className="absolute bottom-0 right-0 w-3 h-3 rounded-full bg-[#19B35B] border-2 border-white dark:border-[#141816]" />
                </div>
                <div className="min-w-0">
                  <div className="flex items-center gap-1.5">
                    <span className="text-[14.5px] font-bold text-[#111827] dark:text-white truncate">
                      فرشته رحیمی · پشتیبانی پی‌بانک
                    </span>
                    <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                  </div>
                  <div className="text-[12px] font-medium text-[#16A34A] dark:text-[#22C55E] mt-0.5">
                    آنلاین · کارشناس رسمی حساب‌های افغانی
                  </div>
                </div>
              </div>

              <span className="text-[12px] font-bold text-[#6B7280] dark:text-[#9CA3AF] shrink-0">
                ۲۴ ساعته
              </span>
            </div>

            {/* Attach Recent Transaction Strip (پیوست تراکنش اخیر برای بررسی آنی) */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-3.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-2">
              <div className="text-[12px] font-bold text-[#16A34A] dark:text-[#22C55E]">
                ارسال سریع رسید تراکنش اخیر برای بررسی:
              </div>
              <div className="grid grid-cols-2 gap-2">
                {[
                  {
                    title: 'خرید کریدت روشن',
                    amountFa: '۱,۲۰۰ افغانی',
                    ref: 'PB-98411809',
                  },
                  {
                    title: 'بل برق برشنا',
                    amountFa: '۲,۴۵۰ افغانی',
                    ref: 'PB-98310042',
                  },
                ].map((tx) => (
                  <button
                    key={tx.ref}
                    type="button"
                    onClick={() => {
                      setSupportMessages((prev) => [
                        ...prev,
                        {
                          id: `u-tx-${Date.now()}`,
                          sender: 'user',
                          text: `لطفاً وضعیت این تراکنش را بررسی کنید: ${tx.title} (${tx.amountFa})`,
                          timeFa: 'الان',
                          attachedTx: tx,
                        },
                        {
                          id: `a-tx-${Date.now() + 1}`,
                          sender: 'agent',
                          text: `رسید تراکنش «${tx.title}» با کد پیگیری ${tx.ref} را بررسی کردم؛ مبلغ ${tx.amountFa} با موفقیت تسویه شده و هیچ‌گونه خطایی در سیستم وجود ندارد ✓`,
                          timeFa: 'الان',
                        },
                      ]);
                    }}
                    className="p-2.5 rounded-xl bg-[#F8FAFC] dark:bg-[#1C221F] border border-[#ECEEF2] dark:border-white/[0.06] text-right hover:border-[#19B35B] transition-colors"
                  >
                    <div className="text-[12.5px] font-bold text-[#111827] dark:text-white truncate">
                      {tx.title}
                    </div>
                    <div className="flex items-center justify-between text-[12px] text-[#6B7280] dark:text-[#9CA3AF] mt-0.5">
                      <span>{tx.amountFa}</span>
                      <span dir="ltr" className="font-mono-tabular">
                        {tx.ref}
                      </span>
                    </div>
                  </button>
                ))}
              </div>
            </div>

            {/* Chat Messages Container */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-3.5">
              <div className="space-y-3 max-h-[340px] overflow-y-auto py-1">
                {supportMessages.map((msg) => (
                  <div
                    key={msg.id}
                    className={`flex flex-col ${
                      msg.sender === 'user' ? 'items-start' : 'items-end'
                    }`}
                  >
                    <div
                      className={`max-w-[86%] rounded-2xl px-3.5 py-2.5 text-[13px] leading-relaxed space-y-1.5 ${
                        msg.sender === 'user'
                          ? 'bg-[#19B35B] text-white rounded-br-xs'
                          : 'bg-[#F3F4F6] dark:bg-[#242430] text-[#111827] dark:text-white rounded-bl-xs'
                      }`}
                    >
                      {msg.attachedTx && (
                        <div className="rounded-xl bg-black/15 px-2.5 py-1.5 text-[12px] flex items-center justify-between gap-3">
                          <span className="font-bold">{msg.attachedTx.title}</span>
                          <span dir="ltr" className="font-mono-tabular">
                            {msg.attachedTx.ref}
                          </span>
                        </div>
                      )}
                      <div>{msg.text}</div>
                    </div>
                    <span className="text-[12px] text-[#9CA3AF] mt-1 px-1">
                      {msg.timeFa} {msg.sender === 'user' ? '• ✓✓' : ''}
                    </span>
                  </div>
                ))}
              </div>

              {/* Quick Topic Chips */}
              <div className="grid grid-cols-3 gap-1.5 pt-2 border-t border-[#ECEEF2] dark:border-white/[0.06]">
                {['پیگیری انتقال', 'ارتقای سقف', 'کریدت موبایل'].map((topic) => (
                  <button
                    key={topic}
                    type="button"
                    onClick={() => {
                      const replyMap: Record<string, string> = {
                        'پیگیری انتقال':
                          'تمامی انتقال‌های داخلی پی‌بانک فوری و بدون کارمزد انجام می‌شوند. می‌توانید از نوار بالا رسید تراکنش را انتخاب کنید تا فوراً بررسی کنم.',
                        'ارتقای سقف':
                          'برای افزایش سقف روزانه به ۲,۰۰۰,۰۰۰ افغانی، کافی است از بخش «وضعیت احراز هویت» گزینه تأیید چهره زنده (سطح ۳) را فعال نمایید.',
                        'کریدت موبایل':
                          'ارسال مستقیم کریدت به سیم‌کارت‌های روشن، اتصالات، افغان‌بیسیم، اتوما و سلام به صورت فوری انجام می‌شود.',
                      };
                      setSupportMessages((prev) => [
                        ...prev,
                        {
                          id: `u-${Date.now()}`,
                          sender: 'user',
                          text: topic,
                          timeFa: 'الان',
                        },
                        {
                          id: `a-${Date.now() + 1}`,
                          sender: 'agent',
                          text: replyMap[topic],
                          timeFa: 'الان',
                        },
                      ]);
                    }}
                    className="py-2 rounded-xl bg-[#F3F4F6] dark:bg-[#242430] hover:bg-[#19B35B]/10 text-[12px] font-bold text-[#111827] dark:text-white text-center whitespace-nowrap transition-colors"
                  >
                    {topic}
                  </button>
                ))}
              </div>

              {/* Message Composer Row */}
              <div className="flex items-center gap-2 pt-1">
                <input
                  type="text"
                  value={supportChatInput}
                  onChange={(e) => setSupportChatInput(e.target.value)}
                  placeholder="پیام خود را به دری یا پشتو بنویسید..."
                  className="flex-1 h-11 rounded-2xl bg-[#F3F4F6] dark:bg-[#242430] px-4 text-[13.5px] text-[#111827] dark:text-white focus:outline-none"
                />
                <button
                  type="button"
                  disabled={!supportChatInput.trim()}
                  onClick={() => {
                    const text = supportChatInput.trim();
                    if (!text) return;
                    setSupportChatInput('');
                    setSupportMessages((prev) => [
                      ...prev,
                      {
                        id: `u-${Date.now()}`,
                        sender: 'user',
                        text,
                        timeFa: 'الان',
                      },
                      {
                        id: `a-${Date.now() + 1}`,
                        sender: 'agent',
                        text: 'پیام شما دریافت شد. هم‌اکنون در حال بررسی حساب شما هستم و نتیجه را همین‌جا برایتان می‌فرستم.',
                        timeFa: 'الان',
                      },
                    ]);
                  }}
                  className="h-11 px-4 rounded-2xl bg-[#19B35B] disabled:opacity-40 text-white font-bold text-[13px] shrink-0"
                >
                  ارسال
                </button>
              </div>
            </div>
          </div>
        )}

        {/* ========================================================================
            FAQ CENTER (پرسش‌های متداول پی‌بانک — دسته‌بندی‌شده، قابل جستجو و تعاملی)
           ======================================================================== */}
        {subView === 'faq' && (
          <div className="space-y-4 pb-7">
            {/* Search & Category Filters */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] space-y-3">
              <div className="relative">
                <input
                  type="text"
                  value={faqSearchQuery}
                  onChange={(e) => setFaqSearchQuery(e.target.value)}
                  placeholder="جستجو در پرسش‌های متداول پی‌بانک..."
                  className="w-full h-10.5 rounded-xl bg-[#F3F4F6] dark:bg-[#1C221F] px-3.5 text-[13.5px] text-[#111827] dark:text-white focus:outline-none"
                />
                {faqSearchQuery && (
                  <button
                    type="button"
                    onClick={() => setFaqSearchQuery('')}
                    className="absolute left-2.5 top-1/2 -translate-y-1/2 w-5 h-5 rounded-full bg-black/10 dark:bg-white/10 flex items-center justify-center text-[#6B7280]"
                  >
                    <X className="w-3 h-3" />
                  </button>
                )}
              </div>

              <div className="grid grid-cols-4 gap-1.5">
                {(
                  [
                    { id: 'all' as const, label: 'همه' },
                    { id: 'transfer' as const, label: 'انتقال پول' },
                    { id: 'kyc' as const, label: 'تذکره و سطح' },
                    { id: 'security' as const, label: 'کارت و امنیت' },
                  ]
                ).map((tab) => (
                  <button
                    key={tab.id}
                    type="button"
                    onClick={() => setFaqCategoryFilter(tab.id)}
                    className={`py-2 rounded-xl text-[12px] font-bold transition-colors ${
                      faqCategoryFilter === tab.id
                        ? 'bg-[#19B35B] text-white'
                        : 'bg-[#F3F4F6] dark:bg-[#1C221F] text-[#6B7280] dark:text-[#8E8E99]'
                    }`}
                  >
                    {tab.label}
                  </button>
                ))}
              </div>
            </div>

            {/* Divided Accordion FAQ List */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)]">
              <div className="text-[13px] font-bold text-[#16A34A] dark:text-[#22C55E] mb-2">
                پرسش‌ها و پاسخ‌های رسمی
              </div>

              <div className="divide-y divide-[#ECEEF2] dark:divide-white/[0.05]">
                {[
                  {
                    id: 'f1',
                    cat: 'transfer' as const,
                    q: 'آیا انتقال پول بین کاربران پی‌بانک کارمزد دارد؟',
                    a: 'خیر، تمامی انتقال‌های پول داخلی بین حساب‌های پی‌بانک در سراسر افغانستان کاملاً رایگان، فوری و ۲۴ ساعته انجام می‌شود.',
                  },
                  {
                    id: 'f2',
                    cat: 'kyc' as const,
                    q: 'چرا نام، نام خانوادگی و تاریخ تولد قابل ویرایش نیست؟',
                    a: 'برای حفظ امنیت بانکی و جلوگیری از جعل هویت، مشخصات فردی مستقیماً از سامانه تذکره الکترونیکی (e-Tazkira) استخراج و در حساب شما ثبت می‌شود.',
                  },
                  {
                    id: 'f3',
                    cat: 'kyc' as const,
                    q: 'چگونه سقف انتقال روزانه خود را به ۲ میلیون افغانی برسانم؟',
                    a: 'از صفحه «حساب من» وارد بخش «وضعیت احراز هویت» شوید و مرحله سطح ۳ (تأیید بیومتریک و چهره زنده) را تکمیل نمایید تا سقف روزانه شما بلافاصله به ۲,۰۰۰,۰۰۰ افغانی ارتقا یابد.',
                  },
                  {
                    id: 'f4',
                    cat: 'transfer' as const,
                    q: 'چطور بدون شماره حساب، برای دیگران پول بفرستم؟',
                    a: 'در پی‌بانک نیازی به حفظ کردن شماره حساب طولانی نیست؛ می‌توانید تنها با وارد کردن نام کاربری (@username)، شماره موبایل یا اسکن کد QR طرف مقابل، مبلغ را فوری منتقل کنید.',
                  },
                  {
                    id: 'f5',
                    cat: 'transfer' as const,
                    q: 'پرداخت بل برق برشنا و خرید کریدت موبایل چقدر زمان می‌برد؟',
                    a: 'پرداخت بل برق شرکت برشنا (DABS) و ارسال مستقیم کریدت به سیم‌کارت‌های روشن، اتصالات، افغان‌بیسیم، اتوما و سلام در همان لحظه انجام شده و رسید رسمی صادر می‌گردد.',
                  },
                  {
                    id: 'f6',
                    cat: 'security' as const,
                    q: 'اگر گوشی من مفقود شود، چطور حسابم را ایمن کنم؟',
                    a: 'می‌توانید با تماس با خط ویژه ۱۵۲۴ یا ورود از دستگاه دیگر به بخش «دستگاه‌ها»، دسترسی گوشی قبلی را در یک لحظه قطع کرده و کارت دیجیتال خود را مسدود موقت کنید.',
                  },
                ]
                  .filter(
                    (item) =>
                      (faqCategoryFilter === 'all' ||
                        item.cat === faqCategoryFilter) &&
                      (!faqSearchQuery.trim() ||
                        item.q.includes(faqSearchQuery.trim()) ||
                        item.a.includes(faqSearchQuery.trim()))
                  )
                  .map((item) => {
                    const isOpen = expandedFaqId === item.id;
                    const helpfulVote = faqHelpfulMap[item.id];
                    return (
                      <div key={item.id} className="py-3.5 first:pt-2 last:pb-1">
                        <button
                          type="button"
                          onClick={() =>
                            setExpandedFaqId(isOpen ? null : item.id)
                          }
                          className="w-full flex items-center justify-between gap-3 text-right"
                        >
                          <span className="text-[14.5px] font-bold text-[#111827] dark:text-white leading-snug">
                            {item.q}
                          </span>
                          <ChevronLeft
                            className={`w-4.5 h-4.5 text-[#16A34A] dark:text-[#22C55E] shrink-0 transition-transform ${
                              isOpen ? '-rotate-90' : ''
                            }`}
                          />
                        </button>
                        {isOpen && (
                          <div className="mt-2.5 space-y-2.5">
                            <p className="text-[12.5px] text-[#6B7280] dark:text-[#8E8E99] leading-relaxed">
                              {item.a}
                            </p>
                            <div className="flex items-center justify-between pt-2 border-t border-[#ECEEF2] dark:border-white/[0.05] text-[12px]">
                              <span className="text-[#9CA3AF]">
                                آیا این پاسخ برایتان مفید بود؟
                              </span>
                              <div className="flex items-center gap-2">
                                <button
                                  type="button"
                                  onClick={() =>
                                    setFaqHelpfulMap((prev) => ({
                                      ...prev,
                                      [item.id]: 'yes',
                                    }))
                                  }
                                  className={`px-2.5 py-1 rounded-lg font-bold transition-colors ${
                                    helpfulVote === 'yes'
                                      ? 'bg-[#19B35B] text-white'
                                      : 'bg-[#F3F4F6] dark:bg-[#242430] text-[#6B7280]'
                                  }`}
                                >
                                  بلی ✓
                                </button>
                                <button
                                  type="button"
                                  onClick={() =>
                                    setFaqHelpfulMap((prev) => ({
                                      ...prev,
                                      [item.id]: 'no',
                                    }))
                                  }
                                  className={`px-2.5 py-1 rounded-lg font-bold transition-colors ${
                                    helpfulVote === 'no'
                                      ? 'bg-[#EF4444] text-white'
                                      : 'bg-[#F3F4F6] dark:bg-[#242430] text-[#6B7280]'
                                  }`}
                                >
                                  نیاز به راهنمایی
                                </button>
                              </div>
                            </div>
                          </div>
                        )}
                      </div>
                    );
                  })}
              </div>
            </div>

            {/* Bottom Support Redirect Card */}
            <div className="bg-white dark:bg-[#141816] rounded-[22px] p-4.5 border border-black/[0.03] dark:border-white/[0.07] shadow-[0_2px_12px_rgba(0,0,0,0.03)] flex items-center justify-between gap-3">
              <div>
                <div className="text-[14px] font-bold text-[#111827] dark:text-white">
                  پاسخ سؤال خود را پیدا نکردید؟
                </div>
                <div className="text-[12px] text-[#6B7280] dark:text-[#8E8E99] mt-0.5">
                  کارشناسان ما به صورت ۲۴ ساعته آماده گفتگو با شما هستند
                </div>
              </div>
              <button
                type="button"
                onClick={() => setSubView('support_chat')}
                className="px-3.5 py-2.5 rounded-xl bg-[#19B35B] text-white text-[12.5px] font-bold shrink-0 active:scale-95 transition-transform"
              >
                گفتگوی آنلاین
              </button>
            </div>
          </div>
        )}
      </div>
    );
  }

  // ============================================================================
  // MAIN TELEGRAM-STYLE PROFILE VIEW (حساب من)
  // ============================================================================
  const mainSettingsRows = [
    {
      id: 'account' as const,
      title: 'حساب کاربری',
      subtitle: 'نام و نام خانوادگی، شماره حساب، تاریخ تولد',
      icon: User,
      circleBg: 'bg-[#111512] dark:bg-[#A8E66B] text-[#A8E66B] dark:text-[#0B1F0E]',
    },
    {
      id: 'cards' as const,
      title: 'کارت‌ها و سقف تراکنش',
      subtitle: 'کارت سفید، اتصال با کد QR، سقف روزانه و ماهانه',
      icon: CreditCard,
      circleBg: 'bg-[#215928] text-white dark:bg-[#A8E66B]/18 dark:text-[#A8E66B]',
    },
    {
      id: 'security' as const,
      title: 'حریم خصوصی و امنیت',
      subtitle: 'آخرین بازدید، دستگاه‌ها، کلیدهای عبور',
      icon: KeyRound,
      circleBg: 'bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B]',
    },
    {
      id: 'appearance' as const,
      title: 'تنظیمات ظاهر',
      subtitle:
        themeMode === 'amoled'
          ? 'مشکی مطلق OLED · آیکون و اندازه متن'
          : themeMode === 'dark'
            ? 'حالت تیره · حالت شب خودکار · آیکون برنامه'
            : 'حالت روشن · حالت شب خودکار · آیکون برنامه',
      icon: Palette,
      circleBg: 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2]',
    },
    {
      id: 'notifications' as const,
      title: 'اعلان‌ها و صداها',
      subtitle:
        unreadNotifCount > 0
          ? `${toPersianDigits(unreadNotifCount)} پیام جدید · تاریخچه، صدای اعلان و صفحه قفل`
          : 'تاریخچه اعلان‌ها · حریم خصوصی صفحه قفل و صداها',
      icon: Bell,
      circleBg: 'bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B]',
    },
    {
      id: 'devices' as const,
      title: 'دستگاه‌ها',
      subtitle: `${toPersianDigits(1 + activeSessions.length)} دستگاه فعال · مدیریت نشست‌های متصل`,
      icon: Laptop,
      circleBg: 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2]',
    },
    {
      id: 'language' as const,
      title: 'زبان و فرمت نمایش',
      subtitle:
        selectedLang === 'fa'
          ? 'فارسی دری · تقویم هجری شمسی'
          : selectedLang === 'ps'
            ? 'پشتو · تقویم هجری شمسی'
            : 'English · International',
      icon: Globe,
      circleBg: 'bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B]',
    },
  ];

  return (
    <div className="pt-3 pb-8 space-y-4">
      {/* Top Floating Action Row */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              onToggleTheme();
            }}
            aria-label="تغییر تم روشن و تاریک"
            className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center active:scale-95 transition-transform"
          >
            {isDark ? <Sun className="w-4.5 h-4.5" /> : <Moon className="w-4.5 h-4.5" />}
          </button>
        </div>

        <button
          type="button"
          onClick={() => {
            triggerHaptic('selection');
            if (onOpenQr) onOpenQr();
          }}
          aria-label="بارکد QR من"
          className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center active:scale-95 transition-transform"
        >
          <QrCode className="w-4.5 h-4.5" />
        </button>
      </div>

      {/* Centered Hero Avatar + Camera Badge + Full Name + Phone/Username */}
      <div className="text-center pb-1">
        <div className="relative inline-block mx-auto">
          <div className="rounded-full p-0.5 bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A]">
            <UserAvatarRender
              avatarId={user.avatarId}
              customAvatarUrl={user.customAvatarUrl}
              fallbackName={`${firstName} ${lastName}`}
              sizeClass="w-23 h-23"
            />
          </div>
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setShowAvatarPicker((prev) => !prev);
            }}
            aria-label="تغییر عکس پروفایل"
            className="absolute bottom-0 left-0 w-9 h-9 rounded-full bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E] flex items-center justify-center shadow-sm border-2 border-[#F4F5F3] dark:border-[#0B0D0C] active:scale-95 transition-transform"
          >
            <Camera className="w-4 h-4" />
          </button>
        </div>

        <div className="flex items-center justify-center gap-1.5 mt-3">
          <h1 className="text-[20px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight">
            {firstName} {lastName}
          </h1>
          {user.isKycVerified && (
            <TelegramVerifiedBadgeSvg className="w-4.5 h-4.5 shrink-0" />
          )}
        </div>

        <p
          className="text-[13px] font-semibold text-[#505A53] dark:text-[#9EA9A1] font-mono-tabular mt-0.5"
          dir="ltr"
        >
          {formattedPhone} · @{user.username || 'yousef_af'}
        </p>

        {bioInput.trim() && (
          <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] mt-1.5 px-6 leading-relaxed">
            {bioInput}
          </p>
        )}
      </div>

      {/* Minimal Gallery-Only Photo Picker Drawer */}
      {showAvatarPicker && (
        <div className="pbank-surface-card rounded-[22px] p-4 space-y-2.5">
          <input
            ref={fileInputRef}
            type="file"
            accept="image/*"
            className="hidden"
            onChange={handleFileUpload}
          />
          <button
            type="button"
            onClick={() => fileInputRef.current?.click()}
            className="w-full h-11 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 hover:bg-[#DDF1CA] text-[#215928] dark:text-[#A8E66B] font-extrabold text-[13px] flex items-center justify-center gap-2 transition-colors"
          >
            <Upload className="w-4 h-4" />
            <span>انتخاب عکس از گالری</span>
          </button>

          {user.customAvatarUrl && (
            <button
              type="button"
              onClick={() => {
                onUpdateUser({ customAvatarUrl: undefined });
                setShowAvatarPicker(false);
              }}
              className="w-full h-10 rounded-full bg-[#FEF2F2] dark:bg-[#7F1D1D]/20 text-[#B91C1C] dark:text-[#F87171] font-bold text-[12.5px] flex items-center justify-center gap-1.5 transition-colors"
            >
              <Trash2 className="w-3.5 h-3.5" />
              <span>حذف عکس (نمایش حرف اول نام)</span>
            </button>
          )}
        </div>
      )}

      {/* CARD 1: احراز هویت حساب (Complete 4-State Platinum + Pistachio KYC Entry Card — Zero Truncation) */}
      <div className="pbank-surface-card rounded-[24px] p-4 space-y-3">
        <div className="flex items-center justify-between gap-2">
          <span className="text-[13.5px] font-black text-[#215928] dark:text-[#A8E66B]">
            احراز هویت حساب
          </span>
          <span
            className={`px-2.5 py-1 rounded-full text-[12px] font-extrabold shrink-0 ${
              kycStatus === 'verified'
                ? 'bg-[#EAF6DF] dark:bg-[#A8E66B]/16 text-[#215928] dark:text-[#A8E66B]'
                : kycStatus === 'pending'
                  ? 'bg-[#FEF3C7] dark:bg-[#78350F]/35 text-[#92400E] dark:text-[#FBBF24]'
                  : kycStatus === 'rejected'
                    ? 'bg-[#FEF2F2] dark:bg-[#7F1D1D]/30 text-[#B91C1C] dark:text-[#F87171]'
                    : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53] dark:text-[#9EA9A1]'
            }`}
          >
            {kycStatus === 'verified'
              ? 'تأیید شده'
              : kycStatus === 'pending'
                ? 'در حال بررسی'
                : kycStatus === 'rejected'
                  ? 'نیازمند اصلاح'
                  : 'تأیید نشده'}
          </span>
        </div>

        <button
          type="button"
          onClick={() => {
            triggerHaptic('selection');
            if (onOpenKycFlow) {
              onOpenKycFlow();
            } else {
              setSubView('kyc');
            }
          }}
          className="w-full py-1 flex items-center justify-between gap-3 text-right group"
        >
          <div className="flex items-start gap-3">
            <div
              className={`w-10 h-10 rounded-2xl flex items-center justify-center shrink-0 mt-0.5 ${
                kycStatus === 'verified'
                  ? 'bg-[#215928] text-white dark:bg-[#A8E66B] dark:text-[#0B1F0E]'
                  : kycStatus === 'pending'
                    ? 'bg-[#925400] text-white'
                    : kycStatus === 'rejected'
                      ? 'bg-[#B91C1C] text-white'
                      : 'bg-[#111512] dark:bg-[#272F2A] text-[#A8E66B]'
              }`}
            >
              <ShieldCheck className="w-5 h-5" />
            </div>
            <div className="space-y-0.5">
              <div className="text-[14.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2] leading-snug">
                {kycStatus === 'verified'
                  ? 'هویت بانکی شما تأیید شده است'
                  : kycStatus === 'pending'
                    ? 'مدارک شما در حال بررسی است'
                    : kycStatus === 'rejected'
                      ? 'اصلاح عکس مدارک احراز هویت'
                      : 'تأیید هویت با تذکره الکترونیکی'}
              </div>
              <div className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                {kycStatus === 'verified'
                  ? 'نام رسمی ثبت شده و تمام خدمات ارسال پول فعال است'
                  : kycStatus === 'pending'
                    ? 'نتیجه بررسی معمولاً بین ۵ تا ۳۰ دقیقه اعلام می‌شود'
                    : kycStatus === 'rejected'
                      ? user.kycRejectionReasonFa ||
                        'لطفاً فقط مرحله مشخص‌شده را دوباره عکاسی کنید'
                      : 'کمتر از ۲ دقیقه زمان می‌برد؛ ارسال پول را فعال کنید'}
              </div>
            </div>
          </div>

          <ChevronLeft className="w-4.5 h-4.5 text-[#66716A] shrink-0" />
        </button>

        {kycStatus !== 'verified' && (
          <button
            type="button"
            onClick={handleInstantTazkiraVerify}
            className="w-full min-h-[50px] rounded-full pbank-btn-primary text-[14.5px] font-extrabold flex items-center justify-center gap-2"
          >
            <ShieldCheck className="w-4.5 h-4.5" />
            <span>
              {kycStatus === 'pending'
                ? 'مشاهده وضعیت بررسی'
                : kycStatus === 'rejected'
                  ? 'اصلاح مرحله ردشده'
                  : 'شروع احراز هویت'}
            </span>
          </button>
        )}
      </div>

      {/* CARD 2: CORE WALLET SETTINGS */}
      <div className="pbank-surface-card rounded-[24px] p-2 divide-y divide-[#ECEEEB] dark:divide-[#202723]">
        {mainSettingsRows.map((row) => {
          const IconComponent = row.icon;
          return (
            <button
              key={row.id}
              type="button"
              onClick={() => {
                triggerHaptic('selection');
                setSubView(row.id);
              }}
              className="w-full px-2.5 py-3 flex items-center justify-between gap-3.5 text-right rounded-2xl hover:bg-[#F4F5F3] dark:hover:bg-[#1C221F] active:scale-[0.99] transition-all"
            >
              <div className="flex items-center gap-3.5 min-w-0">
                <div
                  className={`w-10 h-10 rounded-2xl ${row.circleBg} flex items-center justify-center shrink-0`}
                >
                  <IconComponent className="w-4.5 h-4.5" strokeWidth={2.1} />
                </div>
                <div className="min-w-0">
                  <div className="text-[14.5px] font-bold text-[#111512] dark:text-[#F3F5F2]">
                    {row.title}
                  </div>
                  <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate mt-0.5">
                    {row.subtitle}
                  </div>
                </div>
              </div>
              <ChevronLeft className="w-4 h-4 text-[#66716A] shrink-0" />
            </button>
          );
        })}
      </div>

      {/* CARD 3: PBANK PREMIUM (Minimal Surface Card Opening Unified TelegramPremiumSheet — DESIGN.md §5.1) */}
      <div className="pbank-surface-card rounded-[24px] p-2">
        <button
          type="button"
          data-testid="profile-premium-promo-banner"
          onClick={() => {
            triggerHaptic('selection');
            if (onOpenPremiumSheet) {
              onOpenPremiumSheet();
            } else {
              setSubView('premium');
            }
          }}
          className="w-full px-2.5 py-3 flex items-center justify-between gap-3.5 text-right rounded-2xl hover:bg-[#F4F5F3] dark:hover:bg-[#1C221F] active:scale-[0.99] transition-all"
        >
          <div className="flex items-center gap-3.5 min-w-0">
            <div className="w-10 h-10 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
              <Sparkles className="w-4.5 h-4.5" strokeWidth={2.2} />
            </div>
            <div className="min-w-0">
              <div className="flex items-center gap-1.5">
                <span className="text-[15.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                  پی‌بانک پریمیوم
                </span>
                <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                <span className="px-2.5 py-0.5 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] text-[12px] font-extrabold">
                  {premiumState.isActive ? 'فعال' : '۵۵٪ تخفیف ۶ ماهه'}
                </span>
              </div>
              <div className="text-[13px] text-[#505A53] dark:text-[#9EA9A1] mt-0.5">
                تیک آبی · هاله نورانی · رادار آنلاین و ۹ قابلیت ویژه
              </div>
            </div>
          </div>
          <ChevronLeft className="w-4 h-4 text-[#66716A] shrink-0" />
        </button>
      </div>

      {/* CARD 4: راهنمایی و پشتیبانی */}
      <div className="pbank-surface-card rounded-[24px] p-4 mb-4">
        <div className="text-[13px] font-extrabold text-[#215928] dark:text-[#A8E66B] mb-2">
          راهنمایی و پشتیبانی
        </div>

        <div className="divide-y divide-[#ECEEEB] dark:divide-[#202723]">
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setSubView('support');
            }}
            className="w-full py-2.5 flex items-center justify-between gap-3.5 text-right"
          >
            <div className="flex items-center gap-3.5 min-w-0">
              <div className="w-10 h-10 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
                <MessageCircle className="w-4.5 h-4.5" strokeWidth={2.1} />
              </div>
              <div className="min-w-0">
                <div className="text-[14.5px] font-bold text-[#111512] dark:text-[#F3F5F2]">
                  پشتیبانی ۲۴ ساعته پی‌بانک
                </div>
                <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate mt-0.5">
                  گفتگوی آنلاین · پیگیری تراکنش · تماس مستقیم ۱۵۲۴
                </div>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#66716A] shrink-0" />
          </button>

          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setSubView('faq');
            }}
            className="w-full py-2.5 flex items-center justify-between gap-3.5 text-right"
          >
            <div className="flex items-center gap-3.5 min-w-0">
              <div className="w-10 h-10 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shrink-0">
                <HelpCircle className="w-4.5 h-4.5" strokeWidth={2.1} />
              </div>
              <div className="min-w-0">
                <div className="text-[14.5px] font-bold text-[#111512] dark:text-[#F3F5F2]">
                  پرسش‌های متداول پی‌بانک
                </div>
                <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate mt-0.5">
                  راهنمای کارمزدها · تذکره الکترونیکی · امنیت حساب
                </div>
              </div>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#66716A] shrink-0" />
          </button>

          <button
            type="button"
            onClick={() => {
              triggerHaptic('warning');
              setShowLogoutConfirmSheet(true);
            }}
            className="w-full pt-3 pb-1.5 flex items-center justify-between gap-3.5 text-right"
          >
            <div className="flex items-center gap-3.5">
              <div className="w-10 h-10 rounded-2xl bg-[#FEECEC] dark:bg-[#7F1D1D]/25 text-[#B91C1C] dark:text-[#F87171] flex items-center justify-center shrink-0">
                <LogOut className="w-4.5 h-4.5" strokeWidth={2.1} />
              </div>
              <span className="text-[14.5px] font-bold text-[#B91C1C] dark:text-[#F87171]">
                خروج از حساب کاربری
              </span>
            </div>
          </button>
        </div>
      </div>

      {/* LOGOUT CONFIRMATION THUMB-ZONE BOTTOM SHEET */}
      {showLogoutConfirmSheet && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="خروج از حساب کاربری"
          className="fixed inset-0 z-[100] bg-black/60 backdrop-blur-sm flex items-end justify-center"
          onClick={() => setShowLogoutConfirmSheet(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-[420px] rounded-t-[28px] bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] px-6 pt-4 pb-8 space-y-4 shadow-2xl text-center"
          >
            <div className="w-10 h-1 rounded-full bg-[#DCE0DA] dark:bg-[#272F2A] mx-auto" />
            <div className="w-12 h-12 rounded-2xl bg-[#FEECEC] dark:bg-[#7F1D1D]/25 text-[#B91C1C] dark:text-[#F87171] flex items-center justify-center mx-auto">
              <LogOut className="w-6 h-6" />
            </div>
            <div className="space-y-1.5">
              <h3 className="text-[17.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                خروج از حساب پی‌بانک؟
              </h3>
              <p className="text-[13px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
                موجودی افغانی و اطلاعات حساب شما کاملاً محفوظ است. برای ورود دوباره به کد تأیید شماره موبایل نیاز خواهید داشت.
              </p>
            </div>
            <div className="grid grid-cols-2 gap-2.5 pt-2">
              <button
                type="button"
                onClick={() => setShowLogoutConfirmSheet(false)}
                className="h-12 rounded-full pbank-btn-secondary text-[14px] font-extrabold"
              >
                انصراف
              </button>
              <button
                type="button"
                onClick={() => {
                  setShowLogoutConfirmSheet(false);
                  onLogoutToOnboarding();
                }}
                className="h-12 rounded-full bg-[#B91C1C] hover:bg-[#991B1B] text-white text-[14px] font-black"
              >
                خروج از حساب
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
