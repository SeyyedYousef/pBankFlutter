import test from 'node:test';
import assert from 'node:assert/strict';
import {
  applyTransferUndo,
  calculateSafeSendMaxAFN,
  calculateUndoRemainingSeconds,
  formatDariVoiceAnnouncement,
  formatSenderPhoneForReceipt,
  generateDynamicQrModules,
  getPremiumPlans,
  getTransactionReadReceiptInfo,
  PBANK_PREMIUM_CAPABILITIES,
  resolveContactOnlinePresence,
  resolveSmartRecipientIdentifier,
} from './premiumUtils';
import type { TransactionRecord } from './pbankLogic';

test('getPremiumPlans implements 2026 decoy pricing making 6-month (semiannual) the hero target', () => {
  const plans = getPremiumPlans();
  assert.equal(plans.length, 3);
  assert.equal(plans[0].id, 'semiannual');
  assert.equal(plans[0].durationMonths, 6);
  assert.equal(plans[0].totalPriceAFN, 590);
  assert.equal(plans[0].monthlyEquivalentAFN, 98);
  assert.equal(plans[0].discountPercent, 55);
  assert.equal(plans[0].role, 'hero_target');

  // 3-month decoy trap is only 100 AFN cheaper than 6-month for half the duration
  assert.equal(plans[1].id, 'quarterly');
  assert.equal(plans[1].totalPriceAFN, 490);
  assert.equal(plans[1].role, 'decoy_trap');

  // 1-month unattractive anchor has 0% discount
  assert.equal(plans[2].id, 'monthly');
  assert.equal(plans[2].totalPriceAFN, 220);
  assert.equal(plans[2].discountPercent, 0);
  assert.equal(plans[2].role, 'unattractive_anchor');
});

test('PBANK_PREMIUM_CAPABILITIES lists all 9 approved capabilities', () => {
  assert.equal(PBANK_PREMIUM_CAPABILITIES.length, 9);
  const ids = PBANK_PREMIUM_CAPABILITIES.map((c) => c.id);
  assert.ok(ids.includes('blue_tick'));
  assert.ok(ids.includes('aura_glow'));
  assert.ok(ids.includes('ghost_mode'));
  assert.ok(ids.includes('read_receipt'));
  assert.ok(ids.includes('golden_receipt'));
  assert.ok(ids.includes('phone_privacy'));
  assert.ok(ids.includes('voice_announcer'));
  assert.ok(ids.includes('business_qr'));
  assert.ok(ids.includes('gift_friends'));
});

test('universal 10-second Undo transfer reverses transaction and refunds balance for all users', () => {
  const now = 1_700_000_000_000;
  assert.equal(calculateUndoRemainingSeconds(now - 3000, now), 7);
  assert.equal(calculateUndoRemainingSeconds(now - 12000, now), 0);

  const mockTx: TransactionRecord = {
    id: 'tx-undo-1',
    referenceId: 'PB-999111',
    tbTransferId: 'tb-1',
    type: 'p2p_transfer',
    direction: 'out',
    amount: 500,
    fee: 0,
    counterpartyName: 'احمد ولی قاسمی',
    shariaContract: 'Hawala',
    shariaLabelFa: 'انتقال فوری',
    status: 'completed',
    description: 'تست لغو انتقال',
    createdAt: 'همین الان',
    timestampMs: now,
    amlScore: 1,
  };

  const result = applyTransferUndo([mockTx], 8156, 500, 'tx-undo-1');
  assert.equal(result.undone, true);
  assert.equal(result.refundedAmountAFN, 500);
  assert.equal(result.nextBalanceAFN, 8656);
  assert.equal(result.nextMonthlySpentAFN, 0);
  assert.equal(result.nextTransactions.length, 0);
});

test('resolveContactOnlinePresence allows Premium users to see online times even with stealth mode enabled', () => {
  const locked = resolveContactOnlinePresence('ben-1', false, true);
  assert.equal(locked.canSeeExactPresence, false);

  const unlockedStealth = resolveContactOnlinePresence('ben-1', true, true);
  assert.equal(unlockedStealth.canSeeExactPresence, true);
  assert.equal(unlockedStealth.isOnline, true);
  assert.equal(unlockedStealth.shortBadgeFa, 'آنلاین');
});

test('formatSenderPhoneForReceipt masks phone number when Premium privacy mode is enabled', () => {
  const masked = formatSenderPhoneForReceipt('0799 123 456', true, true);
  assert.ok(masked.includes('•••'));
  assert.ok(masked.includes('محرمانه پریمیوم'));

  const visible = formatSenderPhoneForReceipt('0799 123 456', false, true);
  assert.ok(!visible.includes('•••'));
});

test('formatDariVoiceAnnouncement and getTransactionReadReceiptInfo produce accurate Dari output', () => {
  const speech = formatDariVoiceAnnouncement(1500, 'احمد ولی قاسمی');
  assert.ok(speech.includes('۱,۵۰۰'));
  assert.ok(speech.includes('احمد ولی قاسمی'));

  const readReceipt = getTransactionReadReceiptInfo('tx-101', 'out');
  assert.equal(readReceipt.isRead, true);
  assert.ok(readReceipt.statusTextFa.includes('مشاهده‌شده توسط گیرنده'));
});

test('resolveSmartRecipientIdentifier detects Afghan mobile phone, @username, and IBAN/AfPay card', () => {
  const phoneRes = resolveSmartRecipientIdentifier('۰۷۹۹ ۴۵۶ ۱۲۳');
  assert.equal(phoneRes.matched, true);
  assert.equal(phoneRes.kind, 'phone');
  assert.equal(phoneRes.normalizedValue, '0799456123');
  assert.ok(phoneRes.verificationBadgeFa.includes('روشن'));

  const userRes = resolveSmartRecipientIdentifier('@Ahmad_AF');
  assert.equal(userRes.matched, true);
  assert.equal(userRes.kind, 'username');
  assert.equal(userRes.normalizedValue, '@ahmad_af');

  const ibanRes = resolveSmartRecipientIdentifier('AF93 0001 2345 9040');
  assert.equal(ibanRes.matched, true);
  assert.equal(ibanRes.kind, 'iban_card');
  assert.ok(ibanRes.displayLabelFa.includes('9040'));
});

test('calculateSafeSendMaxAFN and generateDynamicQrModules work deterministically', () => {
  assert.equal(calculateSafeSendMaxAFN(8656, 20000, 50000, 10000), 8656);
  assert.equal(calculateSafeSendMaxAFN(25000, 10000, 50000, 5000), 10000);
  assert.equal(calculateSafeSendMaxAFN(25000, 20000, 50000, 46000), 4000);

  const qr1000 = generateDynamicQrModules('yousef_af', 1000);
  const qr5000 = generateDynamicQrModules('yousef_af', 5000);
  assert.equal(qr1000.length, 25);
  assert.equal(qr1000[0].length, 25);
  assert.equal(qr1000[12][12], false); // center reserved for PBank crest
  assert.equal(qr1000[18][18], true); // Version-2 alignment center dot
  assert.notDeepEqual(qr1000, qr5000);
});

