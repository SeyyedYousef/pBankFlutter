import test from 'node:test';
import assert from 'node:assert/strict';
import {
  computePioneerTier,
  calculateMissionsMetrics,
  getPioneerTierCatalog,
  calculatePulse314Rings,
} from './missionsLogic.ts';

test('computePioneerTier assigns bronze, silver, and gold tiers accurately with π 3.14% top reward', () => {
  const bronze = computePioneerTier(20);
  assert.equal(bronze.id, 'bronze');
  assert.equal(bronze.nextTierNameFa, 'پیشگام نقره‌ای');
  assert.equal(bronze.pointsToNextTier, 25);
  assert.equal(bronze.cashbackRateFa, '۰.۵٪');

  const silver = computePioneerTier(60);
  assert.equal(silver.id, 'silver');
  assert.equal(silver.nextTierNameFa, 'پیشگام طلایی');
  assert.equal(silver.pointsToNextTier, 40);
  assert.equal(silver.cashbackRateFa, '۱.۵٪');

  const gold = computePioneerTier(115);
  assert.equal(gold.id, 'gold');
  assert.equal(gold.nextTierNameFa, null);
  assert.equal(gold.progressPercent, 100);
  assert.equal(gold.cashbackRateFa, '۳.۱۴٪');
});

test('getPioneerTierCatalog exposes 3 structured tiers aligned with DESIGN.md §8.2', () => {
  const catalog = getPioneerTierCatalog();
  assert.equal(catalog.length, 3);
  assert.equal(catalog[2].cashbackRateFa, '۳.۱۴٪');
  assert.equal(catalog[2].breshnaFeeFa, 'رایگان (۰ ؋)');
});

test('calculatePulse314Rings calculates the 3-1-4 Pulse progress rings accurately', () => {
  const rings = calculatePulse314Rings({
    completedMissionsCount: 2,
    checkedInToday: false,
    streakDays: 3,
    activeReferralsCount: 3,
  });
  assert.equal(rings.length, 3);
  assert.equal(rings[0].digitFa, '۳');
  assert.equal(rings[0].current, 2);
  assert.equal(rings[1].digitFa, '۱');
  assert.equal(rings[1].isComplete, false);
  assert.equal(rings[2].digitFa, '۴');
  assert.equal(rings[2].current, 3);
});

test('calculateMissionsMetrics computes accurate AFN totals, ready vault, and pioneer points', () => {
  const summary = calculateMissionsMetrics({
    missions: [
      { id: 'm1', rewardAFN: 10, points: 15, status: 'claimed' },
      { id: 'm2', rewardAFN: 5, points: 10, status: 'claimed' },
      { id: 'm3', rewardAFN: 5, points: 10, status: 'ready' },
      { id: 'm4', rewardAFN: 5, points: 10, status: 'action_needed' },
      { id: 'm5', rewardAFN: 5, points: 10, status: 'action_needed' },
    ],
    referrals: [
      { id: 'r1', name: 'امید', handle: '@omid', status: 'rewarded', rewardAFN: 15 },
      { id: 'r2', name: 'مریم', handle: '@maryam', status: 'ready', rewardAFN: 15 },
      { id: 'r3', name: 'فرهاد', handle: '@farhad', status: 'invited', rewardAFN: 15 },
    ],
    streakClaimedAFN: 6,
    questCompletionBonusAFN: 0,
    referralMilestoneBonusAFN: 0,
    checkedInToday: false,
    streakDays: 3,
  });

  assert.equal(summary.claimedMissionAFN, 15);
  assert.equal(summary.readyMissionAFN, 5);
  assert.equal(summary.claimedReferralAFN, 15);
  assert.equal(summary.readyReferralAFN, 15);
  assert.equal(summary.totalEarnedAFN, 36);
  assert.equal(summary.remainingEarnableAFN, 128);
  assert.equal(summary.pioneerPoints, 74);
  assert.equal(summary.tier.id, 'silver');
  assert.equal(summary.readyVault.totalInstantClaimableAFN, 22); // 5 mission + 15 referral + 2 daily pulse
  assert.equal(summary.readyVault.readyActionsCount, 3);
});
