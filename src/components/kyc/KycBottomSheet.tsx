import React from 'react';
import { X } from 'lucide-react';

interface KycBottomSheetProps {
  isOpen: boolean;
  onClose?: () => void;
  ariaLabel: string;
  children: React.ReactNode;
  showCloseButton?: boolean;
}

export const KycBottomSheet: React.FC<KycBottomSheetProps> = ({
  isOpen,
  onClose,
  ariaLabel,
  children,
  showCloseButton = true,
}) => {
  if (!isOpen) return null;

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label={ariaLabel}
      onClick={onClose}
      className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[3px] flex items-end justify-center p-0 sm:p-4 transition-opacity duration-200"
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className="w-full max-w-[420px] max-h-[92dvh] flex flex-col bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] rounded-t-[28px] sm:rounded-[28px] border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] shadow-[0_24px_60px_-20px_rgba(11,13,12,0.4)] overflow-hidden"
      >
        {/* Handle & Optional Close Row */}
        <div className="px-5 pt-3 pb-1 shrink-0 relative">
          <div className="w-10 h-1 rounded-full bg-[#DCE0DA] dark:bg-[#272F2A] mx-auto" />
          {showCloseButton && onClose && (
            <button
              type="button"
              onClick={onClose}
              aria-label="بستن"
              className="absolute left-4 top-3 w-12 h-12 rounded-full hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1] transition-colors"
            >
              <X className="w-5 h-5" />
            </button>
          )}
        </div>

        {/* Scrollable Sheet Body */}
        <div className="px-5 pt-2 pb-[max(1.25rem,env(safe-area-inset-bottom))] overflow-y-auto">
          {children}
        </div>
      </div>
    </div>
  );
};
