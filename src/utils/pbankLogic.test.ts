import test from 'node:test';
import assert from 'node:assert/strict';
import {
  formatAFN,
  groupDigitsLTR,
  numberToPersianWords,
  toEnglishDigits,
  getKycLimits,
  calculateServiceFee,
  validateTransfer,
  calculateZakat,
  evaluateTransactionRisk,
  detectAfghanOperator,
  maskRecipientName,
  filterTransactions,
  validateAfghanPhone,
  validateOtpCode,
  validateTelegramUsername,
  validatePBankPassword,
  getSmartFiveContacts,
  type Beneficiary,
  type TransactionRecord,
} from './pbankLogic';

test('formatAFN, digit conversion, onboarding phone/OTP, unique Telegram username, and English password validation work accurately', () => {
  assert.equal(formatAFN(12450, false), '12,450');
  assert.equal(formatAFN(12450, true), '۱۲,۴۵۰');
  assert.equal(toEnglishDigits('۱۲۳۴۵'), '12345');
  assert.equal(validateAfghanPhone('۰۷۹۹۱۲۳۴۵۶').valid, true);
  assert.equal(validateAfghanPhone('0799123456').formatted, '0799 123 456');
  assert.equal(validateAfghanPhone('0812345').valid, false);
  assert.equal(validateOtpCode('۴۸۲۹۱'), true);
  assert.equal(validateOtpCode('123'), false);

  // Telegram unique username checks
  assert.equal(validateTelegramUsername('@yousef_af').valid, true);
  assert.equal(validateTelegramUsername('@yousef_af').normalized, 'yousef_af');
  assert.equal(validateTelegramUsername('@pbank').valid, false);
  assert.equal(validateTelegramUsername('@pbank').isUnique, false);
  assert.equal(validateTelegramUsername('ab').valid, false);

  // Password policy: English only, >= 6 chars, lowercase + uppercase + digit
  assert.equal(validatePBankPassword('Pbank2026').valid, true);
  assert.equal(validatePBankPassword('pbank2026').valid, false); // missing uppercase
  assert.equal(validatePBankPassword('PBANK2026').valid, false); // missing lowercase
  assert.equal(validatePBankPassword('PbankAbc').valid, false); // missing digit
  assert.equal(validatePBankPassword('Pb12').valid, false); // < 6 chars
  assert.equal(validatePBankPassword('Pbank۱۲۳').valid, false); // non-English chars
});

test('calculateServiceFee matches Chapter 10 blueprint table', () => {
  assert.equal(calculateServiceFee('p2p_transfer', 500), 0);
  assert.equal(calculateServiceFee('mobile_topup', 200), 0);
  assert.equal(calculateServiceFee('utility_bill', 1250), 5);
  assert.equal(calculateServiceFee('ticket', 4500), 50);
  assert.equal(calculateServiceFee('zakat', 2500), 0);
});

test('validateTransfer enforces balance and 3-tier KYC limits', () => {
  // Valid Level 2 transfer
  const ok = validateTransfer({
    amount: 500,
    balance: 12450,
    kycLevel: 2,
    monthlySpent: 1000,
    txType: 'p2p_transfer',
  });
  assert.equal(ok.valid, true);
  assert.equal(ok.fee, 0);
  assert.equal(ok.total, 500);

  // Exceeds Level 1 per-tx limit (500 AFN)
  const kycFail = validateTransfer({
    amount: 1200,
    balance: 4000,
    kycLevel: 1,
    monthlySpent: 0,
  });
  assert.equal(kycFail.valid, false);
  assert.equal(kycFail.errorCode, 'KYC_LIMIT_EXCEEDED');

  // Insufficient balance
  const balFail = validateTransfer({
    amount: 15000,
    balance: 12450,
    kycLevel: 2,
    monthlySpent: 0,
  });
  assert.equal(balFail.valid, false);
  assert.equal(balFail.errorCode, 'INSUFFICIENT_BALANCE');
  assert.equal(balFail.shortage, 2550);
});

test('calculateZakat computes Nisab (85g gold) and 2.5% Zakat accurately', () => {
  const belowNisab = calculateZakat({
    cashAFN: 100000,
    goldGrams: 10,
    silverGrams: 0,
    goldPricePerGramAFN: 7000,
  });
  assert.equal(belowNisab.nisabAFN, 595000);
  assert.equal(belowNisab.totalWealthAFN, 170000);
  assert.equal(belowNisab.isEligible, false);
  assert.equal(belowNisab.zakatDueAFN, 0);

  const eligible = calculateZakat({
    cashAFN: 400000,
    goldGrams: 40, // 280,000 AFN -> total 680,000 AFN
    silverGrams: 0,
    goldPricePerGramAFN: 7000,
  });
  assert.equal(eligible.isEligible, true);
  assert.equal(eligible.totalWealthAFN, 680000);
  assert.equal(eligible.zakatDueAFN, 17000);
});

test('evaluateTransactionRisk scores low and high risk transfers properly', () => {
  const safe = evaluateTransactionRisk({
    amount: 500,
    isNewRecipient: false,
    recentTxCount5Min: 1,
    avgTransactionAmount: 1000,
  });
  assert.equal(safe.action, 'AUTO_APPROVE');
  assert.equal(safe.score <= 30, true);

  const risky = evaluateTransactionRisk({
    amount: 25000,
    isNewRecipient: true,
    recentTxCount5Min: 12,
    avgTransactionAmount: 1000,
  });
  assert.equal(risky.score > 70, true);
  assert.equal(risky.action, 'AUTO_BLOCK');
});

test('detectAfghanOperator and maskRecipientName work as specified (including ATOMA 077/076)', () => {
  assert.equal(detectAfghanOperator('+93799123456').id, 'roshan');
  assert.equal(detectAfghanOperator('0788123456').id, 'etisalat');
  assert.equal(detectAfghanOperator('0700123456').id, 'awcc');
  assert.equal(detectAfghanOperator('0777123456').id, 'atoma');
  assert.equal(detectAfghanOperator('777123456').nameFa, 'اتوما');
  assert.equal(detectAfghanOperator('0766123456').nameEn, 'ATOMA');
  assert.equal(maskRecipientName('احمد ولی'), 'احمد و***');
});

test('filterTransactions filters by direction and search query', () => {
  const sample: TransactionRecord[] = [
    {
      id: '1',
      referenceId: 'REF-1001',
      tbTransferId: '3847291',
      type: 'p2p_transfer',
      direction: 'out',
      amount: 500,
      fee: 0,
      counterpartyName: 'احمد ولی',
      shariaContract: 'Hawala',
      shariaLabelFa: 'حواله',
      status: 'completed',
      description: 'انتقال وجه',
      createdAt: 'امروز',
      timestampMs: 1,
      amlScore: 10,
    },
    {
      id: '2',
      referenceId: 'REF-1002',
      tbTransferId: '3847292',
      type: 'utility_bill',
      direction: 'out',
      amount: 1250,
      fee: 5,
      counterpartyName: 'شرکت برشنا (DABS)',
      provider: 'DABS',
      shariaContract: 'Wakalah',
      shariaLabelFa: 'وکالت',
      status: 'completed',
      description: 'پرداخت بل برق کابل',
      createdAt: 'دیروز',
      timestampMs: 2,
      amlScore: 8,
    },
  ];

  assert.equal(filterTransactions(sample, 'services', '').length, 1);
  assert.equal(filterTransactions(sample, 'all', 'احمد').length, 1);
});

test('FSD v2.1 & Clean Architecture fitness: strict unidirectional layer boundaries and zero UI coupling', async () => {
  const fs = await import('node:fs');
  const path = await import('node:path');

  const root = process.cwd();
  const sharedFormatters = fs.readFileSync(path.join(root, 'src/shared/lib/formatters.ts'), 'utf8');
  const entityKyc = fs.readFileSync(path.join(root, 'src/entities/kyc/model.ts'), 'utf8');
  const entityLedger = fs.readFileSync(path.join(root, 'src/entities/ledger/model.ts'), 'utf8');
  const featureTransfer = fs.readFileSync(
    path.join(root, 'src/features/p2p-transfer/model/transferUseCase.ts'),
    'utf8'
  );
  const featureZakat = fs.readFileSync(
    path.join(root, 'src/features/islamic-finance/model/zakatUseCase.ts'),
    'utf8'
  );

  // 1. Zero React/DOM imports in Domain & Application Use-Case layers (Clean Architecture rule)
  for (const src of [sharedFormatters, entityKyc, entityLedger, featureTransfer, featureZakat]) {
    assert.equal(/from ['"]react['"]/.test(src), false, 'Domain/UseCase must not import React');
  }

  // 2. FSD Layer Rule: shared cannot import from entities, features, widgets, or components
  assert.equal(/entities|features|widgets|components/.test(sharedFormatters), false);

  // 3. FSD Layer Rule: entities cannot import from features, widgets, or components
  assert.equal(/features|widgets|components/.test(entityKyc), false);
  assert.equal(/features|widgets|components/.test(entityLedger), false);
});

test('getSmartFiveContacts ranks PBank contacts by recency and moves interacted person to slot #1', () => {
  const sampleContacts: Beneficiary[] = [
    {
      id: 'c1',
      name: 'احمد',
      phone: '0799111111',
      city: 'کابل',
      tag: 'friend',
      avatarColor: '#7C3AED',
      isPBankMember: true,
      lastInteractionAt: 1000,
    },
    {
      id: 'c2',
      name: 'مریم',
      phone: '0799222222',
      city: 'هرات',
      tag: 'family',
      avatarColor: '#7C3AED',
      isPBankMember: true,
      lastInteractionAt: 2000,
    },
    {
      id: 'c3',
      name: 'بلال (بدون پی‌بانک)',
      phone: '0700333333',
      city: 'کابل',
      tag: 'friend',
      avatarColor: '#64748B',
      isPBankMember: false,
      lastInteractionAt: 9999,
    },
  ];

  const ranked = getSmartFiveContacts(sampleContacts);
  assert.equal(ranked.length, 2);
  assert.equal(ranked[0].id, 'c2');
  assert.equal(ranked[1].id, 'c1');
});

test('numberToPersianWords and groupDigitsLTR support Law 9 & Law 10 financial readability', () => {
  assert.equal(numberToPersianWords(0), 'صفر');
  assert.equal(numberToPersianWords(950), 'نهصد و پنجاه');
  assert.equal(numberToPersianWords(1500), 'یک هزار و پانصد');
  assert.equal(numberToPersianWords(12450), 'دوازده هزار و چهارصد و پنجاه');
  assert.equal(groupDigitsLTR('1016119140502200', 4), '1016 1191 4050 2200');
  assert.equal(groupDigitsLTR('۰۷۹۹۱۲۳۴۵۶', 4), '0799 1234 56');
});


