import React from 'react';
import { Check, Eye,Maximize2, Sun } from 'lucide-react';
import type { KycCaptureSlot } from '../../utils/kycStateMachine';

export const REAL_KYC_ASSETS: Record<KycCaptureSlot, string> = {
  front: '/assets/kyc/etazkira_front_real.jpg',
  back: '/assets/kyc/etazkira_back_real.jpg',
  selfie: '/assets/kyc/etazkira_selfie_real.jpg',
};

export const AfghanETazkiraFrontIllustration: React.FC<{
  className?: string;
}> = ({ className = 'w-full' }) => (
  <div className={`space-y-3 ${className}`}>
    <div className="relative w-full aspect-[1.586/1] rounded-[20px] overflow-hidden bg-[#ECEEEB] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A]">
      <img
        src={REAL_KYC_ASSETS.front}
        alt="نمونه روی تذکره الکترونیکی افغانستان"
        referrerPolicy="no-referrer"
        className="w-full h-full object-cover"
      />
      {/* Corner alignment frame */}
      <span className="pointer-events-none absolute top-3 right-3 w-6 h-6 border-t-[3px] border-r-[3px] border-[#A3E063] rounded-tr-lg" />
      <span className="pointer-events-none absolute top-3 left-3 w-6 h-6 border-t-[3px] border-l-[3px] border-[#A3E063] rounded-tl-lg" />
      <span className="pointer-events-none absolute bottom-3 right-3 w-6 h-6 border-b-[3px] border-r-[3px] border-[#A3E063] rounded-br-lg" />
      <span className="pointer-events-none absolute bottom-3 left-3 w-6 h-6 border-b-[3px] border-l-[3px] border-[#A3E063] rounded-bl-lg" />
    </div>
    <div className="flex items-center justify-between px-1 text-[12.5px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
      <span>نمونه روی تذکره الکترونیکی</span>
      <span className="text-[#215928] dark:text-[#A8E66B]">
        چهار گوشه کارت داخل کادر
      </span>
    </div>
  </div>
);

export const AfghanETazkiraBackIllustration: React.FC<{
  className?: string;
}> = ({ className = 'w-full' }) => (
  <div className={`space-y-3 ${className}`}>
    <div className="relative w-full aspect-[1.586/1] rounded-[20px] overflow-hidden bg-[#ECEEEB] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A]">
      <img
        src={REAL_KYC_ASSETS.back}
        alt="نمونه پشت تذکره الکترونیکی افغانستان"
        referrerPolicy="no-referrer"
        className="w-full h-full object-cover"
      />
      <span className="pointer-events-none absolute top-3 right-3 w-6 h-6 border-t-[3px] border-r-[3px] border-[#A3E063] rounded-tr-lg" />
      <span className="pointer-events-none absolute top-3 left-3 w-6 h-6 border-t-[3px] border-l-[3px] border-[#A3E063] rounded-tl-lg" />
      <span className="pointer-events-none absolute bottom-3 right-3 w-6 h-6 border-b-[3px] border-r-[3px] border-[#A3E063] rounded-br-lg" />
      <span className="pointer-events-none absolute bottom-3 left-3 w-6 h-6 border-b-[3px] border-l-[3px] border-[#A3E063] rounded-bl-lg" />
    </div>
    <div className="flex items-center justify-between px-1 text-[12.5px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
      <span>نمونه پشت تذکره الکترونیکی</span>
      <span className="text-[#215928] dark:text-[#A8E66B]">
        کارت کاملاً صاف و بدون انعکاس نور
      </span>
    </div>
  </div>
);

export const AfghanSelfieGuideIllustration: React.FC<{
  className?: string;
}> = ({ className = 'w-full' }) => (
  <div className={`flex flex-col items-center space-y-3 ${className}`}>
    <div className="relative w-[176px] h-[224px] rounded-[32px] overflow-hidden bg-[#ECEEEB] dark:bg-[#1C221F] border-2 border-[#215928]/35 dark:border-[#A8E66B]/45">
      <img
        src={REAL_KYC_ASSETS.selfie}
        alt="نمونه عکس سلفی زنده"
        referrerPolicy="no-referrer"
        className="w-full h-full object-cover"
      />
      <div className="pointer-events-none absolute inset-3 rounded-[50%] border-2 border-dashed border-[#A3E063]" />
    </div>
    <div className="text-[12.5px] font-bold text-[#215928] dark:text-[#A8E66B] text-center">
      نمونه عکس سلفی زنده و واضح
    </div>
  </div>
);

export const DocumentDoDontRow: React.FC = () => {
  const items = [
    {
      icon: Maximize2,
      title: 'کامل در کادر',
      desc: 'هر ۴ گوشه پیدا باشد',
    },
    {
      icon: Sun,
      title: 'نور کافی',
      desc: 'بدون سایه یا برق فلاش',
    },
    {
      icon: Eye,
      title: 'کاملاً خوانا',
      desc: 'بدون تاری و لرزش دست',
    },
  ];

  return (
    <div className="grid grid-cols-3 gap-2.5">
      {items.map((item) => {
        const IconComp = item.icon;
        return (
          <div
            key={item.title}
            className="pbank-surface-card rounded-[18px] p-3 text-center space-y-1.5"
          >
            <div className="w-8 h-8 rounded-xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center mx-auto">
              <IconComp className="w-4 h-4" />
            </div>
            <div className="text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
              {item.title}
            </div>
            <div className="text-[12px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-snug">
              {item.desc}
            </div>
          </div>
        );
      })}
    </div>
  );
};

export const SelfieRulesGrid: React.FC = () => {
  const rules = [
    'مستقیم به کمره موبایل نگاه کنید.',
    'عینک آفتابی، کلاه یا ماسک نداشته باشید.',
    'در جایی بایستید که نور کافی به صورتتان بتابد.',
  ];

  return (
    <div className="pbank-surface-card rounded-[24px] px-4 py-1 divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
      {rules.map((rule) => (
        <div key={rule} className="py-3.5 flex items-center gap-3">
          <span className="w-5 h-5 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
            <Check className="w-3 h-3" strokeWidth={2.8} />
          </span>
          <span className="text-[13.5px] font-bold text-[#111512] dark:text-[#F3F5F2]">
            {rule}
          </span>
        </div>
      ))}
    </div>
  );
};
