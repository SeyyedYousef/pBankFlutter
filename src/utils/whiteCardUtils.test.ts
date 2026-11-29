import test from 'node:test';
import assert from 'node:assert/strict';
import {
  validateWhiteCardQrOrSerial,
  validatePhysicalCardPin,
  getWhiteCardLimitsByTier,
  formatVerticalFourByFourPan,
} from './whiteCardUtils.ts';

test('validateWhiteCardQrOrSerial detects factory card color from QR/serial and assigns AfPay 9704 BIN', () => {
  // Pistachio default card
  const resPst = validateWhiteCardQrOrSerial('pbank://card/PB-PST-9040');
  assert.equal(resPst.valid, true);
  assert.equal(resPst.code, 'VALID');
  assert.equal(resPst.serial, 'PB-PST-9040');
  assert.equal(resPst.cardNumber, '9704291048219040');
  assert.equal(resPst.colorCode, 'pistachio');

  // Lapis Blue card
  const resBlu = validateWhiteCardQrOrSerial('PB-BLU-4812');
  assert.equal(resBlu.valid, true);
  assert.equal(resBlu.serial, 'PB-BLU-4812');
  assert.equal(resBlu.colorCode, 'lapis');

  // Obsidian Black card
  const resBlk = validateWhiteCardQrOrSerial('PB-BLK-7731');
  assert.equal(resBlk.valid, true);
  assert.equal(resBlk.serial, 'PB-BLK-7731');
  assert.equal(resBlk.colorCode, 'obsidian');

  // Pearl White card with Persian digits
  const resWht = validateWhiteCardQrOrSerial('PB-WHT-۷۷۸۸');
  assert.equal(resWht.valid, true);
  assert.equal(resWht.serial, 'PB-WHT-7788');
  assert.equal(resWht.colorCode, 'white');
});

test('formatVerticalFourByFourPan formats 16-digit PAN into 4 vertical groups like BluBank back', () => {
  const unmasked = formatVerticalFourByFourPan('9704291048219040', false);
  assert.deepEqual(unmasked, ['9704', '2910', '4821', '9040']);

  const masked = formatVerticalFourByFourPan('9704291048219040', true);
  assert.deepEqual(masked, ['9704', '••••', '••••', '9040']);
});

test('validateWhiteCardQrOrSerial catches empty, invalid, already-linked, and expired edge cases', () => {
  assert.equal(validateWhiteCardQrOrSerial('   ').code, 'EMPTY');
  assert.equal(validateWhiteCardQrOrSerial('hello-world').code, 'INVALID_FORMAT');
  assert.equal(
    validateWhiteCardQrOrSerial('PB-PST-USED-0000').code,
    'ALREADY_LINKED'
  );
  assert.equal(
    validateWhiteCardQrOrSerial('PB-PST-EXP-9999').code,
    'EXPIRED_CARD'
  );
});

test('validatePhysicalCardPin blocks weak sequential or repeated PINs and accepts strong 4-digit PINs', () => {
  assert.equal(validatePhysicalCardPin('12').valid, false);
  assert.equal(validatePhysicalCardPin('1111').valid, false);
  assert.equal(validatePhysicalCardPin('۰۰۰۰').valid, false);
  assert.equal(validatePhysicalCardPin('1234').valid, false);
  assert.equal(validatePhysicalCardPin('۹۸۷۶').valid, false);

  assert.equal(validatePhysicalCardPin('4829').valid, true);
  assert.equal(validatePhysicalCardPin('۷۳۹۱').valid, true);
});

test('getWhiteCardLimitsByTier returns Da Afghanistan Bank (DAB) and AfPay statutory AFN limits', () => {
  const t1 = getWhiteCardLimitsByTier(1);
  const t2 = getWhiteCardLimitsByTier(2);
  const t3 = getWhiteCardLimitsByTier(3);

  assert.equal(t1.dailyTransferAfn, 20_000);
  assert.equal(t2.dailyAtmCashAfn, 50_000);
  assert.equal(t2.weeklyAtmCashAfn, 150_000);
  assert.equal(t2.monthlyTotalAfn, 500_000);
  assert.equal(t3.monthlyTotalAfn, 2_500_000);
  assert.ok(t3.dailyAtmCashAfn > t2.dailyAtmCashAfn);
});
