import React from 'react';

/**
 * Bespoke Multi-Tone Vector SVG Icons & Telegram-Style Avatars
 * Replaces all system Unicode emojis with authentic high-craft vector graphics.
 */

export const PBankVaultHeroSvg: React.FC<{ className?: string }> = ({
  className = 'w-32 h-32',
}) => (
  <svg viewBox="0 0 160 160" fill="none" className={className}>
    <defs>
      <linearGradient id="pbPlatinumOuter" x1="26" y1="22" x2="134" y2="138" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#2B322E" />
        <stop offset="55%" stopColor="#161A18" />
        <stop offset="100%" stopColor="#0C0F0D" />
      </linearGradient>
      <linearGradient id="pbPlatinumRim" x1="30" y1="26" x2="130" y2="134" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#E4E9E3" stopOpacity="0.48" />
        <stop offset="50%" stopColor="#9EA9A1" stopOpacity="0.14" />
        <stop offset="100%" stopColor="#A3E063" stopOpacity="0.38" />
      </linearGradient>
    </defs>
    {/* Subtle Ground Ring */}
    <rect
      x="22"
      y="22"
      width="116"
      height="116"
      rx="36"
      fill="none"
      stroke="#A3E063"
      strokeOpacity="0.24"
      strokeWidth="1.25"
    />
    {/* Architectural Brushed Platinum Squircle */}
    <rect
      x="30"
      y="30"
      width="100"
      height="100"
      rx="30"
      fill="url(#pbPlatinumOuter)"
      stroke="url(#pbPlatinumRim)"
      strokeWidth="1.5"
    />
    {/* Precision Inner Hairline */}
    <rect
      x="39"
      y="39"
      width="82"
      height="82"
      rx="22"
      fill="none"
      stroke="rgba(243,245,242,0.09)"
      strokeWidth="1"
    />
    {/* Bold Architectural P Monogram */}
    <path
      d="M62 54H83C92.9411 54 101 62.0589 101 72C101 81.9411 92.9411 90 83 90H73V107H62V54ZM73 64V80H83C87.4183 80 91 76.4183 91 72C91 67.5817 87.4183 64 83 64H73Z"
      fill="#F3F5F2"
    />
    {/* Signature Pistachio Micro-Dot */}
    <circle cx="107" cy="53" r="6.5" fill="#A3E063" />
  </svg>
);

export const PBankLogoSvg: React.FC<{ className?: string }> = ({
  className = 'w-14 h-14',
}) => <PBankVaultHeroSvg className={className} />;

export const TelegramVerifiedBadgeSvg: React.FC<{ className?: string }> = ({
  className = 'w-4 h-4',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M12 1.8L14.8 4L18.3 3.5L19.5 6.9L22.5 8.9L21.3 12.3L22.5 15.7L19.5 17.7L18.3 21.1L14.8 20.6L12 22.8L9.2 20.6L5.7 21.1L4.5 17.7L1.5 15.7L2.7 12.3L1.5 8.9L4.5 6.9L5.7 3.5L9.2 4L12 1.8Z"
      fill="#0EA5E9"
    />
    <path
      d="M8.4 12.4L10.8 14.8L15.9 9.7"
      stroke="#FFFFFF"
      strokeWidth="2.4"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

export const AuthenticReceiveQrIconSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <rect x="3" y="3" width="7" height="7" rx="2" stroke="currentColor" strokeWidth="2" />
    <rect x="5.5" y="5.5" width="2" height="2" rx="0.5" fill="#215928" />
    <rect x="14" y="3" width="7" height="7" rx="2" stroke="currentColor" strokeWidth="2" />
    <rect x="16.5" y="5.5" width="2" height="2" rx="0.5" fill="#215928" />
    <rect x="3" y="14" width="7" height="7" rx="2" stroke="currentColor" strokeWidth="2" />
    <rect x="5.5" y="16.5" width="2" height="2" rx="0.5" fill="#A3E063" />
    <path
      d="M14 14H17V17H14V14ZM18 18H21V21H18V18ZM14 19H16V21H14V19ZM19 14H21V16H19V14Z"
      fill="currentColor"
    />
  </svg>
);

export const AuthenticSendIconSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M17 7L7 17M7 7H17V17"
      stroke="currentColor"
      strokeWidth="2.2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

export const AuthenticSwapIconSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M7 10L12 5L17 10M17 14L12 19L7 14"
      stroke="currentColor"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

export const ScannerViewfinderIconSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M4 8V6.2C4 4.985 4.985 4 6.2 4H8M16 4H17.8C19.015 4 20 4.985 20 6.2V8M20 16V17.8C20 19.015 19.015 20 17.8 20H16M8 20H6.2C4.985 20 4 19.015 4 17.8V16"
      stroke="currentColor"
      strokeWidth="1.9"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <rect
      x="6.5"
      y="8.5"
      width="11"
      height="7"
      rx="2"
      fill="currentColor"
      fillOpacity="0.12"
    />
    <path
      d="M6.5 12H17.5"
      stroke="#215928"
      strokeWidth="2"
      strokeLinecap="round"
    />
  </svg>
);

export const BalancePrivacyEyeIconSvg: React.FC<{
  hidden?: boolean;
  className?: string;
}> = ({ hidden = false, className = 'w-5 h-5' }) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M2.5 12C4.3 7.6 7.8 5.2 12 5.2C16.2 5.2 19.7 7.6 21.5 12C19.7 16.4 16.2 18.8 12 18.8C7.8 18.8 4.3 16.4 2.5 12Z"
      fill="currentColor"
      fillOpacity="0.08"
      stroke="currentColor"
      strokeWidth="1.85"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <circle
      cx="12"
      cy="12"
      r="3"
      fill="#A3E063"
      fillOpacity="0.35"
      stroke="currentColor"
      strokeWidth="1.85"
    />
    {hidden && (
      <path
        d="M4.2 4.2L19.8 19.8"
        stroke="currentColor"
        strokeWidth="2"
        strokeLinecap="round"
      />
    )}
  </svg>
);

export const PhantomSendPaperPlaneSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M20.5 3.5L3.8 10.2C3.1 10.5 3.1 11.5 3.9 11.7L10.6 13.4L12.3 20.1C12.5 20.9 13.5 20.9 13.8 20.2L20.5 3.5Z"
      stroke="currentColor"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <path
      d="M10.7 13.3L15.5 8.5"
      stroke="currentColor"
      strokeWidth="2"
      strokeLinecap="round"
    />
  </svg>
);

export const PhantomReceiveChargeSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <rect x="3.5" y="3.5" width="6.5" height="6.5" rx="1.8" stroke="currentColor" strokeWidth="1.9" />
    <rect x="14" y="3.5" width="6.5" height="6.5" rx="1.8" stroke="currentColor" strokeWidth="1.9" />
    <rect x="3.5" y="14" width="6.5" height="6.5" rx="1.8" stroke="currentColor" strokeWidth="1.9" />
    <path
      d="M17.25 14V20.5M14 17.25H20.5"
      stroke="currentColor"
      strokeWidth="2.1"
      strokeLinecap="round"
    />
  </svg>
);

export const TonhubFloatingCardsArtSvg: React.FC<{ className?: string }> = ({
  className = 'w-32 h-22',
}) => (
  <svg viewBox="0 0 148 96" fill="none" className={className}>
    <defs>
      <linearGradient id="darkCardGrad" x1="45" y1="22" x2="138" y2="88" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#2A312C" />
        <stop offset="100%" stopColor="#0E110F" />
      </linearGradient>
      <linearGradient id="pistachioCardGrad" x1="8" y1="8" x2="108" y2="78" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#A3E063" />
        <stop offset="55%" stopColor="#438A3B" />
        <stop offset="100%" stopColor="#142C18" />
      </linearGradient>
    </defs>

    {/* Back Obsidian Card (Rotated +8 deg) */}
    <g transform="rotate(9 96 56)">
      <rect
        x="52"
        y="26"
        width="82"
        height="52"
        rx="10"
        fill="url(#darkCardGrad)"
        stroke="rgba(255,255,255,0.22)"
        strokeWidth="1"
      />
      <path
        d="M58 46C72 38 88 54 128 40"
        stroke="rgba(255,255,255,0.12)"
        strokeWidth="2"
        strokeLinecap="round"
      />
      <text
        x="112"
        y="69"
        textAnchor="middle"
        fill="#FFFFFF"
        fontSize="7.5"
        fontWeight="900"
        fontFamily="Inter, sans-serif"
      >
        PBANK
      </text>
      <text
        x="72"
        y="69"
        textAnchor="middle"
        fill="rgba(255,255,255,0.6)"
        fontSize="6.5"
        fontFamily="JetBrains Mono, monospace"
      >
        9040
      </text>
    </g>

    {/* Front Pistachio Card (Rotated -12 deg) */}
    <g transform="rotate(-12 56 44)">
      <rect
        x="14"
        y="16"
        width="84"
        height="54"
        rx="11"
        fill="url(#pistachioCardGrad)"
        stroke="rgba(255,255,255,0.45)"
        strokeWidth="1.2"
      />
      <path
        d="M18 36C36 24 58 48 94 28"
        stroke="rgba(255,255,255,0.26)"
        strokeWidth="3"
        strokeLinecap="round"
      />
      <path
        d="M18 48C38 36 62 58 94 40"
        stroke="rgba(255,255,255,0.18)"
        strokeWidth="2"
        strokeLinecap="round"
      />
      <circle cx="26" cy="28" r="4.5" fill="rgba(255,255,255,0.9)" />
      <text
        x="52"
        y="30.5"
        textAnchor="middle"
        fill="#FFFFFF"
        fontSize="7.5"
        fontWeight="800"
        fontFamily="Inter, sans-serif"
      >
        Pishgam
      </text>
      <text
        x="78"
        y="61"
        textAnchor="middle"
        fill="#FFFFFF"
        fontSize="8.5"
        fontWeight="900"
        fontFamily="Inter, sans-serif"
      >
        AFN
      </text>
      <text
        x="34"
        y="61"
        textAnchor="middle"
        fill="rgba(255,255,255,0.85)"
        fontSize="6.5"
        fontFamily="JetBrains Mono, monospace"
      >
        4815
      </text>
    </g>
  </svg>
);

export const CurrencyBadgeSvg: React.FC<{
  code: 'AFN' | 'USD' | 'EUR' | 'IRR' | 'PKR';
  className?: string;
}> = ({ code, className = 'w-10 h-10' }) => {
  const configs = {
    AFN: { bg1: '#235928', bg2: '#111512', symbol: 'AFN', sub: 'افغانی' },
    USD: { bg1: '#15803D', bg2: '#14532D', symbol: '$', sub: 'USD' },
    EUR: { bg1: '#334155', bg2: '#0F172A', symbol: '€', sub: 'EUR' },
    IRR: { bg1: '#925400', bg2: '#5C3400', symbol: 'T', sub: 'تومان' },
    PKR: { bg1: '#215928', bg2: '#0E2412', symbol: '₨', sub: 'کلدار' },
  }[code];

  return (
    <svg viewBox="0 0 44 44" fill="none" className={className}>
      <defs>
        <linearGradient id={`grad-${code}`} x1="0" y1="0" x2="44" y2="44" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor={configs.bg1} />
          <stop offset="100%" stopColor={configs.bg2} />
        </linearGradient>
      </defs>
      <circle cx="22" cy="22" r="22" fill={`url(#grad-${code})`} />
      <circle cx="22" cy="22" r="20.5" stroke="rgba(255,255,255,0.22)" strokeWidth="1" />
      <text
        x="22"
        y="27"
        textAnchor="middle"
        fill="#FFFFFF"
        fontSize={code === 'AFN' ? '11' : '16'}
        fontWeight="800"
        fontFamily="Plus Jakarta Sans, sans-serif"
      >
        {configs.symbol}
      </text>
    </svg>
  );
};

export interface TelegramAvatarPreset {
  id: string;
  labelFa: string;
  bgFrom: string;
  bgTo: string;
  photoUrl: string;
  svgPath?: React.ReactNode;
}

export const TELEGRAM_AVATAR_PRESETS: TelegramAvatarPreset[] = [];

export const UserAvatarRender: React.FC<{
  avatarId?: string;
  customImageUrl?: string | null;
  customAvatarUrl?: string | null;
  fallbackName?: string;
  size?: 'sm' | 'md' | 'lg';
  sizeClass?: string;
}> = ({
  customImageUrl,
  customAvatarUrl,
  fallbackName,
  size = 'md',
  sizeClass,
}) => {
  const resolvedSizeClass =
    sizeClass ||
    (size === 'sm' ? 'w-10 h-10' : size === 'lg' ? 'w-20 h-20' : 'w-12 h-12');
  const uploadedPhoto = customAvatarUrl || customImageUrl || null;

  if (uploadedPhoto) {
    return (
      <img
        src={uploadedPhoto}
        alt={fallbackName || 'تصویر پروفایل'}
        referrerPolicy="no-referrer"
        className={`${resolvedSizeClass} rounded-full object-cover border border-white/25 shrink-0 block`}
      />
    );
  }

  const rawName = (fallbackName || 'U').trim().replace(/^@/, '');
  const firstLetter = (rawName.charAt(0) || 'U').toUpperCase();

  // Dynamic font size proportional to avatar container size
  const textSizeClass =
    resolvedSizeClass.includes('w-23') ||
    resolvedSizeClass.includes('w-24') ||
    resolvedSizeClass.includes('w-20')
      ? 'text-[30px]'
      : resolvedSizeClass.includes('w-16') || resolvedSizeClass.includes('w-14')
        ? 'text-[22px]'
        : resolvedSizeClass.includes('w-12') || resolvedSizeClass.includes('w-11')
          ? 'text-[17px]'
          : 'text-[15px]';

  return (
    <div
      aria-label={fallbackName || 'تصویر پروفایل'}
      className={`${resolvedSizeClass} rounded-full bg-gradient-to-br from-[#2B322E] via-[#171C19] to-[#0D100E] text-[#A3E063] font-black ${textSizeClass} flex items-center justify-center shrink-0 select-none border border-[#DCE0DA]/40 dark:border-white/15`}
    >
      <span className="leading-none">{firstLetter}</span>
    </div>
  );
};

/**
 * Pixel-accurate Reference-1 Icons (Transfer Circle, Request Circle, Statistics, Get Plan Badge, 5 Real Portrait Avatars, Dark Brand Circles)
 */
export const RefTransferCircleIconSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M19.5 12C19.5 16.1421 16.1421 19.5 12 19.5C7.85786 19.5 4.5 16.1421 4.5 12C4.5 7.85786 7.85786 4.5 12 4.5"
      stroke="currentColor"
      strokeWidth="1.8"
      strokeLinecap="round"
    />
    <path
      d="M13 11L19.5 4.5M19.5 4.5H15M19.5 4.5V9"
      stroke="currentColor"
      strokeWidth="1.8"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

export const RefRequestCircleIconSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M19.5 12C19.5 16.1421 16.1421 19.5 12 19.5C7.85786 19.5 4.5 16.1421 4.5 12C4.5 7.85786 7.85786 4.5 12 4.5"
      stroke="currentColor"
      strokeWidth="1.8"
      strokeLinecap="round"
    />
    <path
      d="M19.5 4.5L13 11M13 11H17.5M13 11V6.5"
      stroke="currentColor"
      strokeWidth="1.8"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

export const RefStatisticsIconSvg: React.FC<{ className?: string }> = ({
  className = 'w-3.5 h-3.5',
}) => (
  <svg viewBox="0 0 20 20" fill="none" className={className}>
    <circle cx="10" cy="10" r="7.5" stroke="currentColor" strokeWidth="1.6" />
    <path
      d="M10 2.5V10L15.2 15.2"
      stroke="currentColor"
      strokeWidth="1.6"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

export const RefGetPlanCrownBadgeSvg: React.FC<{ className?: string }> = ({
  className = 'w-11 h-11',
}) => (
  <svg viewBox="0 0 48 48" fill="none" className={className}>
    <defs>
      <linearGradient id="premPlatinum" x1="6" y1="6" x2="42" y2="42" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#2A312C" />
        <stop offset="100%" stopColor="#111512" />
      </linearGradient>
    </defs>
    <circle cx="24" cy="24" r="22.5" fill="url(#premPlatinum)" stroke="rgba(163,224,99,0.45)" strokeWidth="1.2" />
    <circle cx="24" cy="24" r="13.5" fill="#A3E063" />
    <path
      d="M18.2 26.8L19.5 20.8L22.4 23.1L24 19.3L25.6 23.1L28.5 20.8L29.8 26.8H18.2Z"
      fill="#0E2412"
    />
    <rect x="19" y="27.8" width="10" height="1.5" rx="0.75" fill="#0E2412" />
  </svg>
);

const CONTACT_REAL_PHOTOS: { url: string; alt: string }[] = [
  { url: '/avatars/contact-ahmad.jpg', alt: 'احمد ولی قاسمی' },
  { url: '/avatars/contact-maryam.jpg', alt: 'مریم صدیقی' },
  { url: '/avatars/contact-nasir.jpg', alt: 'حاجی نصیر احمد' },
  { url: '/avatars/contact-farhad.jpg', alt: 'فرهاد کریمی' },
  { url: '/avatars/contact-sara.jpg', alt: 'سارا رحیمی' },
  { url: '/avatars/preset-2.jpg', alt: 'بلال احمدزی' },
  { url: '/avatars/preset-3.jpg', alt: 'زهرا نادری' },
  { url: '/avatars/preset-4.jpg', alt: 'طارق منصور' },
  { url: '/avatars/preset-5.jpg', alt: 'فرشته امیری' },
];

export const RefContactCharacterAvatarSvg: React.FC<{
  index: number;
  photoUrl?: string;
  altText?: string;
  className?: string;
}> = ({ index, photoUrl, altText, className = 'w-9 h-9' }) => {
  const photo = CONTACT_REAL_PHOTOS[index % CONTACT_REAL_PHOTOS.length];

  return (
    <img
      src={photoUrl || photo.url}
      alt={altText || photo.alt}
      referrerPolicy="no-referrer"
      className={`${className} rounded-full object-cover border border-white/40 shrink-0 block`}
    />
  );
};

export const RefTransactionBrandIconSvg: React.FC<{
  variant:
    | 'roshan'
    | 'etisalat'
    | 'breshna'
    | 'incoming'
    | 'outgoing'
    | 'transfer'
    | 'figma'
    | 'netflix';
  className?: string;
}> = ({ variant, className = 'w-11 h-11' }) => {
  return (
    <svg viewBox="0 0 44 44" fill="none" className={`${className} rounded-[15px] shrink-0`}>
      <rect
        x="0.5"
        y="0.5"
        width="43"
        height="43"
        rx="14.5"
        fill={
          variant === 'incoming'
            ? 'rgba(163, 224, 99, 0.22)'
            : variant === 'roshan'
              ? 'rgba(185, 28, 28, 0.09)'
              : variant === 'etisalat'
                ? 'rgba(33, 89, 40, 0.10)'
                : variant === 'breshna'
                  ? 'rgba(146, 84, 0, 0.10)'
                  : 'rgba(80, 90, 83, 0.10)'
        }
        stroke={
          variant === 'incoming'
            ? 'rgba(33, 89, 40, 0.24)'
            : variant === 'roshan'
              ? 'rgba(185, 28, 28, 0.20)'
              : variant === 'etisalat'
                ? 'rgba(33, 89, 40, 0.22)'
                : variant === 'breshna'
                  ? 'rgba(146, 84, 0, 0.22)'
                  : 'rgba(80, 90, 83, 0.20)'
        }
      />
      {(variant === 'roshan' || variant === 'figma') && (
        <g>
          <rect
            x="15"
            y="11.5"
            width="14"
            height="21"
            rx="3.5"
            stroke="#EF4444"
            strokeWidth="2"
          />
          <circle cx="22" cy="28.5" r="1.2" fill="#EF4444" />
          <path
            d="M19 16.5C20.5 15 23.5 15 25 16.5"
            stroke="#EF4444"
            strokeWidth="1.8"
            strokeLinecap="round"
          />
        </g>
      )}
      {(variant === 'etisalat' || variant === 'netflix') && (
        <g>
          <rect
            x="15"
            y="11.5"
            width="14"
            height="21"
            rx="3.5"
            stroke="#10B981"
            strokeWidth="2"
          />
          <circle cx="22" cy="28.5" r="1.2" fill="#10B981" />
          <path
            d="M19 16.5H25M19 20H23"
            stroke="#10B981"
            strokeWidth="1.8"
            strokeLinecap="round"
          />
        </g>
      )}
      {variant === 'breshna' && (
        <path
          d="M23.5 12L15.5 23H22L20.5 32L28.5 21H22L23.5 12Z"
          fill="#F59E0B"
          fillOpacity="0.25"
          stroke="#D97706"
          strokeWidth="2"
          strokeLinejoin="round"
        />
      )}
      {variant === 'incoming' && (
        <path
          d="M27.5 16.5L16.5 27.5M16.5 27.5H25.5M16.5 27.5V18.5"
          stroke="#215928"
          strokeWidth="2.3"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
      )}
      {(variant === 'outgoing' || variant === 'transfer') && (
        <path
          d="M16.5 27.5L27.5 16.5M27.5 16.5H18.5M27.5 16.5V25.5"
          stroke="#505A53"
          strokeWidth="2.3"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
      )}
    </svg>
  );
};

export const SupportHeadsetIconSvg: React.FC<{ className?: string }> = ({
  className = 'w-5 h-5',
}) => (
  <svg viewBox="0 0 24 24" fill="none" className={className}>
    <path
      d="M4.5 12.5V11.5C4.5 7.358 7.858 4 12 4C16.142 4 19.5 7.358 19.5 11.5V12.5"
      stroke="currentColor"
      strokeWidth="1.9"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <rect
      x="3.2"
      y="11.2"
      width="3.6"
      height="6"
      rx="1.8"
      fill="#A3E063"
      fillOpacity="0.32"
      stroke="currentColor"
      strokeWidth="1.8"
    />
    <rect
      x="17.2"
      y="11.2"
      width="3.6"
      height="6"
      rx="1.8"
      fill="#A3E063"
      fillOpacity="0.32"
      stroke="currentColor"
      strokeWidth="1.8"
    />
    <path
      d="M19.2 17.2C18.8 19.4 17 20.8 14.6 20.8H13"
      stroke="currentColor"
      strokeWidth="1.85"
      strokeLinecap="round"
    />
    <rect
      x="10.2"
      y="19.6"
      width="3.2"
      height="2.2"
      rx="1.1"
      fill="#215928"
    />
  </svg>
);


