import React from 'react';
import type { PremiumAuraColorId } from '../utils/premiumUtils';
import { TelegramVerifiedBadgeSvg } from './BespokeIcons';

interface PremiumAvatarAuraProps {
  isPremium: boolean;
  auraColorId?: PremiumAuraColorId;
  /** Size preset so aura ring scales proportionally */
  size?: 'sm' | 'md' | 'lg';
  /** Whether to show the corner Verified Blue Tick badge on the avatar */
  showCornerBlueTick?: boolean;
  /** Live green online dot */
  isOnline?: boolean;
  showOnlineDot?: boolean;
  children: React.ReactNode;
}

const AURA_PALETTES: Record<
  PremiumAuraColorId,
  {
    ringGradient: string;
    softGlow: string;
  }
> = {
  gold: {
    ringGradient:
      'conic-gradient(from 180deg, #F59E0B 0deg, #FDE047 90deg, #38BDF8 180deg, #FDE047 270deg, #F59E0B 360deg)',
    softGlow: '0 0 10px 1px rgba(245, 158, 11, 0.38)',
  },
  telegram_blue: {
    ringGradient:
      'conic-gradient(from 180deg, #0EA5E9 0deg, #38BDF8 110deg, #6366F1 220deg, #38BDF8 310deg, #0EA5E9 360deg)',
    softGlow: '0 0 10px 1px rgba(14, 165, 233, 0.38)',
  },
  emerald: {
    ringGradient:
      'conic-gradient(from 180deg, #215928 0deg, #A3E063 110deg, #10B981 230deg, #A8E66B 315deg, #215928 360deg)',
    softGlow: '0 0 10px 1px rgba(163, 224, 99, 0.42)',
  },
};

export const PremiumAvatarAura: React.FC<PremiumAvatarAuraProps> = ({
  isPremium,
  auraColorId = 'gold',
  size = 'md',
  showCornerBlueTick = true,
  isOnline = false,
  showOnlineDot = false,
  children,
}) => {
  const palette = AURA_PALETTES[auraColorId] || AURA_PALETTES.gold;

  if (!isPremium) {
    return (
      <div className="relative inline-flex items-center justify-center shrink-0">
        {children}
        {showOnlineDot && isOnline && (
          <span
            title="آنلاین در پی‌بانک"
            className="absolute bottom-0 right-0 w-2.5 h-2.5 rounded-full bg-[#19B35B] ring-2 ring-white dark:ring-[#141816]"
          />
        )}
      </div>
    );
  }

  const ringPadding =
    size === 'sm' ? 'p-[2px]' : size === 'lg' ? 'p-[2.5px]' : 'p-[2px]';
  const innerGap = size === 'sm' ? 'p-[1.5px]' : 'p-[1.5px]';
  const badgeSizeClass =
    size === 'sm'
      ? 'w-3.5 h-3.5 -bottom-0.5 -left-0.5'
      : size === 'lg'
        ? 'w-4.5 h-4.5 -bottom-0.5 -left-0.5'
        : 'w-4 h-4 -bottom-0.5 -left-0.5';

  return (
    <div
      data-testid="premium-avatar-aura"
      className="relative inline-flex items-center justify-center shrink-0 select-none"
    >
      {/* Precision Luminous Halo Ring with Tight Soft Aura */}
      <div
        className={`relative rounded-full ${ringPadding} flex items-center justify-center`}
        style={{
          background: palette.ringGradient,
          boxShadow: palette.softGlow,
        }}
      >
        {/* Crisp Inner Cutout Separation Ring */}
        <div
          className={`rounded-full bg-white dark:bg-[#141816] ${innerGap} flex items-center justify-center`}
        >
          {children}
        </div>
      </div>

      {/* Corner Verified Blue Tick Badge (only when requested, avoiding duplicate inline badges) */}
      {showCornerBlueTick && (
        <span
          title="دارای تیک آبی و اشتراک پی‌بانک پریمیوم"
          className={`absolute z-20 ${badgeSizeClass} rounded-full bg-white dark:bg-[#141816] p-[1px] shadow-xs flex items-center justify-center`}
        >
          <TelegramVerifiedBadgeSvg className="w-full h-full" />
        </span>
      )}

      {/* Clean Bottom-Right Online Dot */}
      {showOnlineDot && isOnline && (
        <span
          title="آنلاین در پی‌بانک"
          className="absolute z-20 bottom-0 right-0 w-2.5 h-2.5 rounded-full bg-[#19B35B] ring-2 ring-white dark:ring-[#141816]"
        />
      )}
    </div>
  );
};
