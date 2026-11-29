import React, { useEffect, useState } from 'react';
import { createPortal } from 'react-dom';
import { registerSW } from 'virtual:pwa-register';
import { Check, Copy, Download, ExternalLink, Smartphone, WifiOff, X } from 'lucide-react';
import { triggerHaptic } from '../utils/haptics';

// Register service worker for automatic offline caching
if (typeof window !== 'undefined') {
  registerSW({
    immediate: true,
  });
}

interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed'; platform: string }>;
}

export function usePWAInstall() {
  const [deferredPrompt, setDeferredPrompt] =
    useState<BeforeInstallPromptEvent | null>(null);
  const [isInstalled, setIsInstalled] = useState(false);
  const [isIOS, setIsIOS] = useState(false);
  const [isInIframe, setIsInIframe] = useState(false);

  useEffect(() => {
    const isStandalone =
      window.matchMedia('(display-mode: standalone)').matches ||
      (window.navigator as unknown as { standalone?: boolean }).standalone ===
        true;
    setIsInstalled(isStandalone);

    const userAgent = window.navigator.userAgent.toLowerCase();
    setIsIOS(/iphone|ipad|ipod/.test(userAgent));

    try {
      setIsInIframe(window.self !== window.top);
    } catch {
      setIsInIframe(true);
    }

    const handleBeforeInstallPrompt = (e: Event) => {
      e.preventDefault();
      setDeferredPrompt(e as BeforeInstallPromptEvent);
    };

    const handleAppInstalled = () => {
      setIsInstalled(true);
      setDeferredPrompt(null);
    };

    window.addEventListener('beforeinstallprompt', handleBeforeInstallPrompt);
    window.addEventListener('appinstalled', handleAppInstalled);

    return () => {
      window.removeEventListener(
        'beforeinstallprompt',
        handleBeforeInstallPrompt
      );
      window.removeEventListener('appinstalled', handleAppInstalled);
    };
  }, []);

  const install = async () => {
    if (!deferredPrompt) return false;
    await deferredPrompt.prompt();
    const { outcome } = await deferredPrompt.userChoice;
    if (outcome === 'accepted') {
      setIsInstalled(true);
      setDeferredPrompt(null);
      return true;
    }
    return false;
  };

  return {
    isInstallable: !!deferredPrompt,
    isInstalled,
    isIOS,
    isInIframe,
    install,
  };
}

export function useOnlineStatus() {
  const [isOnline, setIsOnline] = useState(
    typeof navigator !== 'undefined' ? navigator.onLine : true
  );

  useEffect(() => {
    const handleOnline = () => setIsOnline(true);
    const handleOffline = () => setIsOnline(false);

    window.addEventListener('online', handleOnline);
    window.addEventListener('offline', handleOffline);

    return () => {
      window.removeEventListener('online', handleOnline);
      window.removeEventListener('offline', handleOffline);
    };
  }, []);

  return isOnline;
}

export const OfflineIndicator: React.FC = () => {
  const isOnline = useOnlineStatus();

  if (isOnline) return null;

  return (
    <div
      dir="rtl"
      className="fixed top-3 inset-x-4 max-w-[388px] mx-auto z-[90] flex items-center justify-between gap-2.5 rounded-2xl bg-[#111512] dark:bg-[#1C221F] border border-[#272F2A] px-3.5 py-2.5 text-[12px] font-bold text-[#F3F5F2] shadow-lg"
    >
      <div className="flex items-center gap-2">
        <span className="w-2 h-2 rounded-full bg-[#9FE870] animate-pulse shrink-0" />
        <span>حالت آفلاین فعال است — نسخه ذخیره‌شده بدون اینترنت کار می‌کند</span>
      </div>
      <WifiOff className="w-4 h-4 text-[#9FE870] shrink-0" />
    </div>
  );
};

interface PWAInstallButtonProps {
  variant?: 'icon' | 'compact';
}

export const PWAInstallButton: React.FC<PWAInstallButtonProps> = ({
  variant = 'icon',
}) => {
  const { isInstallable, isInstalled, isIOS, isInIframe, install } =
    usePWAInstall();
  const [showGuideModal, setShowGuideModal] = useState(false);
  const [copiedUrl, setCopiedUrl] = useState(false);

  if (isInstalled) {
    return null;
  }

  const appUrl =
    typeof window !== 'undefined' ? window.location.origin : '';

  const handleClick = async () => {
    triggerHaptic('light');
    if (isInstallable && !isInIframe) {
      const accepted = await install();
      if (!accepted) {
        setShowGuideModal(true);
      }
      return;
    }
    setShowGuideModal(true);
  };

  const handleCopyUrl = async () => {
    triggerHaptic('selection');
    try {
      await navigator.clipboard.writeText(appUrl);
      setCopiedUrl(true);
      setTimeout(() => setCopiedUrl(false), 2200);
    } catch {
      setCopiedUrl(false);
    }
  };

  return (
    <>
      {variant === 'compact' ? (
        <button
          type="button"
          onClick={handleClick}
          aria-label="نصب آفلاین پی‌بانک"
          className="h-10 px-3.5 rounded-full bg-white dark:bg-[#141816] hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:scale-95 border border-[#DCE0DA] dark:border-[#272F2A] flex items-center gap-1.5 text-[12px] font-extrabold text-[#111512] dark:text-[#F3F5F2] transition-all"
        >
          <Download className="w-3.5 h-3.5 text-[#163300] dark:text-[#9FE870]" />
          <span>نصب اپ آفلاین</span>
        </button>
      ) : (
        <button
          type="button"
          onClick={handleClick}
          aria-label="نصب آفلاین پی‌بانک"
          title="نصب آفلاین پی‌بانک"
          className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:scale-95 border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] transition-all"
        >
          <Download className="w-5 h-5" />
        </button>
      )}

      {showGuideModal &&
        typeof document !== 'undefined' &&
        createPortal(
          <div
            dir="rtl"
            className="fixed inset-0 z-[120] flex items-end sm:items-center justify-center bg-black/60 backdrop-blur-[2px] p-4"
            onClick={() => setShowGuideModal(false)}
          >
            <div
              className="w-full max-w-[390px] rounded-[24px] bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] p-5 text-right shadow-2xl"
              onClick={(e) => e.stopPropagation()}
            >
              <div className="flex items-center justify-between mb-3">
                <div className="flex items-center gap-2.5">
                  <div className="w-10 h-10 rounded-xl bg-[#0F1711] flex items-center justify-center border border-[#272F2A]">
                    <Smartphone className="w-5 h-5 text-[#9FE870]" />
                  </div>
                  <div>
                    <h3 className="text-[16px] font-black text-[#111512] dark:text-[#F3F5F2]">
                      نصب آفلاین پی‌بانک
                    </h3>
                    <p className="text-[12px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
                      استفاده بدون اینترنت روی موبایل و کمپیوتر
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => setShowGuideModal(false)}
                  aria-label="بستن"
                  className="w-8 h-8 rounded-full bg-[#F3F5F2] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1]"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>

              {isInstallable && (
                <button
                  type="button"
                  onClick={async () => {
                    await install();
                    setShowGuideModal(false);
                  }}
                  className="w-full h-12 mb-3 rounded-xl bg-[#9FE870] hover:bg-[#8FD960] active:scale-[0.98] text-[#111512] font-black text-[14px] flex items-center justify-center gap-2 transition-all"
                >
                  <Download className="w-4 h-4" />
                  <span>نصب مستقیم روی دستگاه</span>
                </button>
              )}

              <div className="rounded-2xl bg-[#F3F5F2] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] p-3.5 space-y-3 text-[12.5px] leading-6 text-[#111512] dark:text-[#F3F5F2]">
                <div>
                  <p className="font-extrabold text-[#163300] dark:text-[#9FE870] mb-1">
                    ۱. باز کردن لینک مستقیم در مرورگر
                  </p>
                  <p className="text-[#505A53] dark:text-[#9EA9A1] text-[12px]">
                    مرورگرها اجازه نصب مستقیم از داخل قاب پیش‌نمایش (iframe) را نمی‌دهند. ابتدا لینک زیر را کپی کرده و در تب جدید مرورگر (Chrome یا Safari) باز کنید:
                  </p>
                  <div className="mt-2 flex items-center gap-2">
                    <button
                      type="button"
                      onClick={handleCopyUrl}
                      className="flex-1 h-10 px-3 rounded-xl bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-between text-[12px] font-bold"
                    >
                      <span className="truncate font-mono-tabular text-left" dir="ltr">
                        {appUrl}
                      </span>
                      <span className="flex items-center gap-1 text-[#163300] dark:text-[#9FE870] shrink-0 mr-2">
                        {copiedUrl ? (
                          <>
                            <Check className="w-3.5 h-3.5" />
                            <span>کپی شد</span>
                          </>
                        ) : (
                          <>
                            <Copy className="w-3.5 h-3.5" />
                            <span>کپی لینک</span>
                          </>
                        )}
                      </span>
                    </button>
                    <a
                      href={appUrl}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="h-10 px-3 rounded-xl bg-[#0F1711] text-[#9FE870] flex items-center gap-1 text-[12px] font-extrabold shrink-0"
                    >
                      <ExternalLink className="w-3.5 h-3.5" />
                      <span>تب جدید</span>
                    </a>
                  </div>
                </div>

                <div className="border-t border-[#DCE0DA] dark:border-[#272F2A] pt-2.5">
                  <p className="font-extrabold text-[#163300] dark:text-[#9FE870] mb-0.5">
                    ۲. نصب روی موبایل یا کمپیوتر
                  </p>
                  {isIOS ? (
                    <p className="text-[#505A53] dark:text-[#9EA9A1] text-[12px]">
                      در مرورگر <strong>Safari</strong> دکمه <strong>Share</strong> (مربع با فلش رو به بالا) را بزنید و گزینه <strong>Add to Home Screen</strong> را انتخاب کنید.
                    </p>
                  ) : (
                    <ul className="text-[#505A53] dark:text-[#9EA9A1] text-[12px] space-y-1 list-disc pr-4">
                      <li>
                        <strong>اندروید (Chrome):</strong> منوی سه‌نقطه بالا را بزنید و <strong>Install app</strong> یا <strong>Add to Home screen</strong> را انتخاب کنید.
                      </li>
                      <li>
                        <strong>آیفون (Safari):</strong> دکمه <strong>Share</strong> پایین صفحه و سپس <strong>Add to Home Screen</strong> را بزنید.
                      </li>
                      <li>
                        <strong>کمپیوتر (Chrome / Edge):</strong> در سمت راست نوار آدرس روی آیکون <strong>نصب (Install)</strong> کلیک کنید.
                      </li>
                    </ul>
                  )}
                </div>
              </div>

              <button
                type="button"
                onClick={() => setShowGuideModal(false)}
                className="mt-4 w-full h-11 rounded-xl bg-[#111512] dark:bg-[#9FE870] text-white dark:text-[#111512] text-[13px] font-black transition-all"
              >
                متوجه شدم
              </button>
            </div>
          </div>,
          document.body
        )}
    </>
  );
};
