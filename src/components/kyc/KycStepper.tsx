import React from 'react';
import { toPersianDigits } from '../../utils/pbankLogic';
import type { KycStepperMeta } from '../../utils/kycStateMachine';

interface KycStepperProps {
  meta: KycStepperMeta;
  compact?: boolean;
}

export const KycStepper: React.FC<KycStepperProps> = ({ meta }) => {
  if (!meta.visible) return null;

  const currentNumberFa = toPersianDigits(meta.currentIndex + 1);
  const totalNumberFa = toPersianDigits(meta.totalSteps);
  const progressPercent =
    meta.totalSteps <= 1
      ? 100
      : Math.round(((meta.currentIndex + 1) / meta.totalSteps) * 100);

  return (
    <div
      className="w-full space-y-2.5"
      aria-label={`مرحله ${currentNumberFa} از ${totalNumberFa}: ${meta.currentLabelFa}`}
    >
      {/* Segmented 4-step continuous track */}
      <div
        className="grid gap-1.5"
        style={{
          gridTemplateColumns: `repeat(${meta.steps.length}, minmax(0, 1fr))`,
        }}
        role="progressbar"
        aria-valuenow={progressPercent}
        aria-valuemin={0}
        aria-valuemax={100}
      >
        {meta.steps.map((item, idx) => {
          const isCompleted = idx < meta.currentIndex;
          const isCurrent = idx === meta.currentIndex;

          return (
            <div key={item.id} className="space-y-1.5">
              <div
                className={`h-1.5 rounded-full transition-colors duration-200 ${
                  isCompleted
                    ? 'bg-[#215928] dark:bg-[#A8E66B]'
                    : isCurrent
                      ? 'bg-[#A3E063] dark:bg-[#A8E66B]'
                      : 'bg-[#DCE0DA] dark:bg-[#272F2A]'
                }`}
              />
              <div
                className={`text-[12px] font-bold text-center truncate transition-colors ${
                  isCurrent
                    ? 'text-[#111512] dark:text-[#F3F5F2] font-extrabold'
                    : isCompleted
                      ? 'text-[#215928] dark:text-[#A8E66B]'
                      : 'text-[#66716A] dark:text-[#7A867E]'
                }`}
              >
                {toPersianDigits(idx + 1)}. {item.labelFa}
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
};
