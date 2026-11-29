export interface MissionRewardItem {
  id: string;
  rewardAFN: number;
  points: number;
  status: 'claimed' | 'ready' | 'action_needed';
}

export interface ReferralFriendItem {
  id: string;
  name: string;
  handle: string;
  status: 'rewarded' | 'ready' | 'invited';
  rewardAFN: number;
}

export type PioneerTierId = 'bronze' | 'silver' | 'gold';

export interface PioneerTierInfo {
  id: PioneerTierId;
  nameFa: string;
  badgeFa: string;
  minPoints: number;
  nextTierMinPoints: number | null;
  nextTierNameFa: string | null;
  pointsToNextTier: number;
  progressPercent: number;
  perkSummaryFa: string;
  cashbackRateFa: string;
}

export interface PioneerTierCatalogItem {
  id: PioneerTierId;
  nameFa: string;
  pSystemCode: string;
  minPoints: number;
  maxPointsLabelFa: string;
  cashbackRateFa: string;
  breshnaFeeFa: string;
  headlinePerkFa: string;
  perksFa: string[];
}

export interface Pulse314RingMetric {
  id: 'actions_3' | 'habit_1' | 'network_4';
  digitFa: '۳' | '۱' | '۴';
  titleFa: string;
  subtitleFa: string;
  current: number;
  target: number;
  progressPercent: number;
  isComplete: boolean;
}

export interface ReadyVaultSummary {
  readyMissionsAFN: number;
  readyReferralsAFN: number;
  readyQuestMilestoneAFN: number;
  readyReferralMilestoneAFN: number;
  readyDailyCheckInAFN: number;
  totalInstantClaimableAFN: number;
  readyActionsCount: number;
}

export interface MissionsSummaryMetrics {
  claimedMissionAFN: number;
  readyMissionAFN: number;
  completedMissionsCount: number;
  totalMissionsCount: number;
  rewardedReferralsCount: number;
  readyReferralsCount: number;
  activeReferralsCount: number;
  claimedReferralAFN: number;
  readyReferralAFN: number;
  totalEarnedAFN: number;
  maxSeasonAFN: number;
  remainingEarnableAFN: number;
  pioneerPoints: number;
  tier: PioneerTierInfo;
  pulse314Rings: Pulse314RingMetric[];
  readyVault: ReadyVaultSummary;
}

const PIONEER_TIER_CATALOG: PioneerTierCatalogItem[] = [
  {
    id: 'bronze',
    nameFa: 'پیشگام برنزی',
    pSystemCode: 'پایه · Pure',
    minPoints: 0,
    maxPointsLabelFa: '۰ تا ۴۴ امتیاز',
    cashbackRateFa: '۰.۵٪',
    breshnaFeeFa: 'معمولی',
    headlinePerkFa: 'فعالسازی کیف‌پول و ۰.۵٪ پاداش خرید کریدت',
    perksFa: [
      '۰.۵٪ پاداش نقدی فوری در خرید کریدت موبایل',
      'سپر محافظ پیوستگی ۷ روزه (حفظ رکورد در ۱ روز غیبت)',
      'دریافت ۱۵ افغانی به ازای هر دعوت موفق',
    ],
  },
  {
    id: 'silver',
    nameFa: 'پیشگام نقره‌ای',
    pSystemCode: 'پرو · Pro',
    minPoints: 45,
    maxPointsLabelFa: '۴۵ تا ۹۹ امتیاز',
    cashbackRateFa: '۱.۵٪',
    breshnaFeeFa: '۵۰٪ تخفیف',
    headlinePerkFa: '۱.۵٪ پاداش نقدی کریدت و اولویت تسویه حساب',
    perksFa: [
      '۱.۵٪ پاداش نقدی فوری در خرید کریدت تمام شبکه‌ها',
      '۵۰٪ تخفیف کارمزد پرداخت بل برق برشنا',
      'باز شدن صندوقچه جایزه ۲۰ افغانی چالش‌های بانکی',
    ],
  },
  {
    id: 'gold',
    nameFa: 'پیشگام طلایی',
    pSystemCode: 'پلاتینیوم · π',
    minPoints: 100,
    maxPointsLabelFa: '۱۰۰+ امتیاز',
    cashbackRateFa: '۳.۱۴٪',
    breshnaFeeFa: 'رایگان (۰ ؋)',
    headlinePerkFa: '۳.۱۴٪ پاداش ویژه ماهانه و کارمزد صفر بل برق برشنا',
    perksFa: [
      '۳.۱۴٪ پاداش نقدی ویژه (چرخه π) در خدمات و کریدت',
      'کارمزد صفر (رایگان) در پرداخت بل برق برشنا',
      'نشان رسمی پیشگام طلایی و سقف برداشت VIP',
    ],
  },
];

export function getPioneerTierCatalog(): PioneerTierCatalogItem[] {
  return PIONEER_TIER_CATALOG;
}

export function computePioneerTier(points: number): PioneerTierInfo {
  const safePoints = Math.max(0, Math.floor(points));

  if (safePoints >= 100) {
    return {
      id: 'gold',
      nameFa: 'پیشگام طلایی',
      badgeFa: 'پلاتینیوم · سطح ۳',
      minPoints: 100,
      nextTierMinPoints: null,
      nextTierNameFa: null,
      pointsToNextTier: 0,
      progressPercent: 100,
      perkSummaryFa: '۳.۱۴٪ پاداش نقدی چرخه π و کارمزد صفر بل برق برشنا',
      cashbackRateFa: '۳.۱۴٪',
    };
  }

  if (safePoints >= 45) {
    const span = 100 - 45;
    const progressInTier = safePoints - 45;
    return {
      id: 'silver',
      nameFa: 'پیشگام نقره‌ای',
      badgeFa: 'پرو · سطح ۲',
      minPoints: 45,
      nextTierMinPoints: 100,
      nextTierNameFa: 'پیشگام طلایی',
      pointsToNextTier: Math.max(0, 100 - safePoints),
      progressPercent: Math.min(100, Math.round((progressInTier / span) * 100)),
      perkSummaryFa: '۱.۵٪ پاداش نقدی خرید کریدت و ۵۰٪ تخفیف بل برق',
      cashbackRateFa: '۱.۵٪',
    };
  }

  const span = 45;
  return {
    id: 'bronze',
    nameFa: 'پیشگام برنزی',
    badgeFa: 'پایه · سطح ۱',
    minPoints: 0,
    nextTierMinPoints: 45,
    nextTierNameFa: 'پیشگام نقره‌ای',
    pointsToNextTier: Math.max(0, 45 - safePoints),
    progressPercent: Math.min(100, Math.round((safePoints / span) * 100)),
    perkSummaryFa: '۰.۵٪ پاداش نقدی خرید کریدت و سپر محافظ پیوستگی',
    cashbackRateFa: '۰.۵٪',
  };
}

export function calculatePulse314Rings(input: {
  completedMissionsCount: number;
  checkedInToday: boolean;
  streakDays: number;
  activeReferralsCount: number;
}): Pulse314RingMetric[] {
  const actionsCurrent = Math.min(3, Math.max(0, input.completedMissionsCount));
  const actionsPercent = Math.round((actionsCurrent / 3) * 100);

  const habitCurrent = input.checkedInToday ? 1 : 0;
  const habitPercent = habitCurrent === 1 ? 100 : Math.min(85, Math.round((Math.min(6, input.streakDays) / 7) * 100));

  const networkCurrent = Math.min(4, Math.max(0, input.activeReferralsCount));
  const networkPercent = Math.round((networkCurrent / 4) * 100);

  const toFa = (n: number) => String(n).replace(/\d/g, (d) => '۰۱۲۳۴۵۶۷۸۹'[Number(d)]);

  return [
    {
      id: 'actions_3',
      digitFa: '۳',
      titleFa: 'تراکنش',
      subtitleFa: `${toFa(actionsCurrent)} از ۳ تکمیل`,
      current: actionsCurrent,
      target: 3,
      progressPercent: actionsPercent,
      isComplete: actionsCurrent >= 3,
    },
    {
      id: 'habit_1',
      digitFa: '۱',
      titleFa: 'حضور',
      subtitleFa: input.checkedInToday ? 'امروز ثبت شد' : 'آماده ثبت',
      current: habitCurrent,
      target: 1,
      progressPercent: habitPercent,
      isComplete: habitCurrent >= 1,
    },
    {
      id: 'network_4',
      digitFa: '۴',
      titleFa: 'دعوت',
      subtitleFa: `${toFa(networkCurrent)} از ۴ فعال`,
      current: networkCurrent,
      target: 4,
      progressPercent: networkPercent,
      isComplete: networkCurrent >= 4,
    },
  ];
}

export function calculateMissionsMetrics(input: {
  missions: MissionRewardItem[];
  referrals: ReferralFriendItem[];
  streakClaimedAFN: number;
  questCompletionBonusAFN: number;
  referralMilestoneBonusAFN: number;
  checkedInToday?: boolean;
  streakDays?: number;
  canClaimQuestBonus?: boolean;
  canClaimReferralMilestone?: boolean;
}): MissionsSummaryMetrics {
  const claimedMissionAFN = input.missions
    .filter((m) => m.status === 'claimed')
    .reduce((sum, m) => sum + m.rewardAFN, 0);

  const readyMissionAFN = input.missions
    .filter((m) => m.status === 'ready')
    .reduce((sum, m) => sum + m.rewardAFN, 0);

  const completedMissionsCount = input.missions.filter(
    (m) => m.status === 'claimed' || m.status === 'ready'
  ).length;

  const missionPoints = input.missions
    .filter((m) => m.status === 'claimed' || m.status === 'ready')
    .reduce((sum, m) => sum + m.points, 0);

  const rewardedReferrals = input.referrals.filter((r) => r.status === 'rewarded');
  const readyReferrals = input.referrals.filter((r) => r.status === 'ready');
  const activeReferralsCount = rewardedReferrals.length + readyReferrals.length;

  const claimedReferralAFN = rewardedReferrals.reduce((sum, r) => sum + r.rewardAFN, 0);
  const readyReferralAFN = readyReferrals.reduce((sum, r) => sum + r.rewardAFN, 0);

  const totalEarnedAFN =
    claimedMissionAFN +
    claimedReferralAFN +
    Math.max(0, input.streakClaimedAFN) +
    Math.max(0, input.questCompletionBonusAFN) +
    Math.max(0, input.referralMilestoneBonusAFN);

  // Max season pool: 30 AFN (5 missions) + 20 AFN (5-mission bonus) + 75 AFN (5 referrals) + 25 AFN (5-referral bonus) + 14 AFN (7-day streak) = 164 AFN
  const maxSeasonAFN = 164;
  const remainingEarnableAFN = Math.max(0, maxSeasonAFN - totalEarnedAFN);

  const referralPoints = activeReferralsCount * 15;
  const streakPoints = Math.min(28, Math.floor(Math.max(0, input.streakClaimedAFN) * 1.5));
  const pioneerPoints = missionPoints + referralPoints + streakPoints;

  const checkedInToday = input.checkedInToday ?? true;
  const streakDays = input.streakDays ?? Math.floor(Math.max(0, input.streakClaimedAFN) / 2);

  const readyQuestMilestoneAFN = input.canClaimQuestBonus ? 20 : 0;
  const readyReferralMilestoneAFN = input.canClaimReferralMilestone ? 25 : 0;
  const readyDailyCheckInAFN = checkedInToday ? 0 : 2;

  const readyMissionsCount = input.missions.filter((m) => m.status === 'ready').length;
  const readyActionsCount =
    readyMissionsCount +
    readyReferrals.length +
    (readyQuestMilestoneAFN > 0 ? 1 : 0) +
    (readyReferralMilestoneAFN > 0 ? 1 : 0) +
    (readyDailyCheckInAFN > 0 ? 1 : 0);

  const readyVault: ReadyVaultSummary = {
    readyMissionsAFN: readyMissionAFN,
    readyReferralsAFN: readyReferralAFN,
    readyQuestMilestoneAFN,
    readyReferralMilestoneAFN,
    readyDailyCheckInAFN,
    totalInstantClaimableAFN:
      readyMissionAFN +
      readyReferralAFN +
      readyQuestMilestoneAFN +
      readyReferralMilestoneAFN +
      readyDailyCheckInAFN,
    readyActionsCount,
  };

  return {
    claimedMissionAFN,
    readyMissionAFN,
    completedMissionsCount,
    totalMissionsCount: input.missions.length,
    rewardedReferralsCount: rewardedReferrals.length,
    readyReferralsCount: readyReferrals.length,
    activeReferralsCount,
    claimedReferralAFN,
    readyReferralAFN,
    totalEarnedAFN,
    maxSeasonAFN,
    remainingEarnableAFN,
    pioneerPoints,
    tier: computePioneerTier(pioneerPoints),
    pulse314Rings: calculatePulse314Rings({
      completedMissionsCount,
      checkedInToday,
      streakDays,
      activeReferralsCount,
    }),
    readyVault,
  };
}
