import React, { useState } from 'react';
import {
  Check,
  CheckCheck,
  ChevronDown,
  Crown,
  Eye,
  Gift,
  MapPin,
  Shield,
  Sparkles,
  Store,
  Volume2,
  X,
} from 'lucide-react';
import {
  formatAFN,
  toPersianDigits,
  type Beneficiary,
} from '../utils/pbankLogic';
import {
  formatDariVoiceAnnouncement,
  getPremiumPlans,
  resolveContactOnlinePresence,
  type PremiumAuraColorId,
  type PremiumPlanId,
  type PremiumState,
} from '../utils/premiumUtils';
import { triggerHaptic } from '../utils/haptics';
import {
  RefContactCharacterAvatarSvg,
  TelegramVerifiedBadgeSvg,
  UserAvatarRender,
} from './BespokeIcons';
import { PremiumAvatarAura } from './PremiumAvatarAura';

interface TelegramPremiumSheetProps {
  isOpen: boolean;
  onClose: () => void;
  premiumState: PremiumState;
  onUpdatePremiumState: (patch: Partial<PremiumState>) => void;
  onActivatePlan: (
    planId: PremiumPlanId,
    priceAFN: number,
    titleFa: string
  ) => void;
  onGiftPremiumToContact: (contact: Beneficiary, priceAFN: number) => void;
  userDisplayName: string;
  username: string;
  userAvatarId?: string;
  userCustomAvatarUrl?: string;
  userPhone: string;
  balanceAFN: number;
  beneficiaries: Beneficiary[];
}

type FeatureKey =
  | 'blue_tick'
  | 'aura_glow'
  | 'ghost_mode'
  | 'read_receipt'
  | 'golden_receipt'
  | 'phone_privacy'
  | 'voice_announcer'
  | 'business_qr'
  | 'gift_friends';

export const TelegramPremiumSheet: React.FC<TelegramPremiumSheetProps> = ({
  isOpen,
  onClose,
  premiumState,
  onUpdatePremiumState,
  onActivatePlan,
  onGiftPremiumToContact,
  userDisplayName,
  username,
  userAvatarId,
  userCustomAvatarUrl,
  userPhone,
  beneficiaries,
}) => {
  const plans = getPremiumPlans();
  const [selectedPlanId, setSelectedPlanId] = useState<PremiumPlanId>(
    premiumState.activePlanId || 'semiannual'
  );
  const [expandedFeature, setExpandedFeature] = useState<FeatureKey | null>(
    null
  );
  const [speakingAnnouncement, setSpeakingAnnouncement] = useState<string>('');
  const [giftSuccessBanner, setGiftSuccessBanner] = useState<string>('');
  const [activationBanner, setActivationBanner] = useState<string>('');

  if (!isOpen) return null;

  const selectedPlan =
    plans.find((p) => p.id === selectedPlanId) || plans[0];

  const handlePlayDariVoiceDemo = () => {
    triggerHaptic('success');
    const text = formatDariVoiceAnnouncement(1500, 'احمد ولی قاسمی');
    setSpeakingAnnouncement(text);
    try {
      if (typeof window !== 'undefined' && 'speechSynthesis' in window) {
        window.speechSynthesis.cancel();
        const utterance = new SpeechSynthesisUtterance(text);
        utterance.lang = 'fa-AF';
        utterance.rate = 0.95;
        window.speechSynthesis.speak(utterance);
      }
    } catch {
      // Visual voice banner handles fallback
    }
    setTimeout(() => {
      setSpeakingAnnouncement('');
    }, 5000);
  };

  const shortPlanLabel =
    selectedPlan.durationMonths === 6
      ? '۶ ماهه'
      : selectedPlan.durationMonths === 3
        ? '۳ ماهه'
        : '۱ ماهه';

  const handleSubscribeClick = () => {
    triggerHaptic('success');
    onActivatePlan(
      selectedPlan.id,
      selectedPlan.totalPriceAFN,
      `اشتراک پی‌بانک پریمیوم (${shortPlanLabel})`
    );
    setActivationBanner(
      `اشتراک ${shortPlanLabel} با موفقیت فعال شد و تمامی ۹ قابلیت ویژه به حساب شما اضافه گردید.`
    );
  };

  const FEATURES: {
    key: FeatureKey;
    titleFa: string;
    subtitleFa: string;
    icon: React.ReactNode;
  }[] = [
    {
      key: 'blue_tick',
      titleFa: 'تیک آبی رسمی پیشگام',
      subtitleFa: 'نشان اعتبار رسمی کنار نام شما در خانه، انتقال پول و رسیدها',
      icon: <TelegramVerifiedBadgeSvg className="w-5 h-5" />,
    },
    {
      key: 'aura_glow',
      titleFa: 'پرتاب نور و هاله درخشان دور عکس پروفایل',
      subtitleFa: 'حلقه نورانی طلایی، لاجوردی یا زمرد دور عکس شما و مخاطبین',
      icon: <Sparkles className="w-4.5 h-4.5" strokeWidth={2.1} />,
    },
    {
      key: 'ghost_mode',
      titleFa: 'مشاهده آنلاین بودن دیگران در حالت مخفی',
      subtitleFa: 'مخفی ماندن بازدید شما همراه با مشاهده آنلاین بودن مخاطبین',
      icon: <Eye className="w-4.5 h-4.5" strokeWidth={2.1} />,
    },
    {
      key: 'read_receipt',
      titleFa: 'دو تیک مشاهده رسید توسط گیرنده',
      subtitleFa: 'ثبت ساعت دقیق باز شدن رسید توسط گیرنده برای شفافیت معاملات',
      icon: <CheckCheck className="w-4.5 h-4.5" strokeWidth={2.1} />,
    },
    {
      key: 'golden_receipt',
      titleFa: 'رسید تراکنش سلطنتی و طلایی',
      subtitleFa: 'صدور رسید رسمی متالیک با مهر تیک آبی و گواهی مشاهده گیرنده',
      icon: <Crown className="w-4.5 h-4.5" strokeWidth={2.1} />,
    },
    {
      key: 'phone_privacy',
      titleFa: 'مخفی‌سازی شماره موبایل در رسید غریبه‌ها',
      subtitleFa: 'نمایش شماره به‌صورت محرمانه (۰۷۹۹ ••• •••) در پرداخت به ناشناس',
      icon: <Shield className="w-4.5 h-4.5" strokeWidth={2.1} />,
    },
    {
      key: 'voice_announcer',
      titleFa: 'سخنگوی صوتی دری ویژه دکان‌داران',
      subtitleFa: 'اعلام صوتی مبلغ دریافتی با صدای بلند به زبان دری هنگام اسکن QR',
      icon: <Volume2 className="w-4.5 h-4.5" strokeWidth={2.1} />,
    },
    {
      key: 'business_qr',
      titleFa: 'پروفایل کسب‌وکار و آدرس دکان روی کارت QR',
      subtitleFa: 'نمایش نام فروشگاه، آدرس و ساعت کاری با تیک آبی بالای کد QR',
      icon: <Store className="w-4.5 h-4.5" strokeWidth={2.1} />,
    },
    {
      key: 'gift_friends',
      titleFa: 'هدیه دادن اشتراک پریمیوم به دوستان و خانواده',
      subtitleFa: 'فعال‌سازی فوری تیک آبی و هاله نورانی برای مخاطبین با هدیه اشتراک',
      icon: <Gift className="w-4.5 h-4.5" strokeWidth={2.1} />,
    },
  ];

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="پی‌بانک پریمیوم"
      onClick={onClose}
      className="fixed inset-0 z-[70] bg-[#0B0D0C]/65 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className="w-full max-w-[430px] max-h-[93dvh] bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] rounded-t-[28px] sm:rounded-[28px] border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] flex flex-col overflow-hidden shadow-2xl"
      >
        {/* ================================================================== */}
        {/* 1. MINIMAL PLATINUM HEADER (DESIGN.md §3.1 & §4.2)                 */}
        {/* ================================================================== */}
        <div className="px-5 py-3 bg-white dark:bg-[#141816] border-b border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-between gap-3 shrink-0">
          <div className="flex items-center gap-3 min-w-0">
            <PremiumAvatarAura
              isPremium={true}
              auraColorId={premiumState.auraColorId}
              size="sm"
              showCornerBlueTick={true}
              showOnlineDot={true}
              isOnline={true}
            >
              <UserAvatarRender
                avatarId={userAvatarId}
                customAvatarUrl={userCustomAvatarUrl}
                fallbackName={userDisplayName}
                sizeClass="w-10 h-10"
              />
            </PremiumAvatarAura>

            <div className="min-w-0">
              <div className="flex items-center gap-1.5">
                <h2 className="text-[18px] font-black tracking-tight text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                  پی‌بانک پریمیوم
                </h2>
                <TelegramVerifiedBadgeSvg className="w-4.5 h-4.5 shrink-0" />
                {premiumState.isActive && (
                  <span className="px-2 py-0.5 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] text-[12px] font-extrabold whitespace-nowrap">
                    فعال
                  </span>
                )}
              </div>
              <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] font-bold mt-0.5 whitespace-nowrap">
                ۹ قابلیت ویژه حساب‌های پیشگام
              </p>
            </div>
          </div>

          <button
            type="button"
            data-testid="close-telegram-premium-sheet"
            onClick={onClose}
            aria-label="بستن پنجره پریمیوم"
            className="w-9.5 h-9.5 rounded-full bg-[#F4F5F3] dark:bg-[#1C221F] hover:bg-[#ECEEEB] dark:hover:bg-[#272F2A] border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] shrink-0 transition-colors"
          >
            <X className="w-4.5 h-4.5" />
          </button>
        </div>

        {/* ================================================================== */}
        {/* 2. SCROLLABLE PLATINUM CANVAS (20px GUTTERS, ZERO CLUTTER)         */}
        {/* ================================================================== */}
        <div className="flex-1 overflow-y-auto px-5 py-3.5 space-y-3.5">
          {activationBanner && (
            <div
              role="status"
              className="p-3 rounded-[18px] bg-[#EAF6DF] dark:bg-[#A8E66B]/15 border border-[#215928]/25 dark:border-[#A8E66B]/30 text-[13px] font-extrabold text-[#173D1B] dark:text-[#D5F0B9] flex items-center gap-2"
            >
              <Check className="w-4 h-4 shrink-0 text-[#215928] dark:text-[#A8E66B]" />
              <span>{activationBanner}</span>
            </div>
          )}

          {/* ---------------------------------------------------------------- */}
          {/* SECTION 1: ULTRA-CLEAN 3-ROW PLAN SELECTOR (ZERO OVERLAP!)       */}
          {/* Right side: Radio + Duration + Discount Badge + Monthly price    */}
          {/* Left side: Total AFN price + Strikethrough original price        */}
          {/* ---------------------------------------------------------------- */}
          <section
            aria-label="انتخاب دوره اشتراک"
            className="pbank-surface-card rounded-[24px] p-3.5 space-y-2"
          >
            {plans.map((plan) => {
              const isSelected = selectedPlanId === plan.id;
              const isHero6Month = plan.role === 'hero_target';
              const isDecoy3Month = plan.role === 'decoy_trap';
              const durationTitle =
                plan.durationMonths === 6
                  ? '۶ ماهه'
                  : plan.durationMonths === 3
                    ? '۳ ماهه'
                    : '۱ ماهه';

              return (
                <button
                  key={plan.id}
                  type="button"
                  data-testid={`premium-plan-${plan.id}`}
                  onClick={() => {
                    triggerHaptic('selection');
                    setSelectedPlanId(plan.id);
                  }}
                  className={`w-full rounded-[18px] px-3.5 py-2.5 text-right transition-all border flex items-center justify-between gap-3 ${
                    isSelected
                      ? 'border-2 border-[#215928] dark:border-[#A8E66B] bg-[#EAF6DF]/75 dark:bg-[#A8E66B]/12'
                      : 'border-[#DCE0DA] dark:border-[#272F2A] bg-[#F4F5F3]/60 dark:bg-[#1C221F]/60 hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F]'
                  }`}
                >
                  {/* Right Column: Radio + Title/Badge + Monthly Subline */}
                  <div className="flex items-center gap-3 min-w-0">
                    <div
                      className={`w-5 h-5 rounded-full border-2 flex items-center justify-center shrink-0 ${
                        isSelected
                          ? 'border-[#215928] dark:border-[#A8E66B] bg-[#215928] dark:bg-[#A8E66B] text-white dark:text-[#0B1F0E]'
                          : 'border-[#66716A] dark:border-[#7A867E]'
                      }`}
                    >
                      {isSelected && (
                        <Check className="w-3 h-3" strokeWidth={3} />
                      )}
                    </div>

                    <div className="min-w-0">
                      <div className="flex items-center gap-2">
                        <span className="text-[15.5px] font-black text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                          {durationTitle}
                        </span>
                        {plan.discountPercent > 0 && (
                          <span
                            className={`px-2 py-0.5 rounded-full text-[12px] font-extrabold whitespace-nowrap ${
                              isHero6Month
                                ? 'bg-[#A3E063] text-[#0E2412]'
                                : 'bg-[#DCE0DA] dark:bg-[#272F2A] text-[#505A53] dark:text-[#9EA9A1]'
                            }`}
                          >
                            {toPersianDigits(plan.discountPercent)}٪ تخفیف
                          </span>
                        )}
                      </div>

                      <div
                        className={`text-[12.5px] font-bold mt-0.5 whitespace-nowrap ${
                          isHero6Month
                            ? 'text-[#215928] dark:text-[#A8E66B]'
                            : 'text-[#505A53] dark:text-[#9EA9A1]'
                        }`}
                      >
                        {isHero6Month
                          ? `ماهی ${formatAFN(plan.monthlyEquivalentAFN)} افغانی · ۳ ماه رایگان`
                          : isDecoy3Month
                            ? `ماهی ${formatAFN(plan.monthlyEquivalentAFN)} افغانی`
                            : 'ماهی ۲۲۰ افغانی · بدون تخفیف'}
                      </div>
                    </div>
                  </div>

                  {/* Left Column: Total Price + Crossed-out Original Anchor */}
                  <div className="text-left shrink-0">
                    <div className="text-[15.5px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                      {formatAFN(plan.totalPriceAFN)} افغانی
                    </div>
                    {plan.originalAnchorPriceAFN > plan.totalPriceAFN ? (
                      <div className="text-[12px] font-bold font-mono-tabular text-[#66716A] dark:text-[#7A867E] line-through whitespace-nowrap">
                        {formatAFN(plan.originalAnchorPriceAFN)} افغانی
                      </div>
                    ) : (
                      <div className="text-[12px] font-bold text-[#66716A] dark:text-[#7A867E] whitespace-nowrap">
                        تعرفه پایه
                      </div>
                    )}
                  </div>
                </button>
              );
            })}
          </section>

          {/* ---------------------------------------------------------------- */}
          {/* SECTION 2: ALL 9 CAPABILITIES (CLEAN SINGLE-ELEVATION CARD)      */}
          {/* ---------------------------------------------------------------- */}
          <section
            aria-label="قابلیت‌های پی‌بانک پریمیوم"
            className="pbank-surface-card rounded-[24px] p-4 space-y-1.5"
          >
            <div className="flex items-center justify-between gap-2 pb-1">
              <h3 className="text-[15.5px] font-black text-[#111512] dark:text-[#F3F5F2] whitespace-nowrap">
                امکانات پی‌بانک پریمیوم
              </h3>
              <span className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B] whitespace-nowrap">
                لمس برای پیش‌نمایش
              </span>
            </div>

            <div className="divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
              {FEATURES.map((feat) => {
                const isExpanded = expandedFeature === feat.key;
                return (
                  <div key={feat.key} className="py-2.5 first:pt-1 last:pb-0">
                    <button
                      type="button"
                      data-testid={`premium-feature-${feat.key}`}
                      onClick={() => {
                        triggerHaptic('light');
                        setExpandedFeature(isExpanded ? null : feat.key);
                      }}
                      className="w-full flex items-center justify-between gap-3 text-right group"
                    >
                      <div className="flex items-center gap-3 min-w-0">
                        <div className="w-9.5 h-9.5 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] border border-[#215928]/12 dark:border-[#A8E66B]/20 flex items-center justify-center shrink-0">
                          {feat.icon}
                        </div>
                        <div className="min-w-0">
                          <div className="text-[14.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2] leading-snug">
                            {feat.titleFa}
                          </div>
                          <p className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] leading-snug mt-0.5">
                            {feat.subtitleFa}
                          </p>
                        </div>
                      </div>
                      <ChevronDown
                        className={`w-4 h-4 text-[#505A53] dark:text-[#9EA9A1] shrink-0 transition-transform ${
                          isExpanded
                            ? 'rotate-180 text-[#215928] dark:text-[#A8E66B]'
                            : ''
                        }`}
                      />
                    </button>

                    {/* INTERACTIVE PREVIEW & CONFIGURATION DRAWER PER FEATURE */}
                    {isExpanded && (
                      <div className="mt-2.5 pt-2.5 border-t border-[#DCE0DA]/70 dark:border-[#272F2A]">
                        {feat.key === 'blue_tick' && (
                          <div className="p-3 rounded-[18px] bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] space-y-2">
                            <div className="text-[12.5px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                              پیش‌نمایش نام شما در خانه، انتقال پول و رسیدها:
                            </div>
                            <div className="p-2.5 rounded-2xl bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] flex items-center gap-3">
                              <PremiumAvatarAura
                                isPremium={true}
                                auraColorId={premiumState.auraColorId}
                                size="sm"
                              >
                                <UserAvatarRender
                                  avatarId={userAvatarId}
                                  customAvatarUrl={userCustomAvatarUrl}
                                  fallbackName={userDisplayName}
                                  sizeClass="w-9.5 h-9.5"
                                />
                              </PremiumAvatarAura>
                              <div>
                                <div className="flex items-center gap-1.5 text-[14.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                                  <span>{userDisplayName}</span>
                                  <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                                </div>
                                <div className="text-[12px] text-[#215928] dark:text-[#A8E66B] font-extrabold mt-0.5">
                                  حساب رسمی پیشگام ·{' '}
                                  <span dir="ltr">@{username}</span>
                                </div>
                              </div>
                            </div>
                          </div>
                        )}

                        {feat.key === 'aura_glow' && (
                          <div className="p-3 rounded-[18px] bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] space-y-2.5">
                            <div className="text-[12.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                              انتخاب رنگ هاله نورانی دور عکس پروفایل:
                            </div>
                            <div className="grid grid-cols-3 gap-2">
                              {(
                                [
                                  { id: 'gold', label: 'طلایی' },
                                  { id: 'telegram_blue', label: 'لاجوردی' },
                                  { id: 'emerald', label: 'زمرد' },
                                ] as { id: PremiumAuraColorId; label: string }[]
                              ).map((opt) => {
                                const active =
                                  premiumState.auraColorId === opt.id;
                                return (
                                  <button
                                    key={opt.id}
                                    type="button"
                                    onClick={() => {
                                      triggerHaptic('selection');
                                      onUpdatePremiumState({
                                        auraColorId: opt.id,
                                      });
                                    }}
                                    className={`h-9 px-2 rounded-xl text-[12.5px] font-extrabold border transition-all ${
                                      active
                                        ? 'border-[#215928] dark:border-[#A8E66B] bg-[#EAF6DF] dark:bg-[#A8E66B]/15 text-[#215928] dark:text-[#A8E66B]'
                                        : 'border-[#DCE0DA] dark:border-[#272F2A] bg-white dark:bg-[#141816] text-[#505A53] dark:text-[#9EA9A1]'
                                    }`}
                                  >
                                    {opt.label}
                                  </button>
                                );
                              })}
                            </div>
                            <div className="flex items-center justify-around py-2.5 bg-white dark:bg-[#141816] rounded-2xl border border-[#DCE0DA] dark:border-[#272F2A]">
                              <div className="flex flex-col items-center gap-1">
                                <PremiumAvatarAura
                                  isPremium={true}
                                  auraColorId={premiumState.auraColorId}
                                  size="md"
                                  isOnline={true}
                                  showOnlineDot={true}
                                >
                                  <UserAvatarRender
                                    avatarId={userAvatarId}
                                    customAvatarUrl={userCustomAvatarUrl}
                                    fallbackName={userDisplayName}
                                    sizeClass="w-10 h-10"
                                  />
                                </PremiumAvatarAura>
                                <span className="text-[12px] font-extrabold">
                                  پروفایل شما
                                </span>
                              </div>
                              <div className="flex flex-col items-center gap-1">
                                <PremiumAvatarAura
                                  isPremium={true}
                                  auraColorId={premiumState.auraColorId}
                                  size="md"
                                  isOnline={true}
                                  showOnlineDot={true}
                                >
                                  <RefContactCharacterAvatarSvg
                                    index={0}
                                    photoUrl={beneficiaries[0]?.avatarUrl}
                                    altText="احمد ولی قاسمی"
                                    className="w-10 h-10"
                                  />
                                </PremiumAvatarAura>
                                <span className="text-[12px] font-extrabold">
                                  مخاطب پریمیوم
                                </span>
                              </div>
                            </div>
                          </div>
                        )}

                        {feat.key === 'ghost_mode' && (
                          <div className="p-3 rounded-[18px] bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] space-y-2.5">
                            <div className="flex items-center justify-between gap-3">
                              <span className="text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                                مخفی کردن زمان آنلاین بودن من
                              </span>
                              <button
                                type="button"
                                onClick={() => {
                                  triggerHaptic('selection');
                                  onUpdatePremiumState({
                                    stealthGhostMode:
                                      !premiumState.stealthGhostMode,
                                  });
                                }}
                                className={`h-8.5 px-3.5 rounded-full text-[12px] font-extrabold transition-colors shrink-0 ${
                                  premiumState.stealthGhostMode
                                    ? 'bg-[#A3E063] text-[#0E2412]'
                                    : 'bg-[#DCE0DA] dark:bg-[#272F2A] text-[#505A53] dark:text-[#9EA9A1]'
                                }`}
                              >
                                {premiumState.stealthGhostMode
                                  ? 'فعال'
                                  : 'غیرفعال'}
                              </button>
                            </div>

                            <div className="space-y-1 pt-2 border-t border-[#DCE0DA] dark:border-[#272F2A]">
                              {beneficiaries.slice(0, 3).map((b) => {
                                const pres = resolveContactOnlinePresence(
                                  b.id,
                                  true,
                                  true
                                );
                                return (
                                  <div
                                    key={b.id}
                                    className="flex items-center justify-between text-[12.5px] py-0.5"
                                  >
                                    <span className="font-extrabold">
                                      {b.name}
                                    </span>
                                    <span
                                      className={`font-bold ${
                                        pres.isOnline
                                          ? 'text-[#215928] dark:text-[#A8E66B]'
                                          : 'text-[#505A53] dark:text-[#9EA9A1]'
                                      }`}
                                    >
                                      {pres.statusLabelFa}
                                    </span>
                                  </div>
                                );
                              })}
                            </div>
                          </div>
                        )}

                        {feat.key === 'read_receipt' && (
                          <div className="p-3 rounded-[18px] bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A]">
                            <div className="p-2.5 rounded-2xl bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-between">
                              <div>
                                <div className="text-[13.5px] font-extrabold">
                                  انتقال به احمد ولی قاسمی
                                </div>
                                <div className="inline-flex items-center gap-1.5 text-[12px] font-extrabold text-[#215928] dark:text-[#A8E66B] mt-0.5">
                                  <CheckCheck className="w-4 h-4" />
                                  <span>دیده شد توسط گیرنده در ساعت ۱۴:۲۲</span>
                                </div>
                              </div>
                              <span
                                className="text-[13.5px] font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]"
                                dir="ltr"
                              >
                                {formatAFN(1500)} AFN
                              </span>
                            </div>
                          </div>
                        )}

                        {feat.key === 'golden_receipt' && (
                          <div className="p-3.5 rounded-[18px] pbank-platinum-card space-y-1">
                            <div className="flex items-center justify-between">
                              <span className="text-[13px] font-extrabold text-[#A8E66B] inline-flex items-center gap-1.5">
                                <Crown className="w-4 h-4" />
                                <span>رسید رسمی سلطنتی پیشگام پریمیوم</span>
                              </span>
                              <TelegramVerifiedBadgeSvg className="w-4 h-4" />
                            </div>
                            <p className="text-[12.5px] text-white/85 leading-relaxed">
                              صدور رسید با قاب متالیک سلطنتی، مهر رسمی تیک آبی و گواهی مشاهده گیرنده.
                            </p>
                          </div>
                        )}

                        {feat.key === 'phone_privacy' && (
                          <div className="p-3 rounded-[18px] bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] space-y-2">
                            <div className="flex items-center justify-between gap-3">
                              <span className="text-[13px] font-extrabold">
                                مخفی‌سازی شماره در رسید غریبه‌ها
                              </span>
                              <button
                                type="button"
                                onClick={() => {
                                  triggerHaptic('selection');
                                  onUpdatePremiumState({
                                    hidePhoneInReceipts:
                                      !premiumState.hidePhoneInReceipts,
                                  });
                                }}
                                className={`h-8.5 px-3.5 rounded-full text-[12px] font-extrabold shrink-0 ${
                                  premiumState.hidePhoneInReceipts
                                    ? 'bg-[#A3E063] text-[#0E2412]'
                                    : 'bg-[#DCE0DA] dark:bg-[#272F2A] text-[#505A53] dark:text-[#9EA9A1]'
                                }`}
                              >
                                {premiumState.hidePhoneInReceipts
                                  ? 'محرمانه'
                                  : 'نمایش عادی'}
                              </button>
                            </div>
                            <div className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1]">
                              نمایش در رسید فروشنده:{' '}
                              <span
                                className="font-mono-tabular font-black text-[#111512] dark:text-[#F3F5F2]"
                                dir="ltr"
                              >
                                {premiumState.hidePhoneInReceipts
                                  ? `${toPersianDigits(userPhone.slice(0, 4))} ••• •••`
                                  : toPersianDigits(userPhone)}
                              </span>
                            </div>
                          </div>
                        )}

                        {feat.key === 'voice_announcer' && (
                          <div className="p-3 rounded-[18px] bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] space-y-2.5">
                            <div className="flex items-center justify-between gap-3">
                              <span className="text-[13px] font-extrabold">
                                سخنگوی صوتی دری هنگام دریافت با QR
                              </span>
                              <button
                                type="button"
                                onClick={() => {
                                  triggerHaptic('selection');
                                  onUpdatePremiumState({
                                    voiceAnnouncerEnabled:
                                      !premiumState.voiceAnnouncerEnabled,
                                  });
                                }}
                                className={`h-8.5 px-3.5 rounded-full text-[12px] font-extrabold shrink-0 ${
                                  premiumState.voiceAnnouncerEnabled
                                    ? 'bg-[#A3E063] text-[#0E2412]'
                                    : 'bg-[#DCE0DA] dark:bg-[#272F2A] text-[#505A53] dark:text-[#9EA9A1]'
                                }`}
                              >
                                {premiumState.voiceAnnouncerEnabled
                                  ? 'روشن'
                                  : 'خاموش'}
                              </button>
                            </div>

                            <button
                              type="button"
                              onClick={handlePlayDariVoiceDemo}
                              className="w-full h-10 rounded-full pbank-btn-primary text-[13px] font-extrabold flex items-center justify-center gap-2"
                            >
                              <Volume2 className="w-4 h-4" />
                              <span>پخش نمونه صدای سخنگوی دری</span>
                            </button>

                            {speakingAnnouncement && (
                              <div className="p-2.5 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 border border-[#215928]/25 dark:border-[#A8E66B]/30 text-[12.5px] font-extrabold text-[#215928] dark:text-[#A8E66B] flex items-center gap-2">
                                <Volume2 className="w-4 h-4 shrink-0" />
                                <span>
                                  در حال پخش: «{speakingAnnouncement}»
                                </span>
                              </div>
                            )}
                          </div>
                        )}

                        {feat.key === 'business_qr' && (
                          <div className="p-3 rounded-[18px] bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] space-y-2">
                            <input
                              type="text"
                              value={premiumState.businessProfile.shopNameFa}
                              onChange={(e) =>
                                onUpdatePremiumState({
                                  businessProfile: {
                                    ...premiumState.businessProfile,
                                    shopNameFa: e.target.value,
                                  },
                                })
                              }
                              aria-label="نام دکان یا کسب‌وکار"
                              placeholder="نام دکان یا شرکت..."
                              className="w-full h-10 px-3 rounded-xl bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[13px] font-bold focus:outline-none"
                            />
                            <div className="grid grid-cols-2 gap-2">
                              <input
                                type="text"
                                value={premiumState.businessProfile.locationFa}
                                onChange={(e) =>
                                  onUpdatePremiumState({
                                    businessProfile: {
                                      ...premiumState.businessProfile,
                                      locationFa: e.target.value,
                                    },
                                  })
                                }
                                aria-label="آدرس کسب‌وکار"
                                placeholder="آدرس (کابل، شهر نو)"
                                className="w-full h-10 px-3 rounded-xl bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[12.5px] font-bold focus:outline-none"
                              />
                              <input
                                type="text"
                                value={
                                  premiumState.businessProfile.workingHoursFa
                                }
                                onChange={(e) =>
                                  onUpdatePremiumState({
                                    businessProfile: {
                                      ...premiumState.businessProfile,
                                      workingHoursFa: e.target.value,
                                    },
                                  })
                                }
                                aria-label="ساعت کاری"
                                placeholder="ساعت کاری"
                                className="w-full h-10 px-3 rounded-xl bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[12.5px] font-bold focus:outline-none"
                              />
                            </div>
                            <div className="flex items-center gap-1.5 text-[12px] text-[#215928] dark:text-[#A8E66B] font-bold">
                              <MapPin className="w-3.5 h-3.5 shrink-0" />
                              <span>
                                در پنجره «دریافت پول (QR)» با تیک آبی نمایش داده می‌شود.
                              </span>
                            </div>
                          </div>
                        )}

                        {feat.key === 'gift_friends' && (
                          <div className="p-3 rounded-[18px] bg-[#F4F5F3] dark:bg-[#1C221F] border border-[#DCE0DA] dark:border-[#272F2A] space-y-2">
                            {giftSuccessBanner && (
                              <div className="p-2 rounded-xl bg-[#EAF6DF] dark:bg-[#A8E66B]/15 text-[12px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                                {giftSuccessBanner}
                              </div>
                            )}
                            <div className="space-y-1.5">
                              {beneficiaries.slice(0, 5).map((contact) => {
                                const alreadyHasPremium =
                                  premiumState.premiumContactIds.includes(
                                    contact.id
                                  );
                                return (
                                  <div
                                    key={contact.id}
                                    className="flex items-center justify-between py-1.5 px-3 rounded-xl bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A]"
                                  >
                                    <div className="flex items-center gap-1.5">
                                      <span className="text-[13px] font-extrabold">
                                        {contact.name}
                                      </span>
                                      {alreadyHasPremium && (
                                        <TelegramVerifiedBadgeSvg className="w-4 h-4" />
                                      )}
                                    </div>
                                    <button
                                      type="button"
                                      disabled={alreadyHasPremium}
                                      onClick={() => {
                                        triggerHaptic('success');
                                        onGiftPremiumToContact(contact, 220);
                                        setGiftSuccessBanner(
                                          `اشتراک پریمیوم برای «${contact.name}» فعال شد.`
                                        );
                                      }}
                                      className={`h-8 px-3 rounded-full text-[12px] font-extrabold transition-all ${
                                        alreadyHasPremium
                                          ? 'bg-[#EAF6DF] dark:bg-[#A8E66B]/15 text-[#215928] dark:text-[#A8E66B]'
                                          : 'bg-[#A3E063] text-[#0E2412] active:scale-95'
                                      }`}
                                    >
                                      {alreadyHasPremium
                                        ? 'دارای پریمیوم'
                                        : 'هدیه (۲۲۰ افغانی)'}
                                    </button>
                                  </div>
                                );
                              })}
                            </div>
                          </div>
                        )}
                      </div>
                    )}
                  </div>
                );
              })}
            </div>
          </section>
        </div>

        {/* ================================================================== */}
        {/* 3. ULTRA-MINIMAL STICKY THUMB-ZONE FOOTER (ONLY 1 PRIMARY BUTTON!) */}
        {/* (DESIGN.md §6.1: 54px height, rounded-full, #A3E063 + #0E2412 ink) */}
        {/* ================================================================== */}
        <div className="px-5 py-3 bg-white dark:bg-[#141816] border-t border-[#DCE0DA] dark:border-[#272F2A] shrink-0">
          <button
            type="button"
            data-testid="telegram-premium-subscribe-btn"
            onClick={handleSubscribeClick}
            className="pbank-btn-primary w-full h-[52px] rounded-full text-[15.5px] font-extrabold flex items-center justify-center gap-2 whitespace-nowrap"
          >
            <span>
              {premiumState.isActive
                ? `تمدید اشتراک ${shortPlanLabel} · ${formatAFN(
                    selectedPlan.totalPriceAFN
                  )} افغانی`
                : `فعال‌سازی اشتراک ${shortPlanLabel} · ${formatAFN(
                    selectedPlan.totalPriceAFN
                  )} افغانی`}
            </span>
          </button>
        </div>
      </div>
    </div>
  );
};
