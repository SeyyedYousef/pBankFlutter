import React, { useState, useMemo } from 'react';
import {
  Gift,
  Check,
  Copy,
  Share2,
  ShieldCheck,
  Zap,
  Send,
  QrCode,
  Award,
  ChevronLeft,
  X,
  Lock,
  Sparkles,
  CheckCircle2,
  Flame,
} from 'lucide-react';
import { triggerHaptic } from '../utils/haptics';
import {
  calculateMissionsMetrics,
  getPioneerTierCatalog,
  type MissionRewardItem,
  type ReferralFriendItem,
  type PioneerTierId,
} from '../utils/missionsLogic';

interface MissionsTabProps {
  username?: string;
  isKycVerified?: boolean;
  isGuideOpen?: boolean;
  onToggleGuide?: (open: boolean) => void;
  onClaimReward?: (amountAFN: number, labelFa: string) => void;
  onNavigateToServices?: (serviceType?: 'topup' | 'electricity') => void;
  onNavigateToProfile?: () => void;
  onOpenKycFlow?: () => void;
  onOpenSend?: () => void;
  onOpenScanner?: () => void;
}

interface MissionCardData extends MissionRewardItem {
  titleFa: string;
  subtitleFa: string;
  category: 'security' | 'transfer' | 'utility' | 'qr';
}

const PERSIAN_DIGITS = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

function toPersianDigits(val: number | string): string {
  return String(val).replace(/\d/g, (d) => PERSIAN_DIGITS[Number(d)]);
}

const WEEK_DAYS = [
  { id: 1, shortFa: 'ش' },
  { id: 2, shortFa: 'ی' },
  { id: 3, shortFa: 'د' },
  { id: 4, shortFa: 'س' },
  { id: 5, shortFa: 'چ' },
  { id: 6, shortFa: 'پ' },
  { id: 7, shortFa: 'ج' },
];

export const MissionsTab: React.FC<MissionsTabProps> = ({
  username = 'omid_k',
  isKycVerified = false,
  isGuideOpen = false,
  onToggleGuide,
  onClaimReward,
  onNavigateToServices,
  onNavigateToProfile,
  onOpenKycFlow,
  onOpenSend,
  onOpenScanner,
}) => {
  const [activeView, setActiveView] = useState<'missions' | 'referrals'>('missions');
  const [copied, setCopied] = useState(false);
  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const [showShieldSheet, setShowShieldSheet] = useState(false);
  const [selectedTierId, setSelectedTierId] = useState<PioneerTierId | null>(null);

  // 7-day Pulse Streak state (3 days done, Day 4 ready today)
  const [streakDays, setStreakDays] = useState<number>(3);
  const [checkedInToday, setCheckedInToday] = useState<boolean>(false);
  const [streakClaimedAFN, setStreakClaimedAFN] = useState<number>(6);

  // Banking Quests state
  const [claimedMissionIds, setClaimedMissionIds] = useState<string[]>(['first_send']);
  const [completedActionIds, setCompletedActionIds] = useState<string[]>(['mobile_topup']);
  const [questBonusClaimed, setQuestBonusClaimed] = useState<boolean>(false);
  const [referralMilestoneClaimed, setReferralMilestoneClaimed] = useState<boolean>(false);

  // Referral Friends state
  const [referrals, setReferrals] = useState<ReferralFriendItem[]>([
    { id: 'ref_1', name: 'فرهاد رحیمی', handle: '@farhad_r', status: 'rewarded', rewardAFN: 15 },
    { id: 'ref_2', name: 'مریم احمدی', handle: '@maryam_ah', status: 'ready', rewardAFN: 15 },
    { id: 'ref_3', name: 'سهراب نادری', handle: '@sohrab_n', status: 'invited', rewardAFN: 15 },
    { id: 'ref_4', name: 'تمنا کریمی', handle: '@tamana_k', status: 'invited', rewardAFN: 15 },
    { id: 'ref_5', name: 'پرویز سادات', handle: '@parwiz_s', status: 'invited', rewardAFN: 15 },
  ]);

  const sanitizedUser = username.replace(/[^a-zA-Z0-9_]/g, '').toLowerCase() || 'pioneer';
  const referralCode = `PB-${sanitizedUser.slice(0, 5).toUpperCase()}26`;
  const referralLink = `t.me/PBankBot?start=${referralCode}`;

  const showToast = (msg: string) => {
    setToastMessage(msg);
    setTimeout(() => {
      setToastMessage((prev) => (prev === msg ? null : prev));
    }, 3000);
  };

  const missions: MissionCardData[] = useMemo(() => {
    const kycClaimed = claimedMissionIds.includes('kyc_verify');
    const kycReady = !kycClaimed && (isKycVerified || completedActionIds.includes('kyc_verify'));

    const buildStatus = (id: string): 'claimed' | 'ready' | 'action_needed' => {
      if (claimedMissionIds.includes(id)) return 'claimed';
      if (id === 'kyc_verify' && kycReady) return 'ready';
      if (completedActionIds.includes(id)) return 'ready';
      return 'action_needed';
    };

    return [
      {
        id: 'kyc_verify',
        titleFa: 'تأیید تذکره الکترونیکی',
        subtitleFa: 'ارتقای امنیت و سقف برداشت حساب',
        rewardAFN: 10,
        points: 20,
        status: buildStatus('kyc_verify'),
        category: 'security',
      },
      {
        id: 'first_send',
        titleFa: 'اولین انتقال فوری',
        subtitleFa: 'ارسال رایگان با آیدی تلگرام',
        rewardAFN: 5,
        points: 15,
        status: buildStatus('first_send'),
        category: 'transfer',
      },
      {
        id: 'mobile_topup',
        titleFa: 'خرید کریدت موبایل',
        subtitleFa: 'شارژ مستقیم تمام شبکه‌ها',
        rewardAFN: 5,
        points: 12,
        status: buildStatus('mobile_topup'),
        category: 'utility',
      },
      {
        id: 'breshna_bill',
        titleFa: 'پرداخت بل برق برشنا',
        subtitleFa: 'تسویه فوری با شماره اشتراک',
        rewardAFN: 5,
        points: 15,
        status: buildStatus('breshna_bill'),
        category: 'utility',
      },
      {
        id: 'qr_payment',
        titleFa: 'پرداخت با اسکن QR',
        subtitleFa: 'خرید فوری از فروشگاه‌ها',
        rewardAFN: 5,
        points: 12,
        status: buildStatus('qr_payment'),
        category: 'qr',
      },
    ];
  }, [claimedMissionIds, completedActionIds, isKycVerified]);

  const allFiveMissionsClaimed = missions.every((m) => m.status === 'claimed');
  const canClaimQuestBonus = allFiveMissionsClaimed && !questBonusClaimed;

  const rewardedFriendsCount = referrals.filter((r) => r.status === 'rewarded').length;
  const canClaimReferralMilestone = rewardedFriendsCount >= 5 && !referralMilestoneClaimed;

  const metrics = useMemo(
    () =>
      calculateMissionsMetrics({
        missions,
        referrals,
        streakClaimedAFN,
        questCompletionBonusAFN: questBonusClaimed ? 20 : 0,
        referralMilestoneBonusAFN: referralMilestoneClaimed ? 25 : 0,
        checkedInToday,
        streakDays,
        canClaimQuestBonus,
        canClaimReferralMilestone,
      }),
    [
      missions,
      referrals,
      streakClaimedAFN,
      questBonusClaimed,
      referralMilestoneClaimed,
      checkedInToday,
      streakDays,
      canClaimQuestBonus,
      canClaimReferralMilestone,
    ]
  );

  const tierCatalog = useMemo(() => getPioneerTierCatalog(), []);
  const activeTierInspectId = selectedTierId ?? metrics.tier.id;

  // 1-Tap Instant Claim All Ready Rewards into Wallet Balance
  const handleClaimAllReadyVault = () => {
    const totalReady = metrics.readyVault.totalInstantClaimableAFN;
    if (totalReady <= 0) return;

    triggerHaptic('success');

    const readyMissionIds = missions.filter((m) => m.status === 'ready').map((m) => m.id);
    if (readyMissionIds.length > 0) {
      setClaimedMissionIds((prev) => Array.from(new Set([...prev, ...readyMissionIds])));
    }

    if (metrics.readyReferralsCount > 0) {
      setReferrals((prev) =>
        prev.map((item) => (item.status === 'ready' ? { ...item, status: 'rewarded' } : item))
      );
    }

    if (!checkedInToday) {
      setCheckedInToday(true);
      setStreakDays((prev) => Math.min(7, prev + 1));
      setStreakClaimedAFN((prev) => prev + 2);
    }

    if (canClaimQuestBonus) setQuestBonusClaimed(true);
    if (canClaimReferralMilestone) setReferralMilestoneClaimed(true);

    onClaimReward?.(totalReady, 'برداشت فوری پاداش‌های آماده');
    showToast(`+${toPersianDigits(totalReady)} افغانی به موجودی کیف‌پول واریز شد`);
  };

  const handleDailyCheckIn = () => {
    if (checkedInToday) return;
    triggerHaptic('success');
    const nextDay = Math.min(7, streakDays + 1);
    setStreakDays(nextDay);
    setCheckedInToday(true);
    setStreakClaimedAFN((prev) => prev + 2);
    onClaimReward?.(2, `پاداش حضور روز ${toPersianDigits(nextDay)}`);
    showToast(`+۲ افغانی پاداش حضور روز ${toPersianDigits(nextDay)} واریز شد`);
  };

  const handleMissionAction = (mission: MissionCardData) => {
    if (mission.status === 'claimed') return;

    if (mission.status === 'ready') {
      triggerHaptic('success');
      setClaimedMissionIds((prev) => [...prev, mission.id]);
      onClaimReward?.(mission.rewardAFN, `پاداش چالش: ${mission.titleFa}`);
      showToast(`+${toPersianDigits(mission.rewardAFN)} افغانی به کیف‌پول واریز شد`);
      return;
    }

    triggerHaptic('medium');
    setCompletedActionIds((prev) => (prev.includes(mission.id) ? prev : [...prev, mission.id]));

    if (mission.id === 'kyc_verify') {
      if (onOpenKycFlow) onOpenKycFlow();
      else onNavigateToProfile?.();
      return;
    }
    if (mission.id === 'first_send') {
      onOpenSend?.();
      return;
    }
    if (mission.id === 'mobile_topup') {
      onNavigateToServices?.('topup');
      return;
    }
    if (mission.id === 'breshna_bill') {
      onNavigateToServices?.('electricity');
      return;
    }
    if (mission.id === 'qr_payment') {
      onOpenScanner?.();
    }
  };

  const handleClaimQuestBonus = () => {
    if (!canClaimQuestBonus) return;
    triggerHaptic('success');
    setQuestBonusClaimed(true);
    onClaimReward?.(20, 'جایزه تکمیل ۵ چالش فصل اول');
    showToast('+۲۰ افغانی جایزه تکمیل ۵ چالش واریز شد');
  };

  const handleClaimReferral = (friend: ReferralFriendItem) => {
    if (friend.status !== 'ready') return;
    triggerHaptic('success');
    setReferrals((prev) =>
      prev.map((item) => (item.id === friend.id ? { ...item, status: 'rewarded' } : item))
    );
    onClaimReward?.(friend.rewardAFN, `پاداش دعوت ${friend.name}`);
    showToast(`+${toPersianDigits(friend.rewardAFN)} افغانی پاداش دعوت ${friend.name} واریز شد`);
  };

  const handleSimulateFriendActivation = (friend: ReferralFriendItem) => {
    if (friend.status !== 'invited') return;
    triggerHaptic('medium');
    setReferrals((prev) =>
      prev.map((item) => (item.id === friend.id ? { ...item, status: 'ready' } : item))
    );
    showToast(`${friend.name} فعال شد — ۱۵ افغانی آماده دریافت است`);
  };

  const handleClaimReferralMilestone = () => {
    if (!canClaimReferralMilestone) return;
    triggerHaptic('success');
    setReferralMilestoneClaimed(true);
    onClaimReward?.(25, 'جایزه ویژه ۵ دعوت موفق');
    showToast('+۲۵ افغانی جایزه ویژه تکمیل ۵ دعوت واریز شد');
  };

  const handleCopyLink = () => {
    triggerHaptic('light');
    if (navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(`https://${referralLink}`).catch(() => {});
    }
    setCopied(true);
    showToast('لینک دعوت کپی شد');
    setTimeout(() => setCopied(false), 2000);
  };

  const handleShareTelegram = () => {
    triggerHaptic('medium');
    handleCopyLink();
    showToast('لینک دعوت برای ارسال در تلگرام کپی شد');
  };

  const renderMissionIcon = (category: MissionCardData['category']) => {
    switch (category) {
      case 'security':
        return <ShieldCheck className="w-5 h-5" />;
      case 'transfer':
        return <Send className="w-5 h-5" />;
      case 'utility':
        return <Zap className="w-5 h-5" />;
      case 'qr':
        return <QrCode className="w-5 h-5" />;
    }
  };

  const missionProgressPercent = Math.round(
    (metrics.completedMissionsCount / Math.max(1, metrics.totalMissionsCount)) * 100
  );
  const referralProgressPercent = Math.min(100, Math.round((rewardedFriendsCount / 5) * 100));

  return (
    <div className="flex flex-col flex-1">
      {/* ==================== TOP QUIET LUXURY PLATINUM CANVAS (Matches HomeTab) ==================== */}
      <div className="space-y-4 pt-2 pb-5">
        {/* Live Toast Notification */}
        {toastMessage && (
          <div
            role="status"
            className="rounded-full bg-[#111512] dark:bg-[#1C221F] text-[#F3F5F2] border border-[#A8E66B]/30 px-4 py-2.5 flex items-center justify-center gap-2 text-[13px] font-bold shadow-sm"
          >
            <CheckCircle2 className="w-4 h-4 text-[#A3E063] shrink-0" />
            <span>{toastMessage}</span>
          </div>
        )}

        {/* 1. Hero Reward Balance (Exact same spatial anatomy as HomeTab's موجودی کل) */}
        <section
          aria-label="خلاصه پاداش‌ها"
          className="flex items-start justify-between gap-3"
        >
          <div className="text-right space-y-1.5 min-w-0">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onToggleGuide?.(true);
              }}
              className="inline-flex items-center gap-1.5 text-[13px] font-bold text-[#505A53] dark:text-[#9EA9A1] hover:text-[#111512] dark:hover:text-[#F3F5F2] transition-colors"
            >
              <span>{metrics.tier.nameFa}</span>
              <span className="text-[#215928] dark:text-[#A8E66B] font-extrabold">
                · {metrics.tier.cashbackRateFa} پاداش
              </span>
              <ChevronLeft className="w-3.5 h-3.5 text-[#66716A]" />
            </button>

            <div className="flex items-baseline gap-2.5" dir="ltr">
              <span
                dir="rtl"
                className="text-[19px] font-black text-[#215928] dark:text-[#A8E66B] tracking-tight"
              >
                افغانی
              </span>
              <span className="text-[44px] leading-none font-black font-mono-tabular tracking-tight text-[#111512] dark:text-[#F3F5F2]">
                {toPersianDigits(metrics.totalEarnedAFN)}
              </span>
            </div>

            {/* Quiet 1-line progress to next tier */}
            <p className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
              {metrics.tier.nextTierNameFa ? (
                <>
                  <span dir="ltr" className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2]">
                    {toPersianDigits(metrics.tier.pointsToNextTier)}
                  </span>{' '}
                  امتیاز تا {metrics.tier.nextTierNameFa} · مانده فصل{' '}
                  <span dir="ltr" className="font-mono-tabular font-bold text-[#215928] dark:text-[#A8E66B]">
                    {toPersianDigits(metrics.remainingEarnableAFN)} ؋
                  </span>
                </>
              ) : (
                'بالاترین سطح پیشگام · سقف ۳.۱۴٪ پاداش فعال است'
              )}
            </p>
          </div>

          {/* 44x44 Circular Platinum Tier/Formula Button (Exact match to HomeTab scan/eye controls) */}
          <div className="pt-1 shrink-0">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onToggleGuide?.(true);
              }}
              aria-label="سطوح پیشگام و فرمول پاداش"
              title="سطوح پیشگام و فرمول پاداش"
              className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:scale-95 border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center transition-all"
            >
              <Award className="w-5 h-5 text-[#215928] dark:text-[#A8E66B]" />
            </button>
          </div>
        </section>

        {/* 2. Dual Pill Actions (Exact 52px rounded-full Fitts's Law pills like HomeTab!) */}
        <section aria-label="اقدامات سریع پاداش" className="grid grid-cols-2 items-center gap-3">
          {metrics.readyVault.totalInstantClaimableAFN > 0 ? (
            <button
              type="button"
              onClick={handleClaimAllReadyVault}
              className="h-[52px] rounded-full pbank-btn-primary font-extrabold text-[14.5px] flex items-center justify-center gap-1.5"
            >
              <Sparkles className="w-4.5 h-4.5 shrink-0" />
              <span>
                دریافت +{toPersianDigits(metrics.readyVault.totalInstantClaimableAFN)} ؋
              </span>
            </button>
          ) : (
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onToggleGuide?.(true);
              }}
              className="h-[52px] rounded-full pbank-btn-primary font-extrabold text-[14.5px] flex items-center justify-center gap-1.5"
            >
              <Award className="w-4.5 h-4.5 shrink-0" />
              <span>سطوح پیشگام</span>
            </button>
          )}

          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setActiveView(activeView === 'referrals' ? 'missions' : 'referrals');
            }}
            className="h-[52px] rounded-full pbank-btn-secondary font-extrabold text-[14.5px] flex items-center justify-center gap-1.5"
          >
            <Share2 className="w-4.5 h-4.5 text-[#215928] dark:text-[#A8E66B] shrink-0" />
            <span>دعوت دوستان</span>
          </button>
        </section>

        {/* 3. Ultra-Clean 7-Day Daily Pulse Card (Single white card, zero nested borders) */}
        <section
          aria-label="حضور روزانه"
          className="rounded-[24px] p-4 pbank-surface-card space-y-3"
        >
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-2 min-w-0">
              <Flame className="w-4.5 h-4.5 text-[#215928] dark:text-[#A8E66B] shrink-0" />
              <span className="text-[14px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                حضور ۷ روزه
              </span>
              <span className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] font-mono-tabular">
                ({toPersianDigits(streakDays)} از ۷)
              </span>
            </div>

            <div className="flex items-center gap-3 shrink-0">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  setShowShieldSheet(true);
                }}
                aria-label="سپر محافظ پیوستگی"
                className="text-[12px] font-bold text-[#505A53] dark:text-[#9EA9A1] hover:text-[#215928] dark:hover:text-[#A8E66B] inline-flex items-center gap-1"
              >
                <ShieldCheck className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                <span>سپر فعال</span>
              </button>

              {!checkedInToday && (
                <button
                  type="button"
                  onClick={handleDailyCheckIn}
                  className="text-[12.5px] font-extrabold text-[#215928] dark:text-[#A8E66B] hover:opacity-80"
                >
                  ثبت (+۲ ؋)
                </button>
              )}
            </div>
          </div>

          {/* 7 Minimal Circular Day Nodes (No borders, pure Apple Fitness simplicity) */}
          <div className="grid grid-cols-7 gap-1.5">
            {WEEK_DAYS.map((day) => {
              const isDone = day.id <= streakDays;
              const isToday = !checkedInToday && day.id === streakDays + 1;
              const isDay7 = day.id === 7;

              return (
                <button
                  key={day.id}
                  type="button"
                  disabled={!isToday}
                  onClick={() => {
                    if (isToday) handleDailyCheckIn();
                  }}
                  className="flex flex-col items-center gap-1.5 focus:outline-none disabled:cursor-default"
                >
                  <div
                    className={`w-9 h-9 rounded-full flex items-center justify-center transition-all ${
                      isDone
                        ? 'bg-[#EAF6DF] dark:bg-[#A8E66B]/16 text-[#215928] dark:text-[#A8E66B]'
                        : isToday
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] active:scale-95 shadow-2xs'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#66716A] dark:text-[#9EA9A1]'
                    }`}
                  >
                    {isDone ? (
                      <Check className="w-4 h-4 stroke-[2.6]" />
                    ) : isDay7 ? (
                      <Gift className="w-4 h-4" />
                    ) : (
                      <span dir="ltr" className="text-[12px] font-black font-mono-tabular">
                        +۲
                      </span>
                    )}
                  </div>
                  <span
                    className={`text-[12px] font-bold leading-none ${
                      isToday
                        ? 'text-[#111512] dark:text-[#F3F5F2]'
                        : 'text-[#66716A] dark:text-[#9EA9A1]'
                    }`}
                  >
                    {day.shortFa}
                  </span>
                </button>
              );
            })}
          </div>
        </section>
      </div>

      {/* ==================== BOTTOM WHITE HAIRLINE SHEET (Exact match to HomeTab) ==================== */}
      <section
        aria-label="فهرست پاداش‌ها و دعوت دوستان"
        className="-mx-5 px-5 pt-5 pb-28 bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] rounded-t-[32px] flex-1 border-t border-[#DCE0DA] dark:border-[#272F2A] transition-colors space-y-4"
      >
        {/* Clean Pill Segmented Switcher */}
        <div className="p-1 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] grid grid-cols-2 gap-1">
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setActiveView('missions');
            }}
            className={`h-10 rounded-full text-[13.5px] font-extrabold transition-all flex items-center justify-center gap-1.5 ${
              activeView === 'missions'
                ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-2xs'
                : 'text-[#505A53] dark:text-[#9EA9A1]'
            }`}
          >
            <span>چالش‌ها</span>
            <span className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B]">
              ۵۰ ؋
            </span>
          </button>

          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              setActiveView('referrals');
            }}
            className={`h-10 rounded-full text-[13.5px] font-extrabold transition-all flex items-center justify-center gap-1.5 ${
              activeView === 'referrals'
                ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-2xs'
                : 'text-[#505A53] dark:text-[#9EA9A1]'
            }`}
          >
            <span>دعوت دوستان</span>
            <span className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B]">
              ۱۰۰ ؋
            </span>
          </button>
        </div>

        {/* VIEW A: BANKING QUESTS */}
        {activeView === 'missions' ? (
          <div className="space-y-2">
            {/* Quiet Linear Milestone Bar (Zero box clutter) */}
            <div className="pb-2 space-y-2">
              <div className="flex items-center justify-between text-[13px]">
                <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                  جایزه تکمیل ۵ چالش (+۲۰ ؋)
                </span>
                {questBonusClaimed ? (
                  <span className="text-[12.5px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                    دریافت شد ✓
                  </span>
                ) : canClaimQuestBonus ? (
                  <button
                    type="button"
                    onClick={handleClaimQuestBonus}
                    className="px-3 py-1 rounded-full bg-[#A3E063] text-[#0E2412] text-[12px] font-extrabold"
                  >
                    دریافت ۲۰ ؋
                  </button>
                ) : (
                  <span className="text-[12.5px] font-mono-tabular font-bold text-[#505A53] dark:text-[#9EA9A1]">
                    {toPersianDigits(metrics.completedMissionsCount)} از ۵
                  </span>
                )}
              </div>
              <div className="h-1.5 w-full rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] overflow-hidden">
                <div
                  className="h-full rounded-full bg-[#215928] dark:bg-[#A8E66B] transition-all duration-500"
                  style={{ width: `${Math.max(8, missionProgressPercent)}%` }}
                />
              </div>
            </div>

            {/* Clean Hairline Quest Rows (Identical to HomeTab's Recent Transactions) */}
            <div className="divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
              {missions.map((mission) => {
                const isClaimed = mission.status === 'claimed';
                const isReady = mission.status === 'ready';

                return (
                  <div
                    key={mission.id}
                    onClick={() => {
                      if (!isClaimed) handleMissionAction(mission);
                    }}
                    role={!isClaimed ? 'button' : undefined}
                    tabIndex={!isClaimed ? 0 : undefined}
                    onKeyDown={(e) => {
                      if (!isClaimed && (e.key === 'Enter' || e.key === ' ')) {
                        e.preventDefault();
                        handleMissionAction(mission);
                      }
                    }}
                    className={`py-3.5 flex items-center justify-between gap-3 text-right transition-opacity ${
                      !isClaimed ? 'cursor-pointer hover:opacity-85' : ''
                    }`}
                  >
                    <div className="flex items-center gap-3.5 min-w-0">
                      <div
                        className={`w-11 h-11 rounded-full flex items-center justify-center shrink-0 ${
                          isClaimed || isReady
                            ? 'bg-[#EAF6DF] dark:bg-[#A8E66B]/16 text-[#215928] dark:text-[#A8E66B]'
                            : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2]'
                        }`}
                      >
                        {isClaimed ? (
                          <Check className="w-5 h-5 stroke-[2.5]" />
                        ) : (
                          renderMissionIcon(mission.category)
                        )}
                      </div>

                      <div className="min-w-0 space-y-0.5">
                        <div className="text-[15px] font-extrabold text-[#111512] dark:text-[#F3F5F2] truncate">
                          {mission.titleFa}
                        </div>
                        <div className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] truncate">
                          {mission.subtitleFa}
                        </div>
                      </div>
                    </div>

                    <div className="shrink-0 flex items-center gap-1.5">
                      {isClaimed ? (
                        <span className="text-[13px] font-bold text-[#66716A] dark:text-[#9EA9A1] inline-flex items-center gap-1">
                          <Check className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                          <span dir="ltr" className="font-mono-tabular">
                            +{toPersianDigits(mission.rewardAFN)} ؋
                          </span>
                        </span>
                      ) : isReady ? (
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            handleMissionAction(mission);
                          }}
                          className="h-9 px-3.5 rounded-full bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] text-[12.5px] font-extrabold active:scale-95 transition-transform whitespace-nowrap"
                        >
                          دریافت +{toPersianDigits(mission.rewardAFN)} ؋
                        </button>
                      ) : (
                        <>
                          <span
                            dir="ltr"
                            className="text-[14px] font-black font-mono-tabular text-[#215928] dark:text-[#A8E66B]"
                          >
                            +{toPersianDigits(mission.rewardAFN)} ؋
                          </span>
                          <ChevronLeft className="w-4 h-4 text-[#66716A]" />
                        </>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        ) : (
          /* VIEW B: REFERRAL NETWORK (Minimal Wise/Revolut Style) */
          <div className="space-y-4">
            {/* Quiet 5-Referral Milestone Progress */}
            <div className="space-y-2">
              <div className="flex items-center justify-between text-[13px]">
                <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                  دعوت ۵ دوست = ۱۰۰ افغانی نقدی
                </span>
                {canClaimReferralMilestone ? (
                  <button
                    type="button"
                    onClick={handleClaimReferralMilestone}
                    className="px-3 py-1 rounded-full bg-[#A3E063] text-[#0E2412] text-[12px] font-extrabold"
                  >
                    دریافت ۲۵ ؋
                  </button>
                ) : (
                  <span className="text-[12.5px] font-mono-tabular font-bold text-[#505A53] dark:text-[#9EA9A1]">
                    {toPersianDigits(rewardedFriendsCount)} از ۵ نفر
                  </span>
                )}
              </div>
              <div className="h-1.5 w-full rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] overflow-hidden">
                <div
                  className="h-full rounded-full bg-[#215928] dark:bg-[#A8E66B] transition-all duration-500"
                  style={{ width: `${Math.max(10, referralProgressPercent)}%` }}
                />
              </div>
              <p className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] font-medium">
                ۱۵ افغانی بابت اولین تراکنش هر دوست + ۲۵ افغانی جایزه تکمیل ۵ دعوت
              </p>
            </div>

            {/* Clean Copyable Referral Link Pill */}
            <div className="rounded-[20px] bg-[#ECEEEB] dark:bg-[#1C221F] p-2.5 flex items-center justify-between gap-2">
              <span
                dir="ltr"
                className="text-[12.5px] font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2] truncate select-all px-2"
              >
                {referralLink}
              </span>
              <div className="flex items-center gap-1.5 shrink-0">
                <button
                  type="button"
                  onClick={handleCopyLink}
                  className="h-9 px-3 rounded-full bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] text-[12px] font-extrabold inline-flex items-center gap-1 active:scale-95 transition-transform"
                >
                  {copied ? (
                    <Check className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                  ) : (
                    <Copy className="w-3.5 h-3.5" />
                  )}
                  <span>{copied ? 'کپی شد' : 'کپی'}</span>
                </button>
                <button
                  type="button"
                  onClick={handleShareTelegram}
                  className="h-9 px-3.5 rounded-full bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] text-[12px] font-extrabold inline-flex items-center gap-1 active:scale-95 transition-transform"
                >
                  <Share2 className="w-3.5 h-3.5" />
                  <span>ارسال</span>
                </button>
              </div>
            </div>

            {/* Clean Hairline Friends List */}
            <div className="divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
              {referrals.map((friend) => (
                <div
                  key={friend.id}
                  className="py-3.5 flex items-center justify-between gap-3 text-right"
                >
                  <div className="flex items-center gap-3.5 min-w-0">
                    <div className="w-11 h-11 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center text-[15px] font-extrabold shrink-0">
                      {friend.name.slice(0, 1)}
                    </div>
                    <div className="min-w-0 space-y-0.5">
                      <div className="text-[15px] font-extrabold text-[#111512] dark:text-[#F3F5F2] truncate">
                        {friend.name}
                      </div>
                      <div className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] truncate">
                        {friend.status === 'rewarded'
                          ? 'پاداش ۱۵ افغانی واریز شد'
                          : friend.status === 'ready'
                          ? 'تراکنش اول انجام شد · آماده دریافت'
                          : 'در انتظار اولین تراکنش'}
                      </div>
                    </div>
                  </div>

                  <div className="shrink-0">
                    {friend.status === 'rewarded' ? (
                      <span className="text-[13px] font-bold text-[#66716A] dark:text-[#9EA9A1] inline-flex items-center gap-1">
                        <Check className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                        <span dir="ltr" className="font-mono-tabular">+۱۵ ؋</span>
                      </span>
                    ) : friend.status === 'ready' ? (
                      <button
                        type="button"
                        onClick={() => handleClaimReferral(friend)}
                        className="h-9 px-3.5 rounded-full bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] text-[12.5px] font-extrabold active:scale-95 transition-transform whitespace-nowrap"
                      >
                        دریافت +۱۵ ؋
                      </button>
                    ) : (
                      <button
                        type="button"
                        onClick={() => handleSimulateFriendActivation(friend)}
                        className="text-[13px] font-extrabold text-[#215928] dark:text-[#A8E66B] hover:opacity-80"
                      >
                        پیگیری
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}
      </section>

      {/* ==================== SHEET 1: STREAK SHIELD (WHITE-HAT PROTECTION) ==================== */}
      {showShieldSheet && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="سپر محافظ پیوستگی"
          className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[6px] flex items-end justify-center p-0 sm:p-4"
          onClick={() => setShowShieldSheet(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-[420px] rounded-t-[28px] sm:rounded-[28px] bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] px-5 pt-4 pb-safe-bottom border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] space-y-4 shadow-2xl"
          >
            <div className="w-10 h-1 rounded-full bg-[#DCE0DA] dark:bg-[#272F2A] mx-auto" />

            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2.5">
                <div className="w-10 h-10 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/16 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center">
                  <ShieldCheck className="w-5 h-5" />
                </div>
                <div>
                  <h3 className="text-[16px] font-black">سپر محافظ پیوستگی</h3>
                  <p className="text-[12.5px] font-bold text-[#215928] dark:text-[#A8E66B]">
                    فعال و رایگان برای حساب شما
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setShowShieldSheet(false)}
                aria-label="بستن"
                className="w-10 h-10 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1]"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <p className="text-[13.5px] text-[#505A53] dark:text-[#9EA9A1] leading-relaxed">
              اگر به دلیل قطع اینترنت یا مشغله یک روز نتوانید حضور خود را ثبت کنید، سپر محافظ به‌صورت
              خودکار رکورد ۷ روزه شما را حفظ می‌کند تا هیچ پاداشی از دست نرود.
            </p>

            <button
              type="button"
              onClick={() => setShowShieldSheet(false)}
              className="w-full h-[52px] rounded-full pbank-btn-primary font-extrabold text-[15px]"
            >
              متوجه شدم
            </button>
          </div>
        </div>
      )}

      {/* ==================== SHEET 2: PIONEER TIERS, 3-1-4 PULSE & π FORMULA ==================== */}
      {isGuideOpen && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="سطوح پیشگام و فرمول پاداش"
          className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[6px] flex items-end justify-center p-0 sm:p-4"
          onClick={() => onToggleGuide?.(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-[420px] rounded-t-[28px] sm:rounded-[28px] bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] px-5 pt-4 pb-safe-bottom border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] space-y-4 max-h-[86vh] overflow-y-auto shadow-2xl"
          >
            <div className="w-10 h-1 rounded-full bg-[#DCE0DA] dark:bg-[#272F2A] mx-auto" />

            <div className="flex items-center justify-between">
              <div>
                <h2 className="text-[18px] font-black">سطوح پیشگام و چرخه π</h2>
                <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] mt-0.5">
                  امتیاز فعلی شما: {toPersianDigits(metrics.pioneerPoints)} امتیاز
                </p>
              </div>
              <button
                type="button"
                onClick={() => onToggleGuide?.(false)}
                aria-label="بستن"
                className="w-10 h-10 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1]"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* 3-1-4 Pulse Summary Strip */}
            <div className="grid grid-cols-3 gap-2">
              {metrics.pulse314Rings.map((ring) => (
                <div
                  key={ring.id}
                  className="rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] p-3 text-center space-y-1"
                >
                  <div className="text-[13px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    {ring.titleFa}
                  </div>
                  <div className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B]">
                    {ring.subtitleFa}
                  </div>
                </div>
              ))}
            </div>

            {/* 3 Pioneer Tiers List */}
            <div className="divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
              {tierCatalog.map((tierItem) => {
                const isCurrent = tierItem.id === metrics.tier.id;
                const isUnlocked = metrics.pioneerPoints >= tierItem.minPoints;
                const isSelected = tierItem.id === activeTierInspectId;

                return (
                  <button
                    key={tierItem.id}
                    type="button"
                    onClick={() => {
                      triggerHaptic('selection');
                      setSelectedTierId(tierItem.id);
                    }}
                    className="w-full py-3.5 text-right space-y-1 focus:outline-none"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-2">
                        <span className="text-[15px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                          {tierItem.nameFa}
                        </span>
                        {isCurrent && (
                          <span className="px-2 py-0.5 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/16 text-[#215928] dark:text-[#A8E66B] text-[12px] font-bold">
                            سطح فعلی
                          </span>
                        )}
                      </div>
                      <div className="flex items-center gap-1.5 text-[13px] font-black text-[#215928] dark:text-[#A8E66B]">
                        <span>{tierItem.cashbackRateFa} پاداش</span>
                        {!isUnlocked && <Lock className="w-3.5 h-3.5 text-[#66716A]" />}
                      </div>
                    </div>
                    <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1]">
                      {tierItem.maxPointsLabelFa} · بل برق برشنا: {tierItem.breshnaFeeFa}
                    </p>
                    {isSelected && (
                      <p className="text-[12.5px] font-medium text-[#215928] dark:text-[#A8E66B] pt-0.5">
                        {tierItem.headlinePerkFa}
                      </p>
                    )}
                  </button>
                );
              })}
            </div>

            {/* Season Pool Summary */}
            <div className="rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] p-3.5 flex items-center justify-between text-[13px]">
              <span className="font-bold text-[#505A53] dark:text-[#9EA9A1]">
                مجموع پاداش نقدی فصل اول
              </span>
              <span className="font-black text-[#111512] dark:text-[#F3F5F2]">
                ۱۶۴ افغانی
              </span>
            </div>

            <button
              type="button"
              onClick={() => onToggleGuide?.(false)}
              className="w-full h-[52px] rounded-full pbank-btn-primary font-extrabold text-[15px]"
            >
              بستن
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
