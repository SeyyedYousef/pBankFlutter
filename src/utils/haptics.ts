/**
 * Telegram Mini App HapticFeedback Bridge (DESIGN.md §7.2)
 * Safely fires native iOS/Android Taptic Engine feedback inside Telegram WebApp,
 * with graceful fallback in standard mobile/desktop browsers.
 */

export type PBankHapticKind =
  | 'selection'
  | 'light'
  | 'medium'
  | 'heavy'
  | 'success'
  | 'warning'
  | 'error';

interface TelegramHapticApi {
  impactOccurred?: (style: 'light' | 'medium' | 'heavy' | 'rigid' | 'soft') => void;
  notificationOccurred?: (type: 'error' | 'success' | 'warning') => void;
  selectionChanged?: () => void;
}

interface TelegramWindow extends Window {
  Telegram?: {
    WebApp?: {
      HapticFeedback?: TelegramHapticApi;
    };
  };
}

export function triggerHaptic(kind: PBankHapticKind): void {
  if (typeof window === 'undefined') return;

  const tgHaptic = (window as TelegramWindow).Telegram?.WebApp?.HapticFeedback;

  if (tgHaptic) {
    try {
      if (kind === 'selection') {
        tgHaptic.selectionChanged?.();
        return;
      }
      if (kind === 'success' || kind === 'warning' || kind === 'error') {
        tgHaptic.notificationOccurred?.(kind);
        return;
      }
      tgHaptic.impactOccurred?.(kind);
      return;
    } catch {
      // Ignore if Telegram WebView bridge is restricted
    }
  }

  // Graceful browser fallback (subtle vibration when supported)
  if (typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function') {
    const patternMap: Record<PBankHapticKind, number | number[]> = {
      selection: 6,
      light: 8,
      medium: 14,
      heavy: 22,
      success: [12, 40, 18],
      warning: [16, 36, 16],
      error: [22, 32, 22, 32, 18],
    };
    try {
      navigator.vibrate(patternMap[kind]);
    } catch {
      // Ignore user-gesture or permission rejections
    }
  }
}
