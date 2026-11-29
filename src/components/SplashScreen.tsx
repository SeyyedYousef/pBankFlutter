import React, { useEffect, useState } from 'react';
import { PBankVaultHeroSvg } from './BespokeIcons';

interface SplashScreenProps {
  onFinished: () => void;
  themeMode?: 'light' | 'dark' | 'amoled';
  durationMs?: number;
}

/**
 * Ultra-Minimal DESIGN.md Bank-Grade Splash Screen (`صفحه آغازین پی‌بانک`).
 *
 * Displays ONLY the PBank Brushed Metallic Platinum monogram logo in the dead center
 * of the viewport with zero text, adapting automatically to the user's device/app theme:
 *   - Platinum Daylight: `#F4F5F3`
 *   - Obsidian Dark:     `#0B0D0C`
 *   - True AMOLED:       `#000000`
 */
export const SplashScreen: React.FC<SplashScreenProps> = ({
  onFinished,
  themeMode,
  durationMs = 2000,
}) => {
  const [exiting, setExiting] = useState(false);
  const [systemPrefersDark, setSystemPrefersDark] = useState<boolean>(() => {
    if (typeof window !== 'undefined' && typeof window.matchMedia === 'function') {
      return window.matchMedia('(prefers-color-scheme: dark)').matches;
    }
    return false;
  });

  useEffect(() => {
    if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') {
      return;
    }
    const mq = window.matchMedia('(prefers-color-scheme: dark)');
    const handler = (e: MediaQueryListEvent) => setSystemPrefersDark(e.matches);
    mq.addEventListener('change', handler);
    return () => mq.removeEventListener('change', handler);
  }, []);

  useEffect(() => {
    const params =
      typeof window !== 'undefined'
        ? new URLSearchParams(window.location.search)
        : null;
    if (params?.get('splash') === 'hold') {
      return;
    }

    const fadeTimer = window.setTimeout(() => {
      setExiting(true);
    }, Math.max(300, durationMs - 260));

    const doneTimer = window.setTimeout(() => {
      onFinished();
    }, durationMs);

    return () => {
      window.clearTimeout(fadeTimer);
      window.clearTimeout(doneTimer);
    };
  }, [durationMs, onFinished]);

  const resolvedTheme =
    themeMode ?? (systemPrefersDark ? 'dark' : 'light');

  const canvasBg =
    resolvedTheme === 'amoled'
      ? '#000000'
      : resolvedTheme === 'dark'
        ? '#0B0D0C'
        : '#F4F5F3';

  return (
    <div
      role="status"
      aria-label="پی‌بانک"
      data-testid="pbank-splash-screen"
      data-theme={resolvedTheme}
      onClick={onFinished}
      className={`fixed inset-0 z-[130] flex items-center justify-center select-none cursor-pointer transition-opacity duration-300 ${
        exiting ? 'opacity-0 pointer-events-none' : 'opacity-100'
      }`}
      style={{ backgroundColor: canvasBg }}
    >
      <PBankVaultHeroSvg className="w-32 h-32" />
    </div>
  );
};
