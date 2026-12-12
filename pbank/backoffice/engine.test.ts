import assert from 'node:assert/strict';
import test from 'node:test';
import {
  DEMO_ADMIN_PROFILES,
  PBankBackOfficeEngine,
  buildPacs008Xml,
  jaroWinklerSimilarity,
  normalizeMultilingualName,
  packIso8583Wire,
  screenWatchman,
  soundexToken,
  unpackIso8583Wire,
  type AdminPrincipal,
} from './engine.js';

function makePrincipal(
  key: keyof typeof DEMO_ADMIN_PROFILES,
  mfaVerified = true
): AdminPrincipal {
  return {
    ...DEMO_ADMIN_PROFILES[key],
    mfaVerified,
    expUnix: Math.floor(Date.now() / 1000) + 3600,
  };
}

test('Admin HMAC tokens verify cleanly and reject tampering or missing MFA', () => {
  const engine = new PBankBackOfficeEngine({ stateFilePath: null });
  const admin = makePrincipal('super_admin', true);
  const token = engine.issueAdminToken(admin);

  const verified = engine.verifyAdminToken(token);
  assert.equal(verified.email, admin.email);
  assert.equal(verified.role, 'super_admin');

  // Tamper signature byte
  const lastChar = token.endsWith('a') ? 'b' : 'a';
  const tampered = token.slice(0, -1) + lastChar;
  assert.throws(() => engine.verifyAdminToken(tampered), /امضای توکن/);

  // Reject MFA=false token
  const noMfaToken = engine.issueAdminToken(makePrincipal('ops_admin', false));
  assert.throws(() => engine.verifyAdminToken(noMfaToken), /MFA/);
});

test('Watchman AML normalizes Dari/Arabic variants and matches sanctions/PEP via Jaro-Winkler + Soundex', () => {
  const norm = normalizeMultilingualName('مُحَمَّد ظاهِر كَريمي');
  assert.equal(norm, 'محمد ظاهر کریمی');
  assert.equal(soundexToken('Karimi'), soundexToken('Kareemy'));
  assert.ok(jaroWinklerSimilarity('sirajuddin haqqani', 'sirajudin haqani') > 0.9);

  const pepResult = screenWatchman('محمد ظاهر کريمي');
  assert.equal(pepResult.disposition, 'block_and_file_str');
  assert.ok(pepResult.topScore >= 0.92);
  assert.ok(pepResult.hits.some((h) => h.isPep));

  const cleanResult = screenWatchman('فریدون بارکزی');
  assert.equal(cleanResult.disposition, 'clear');
  assert.equal(cleanResult.hits.length, 0);
});

test('Ballerine Maker-Checker enforces two distinct officers for MLRO cases and RBAC blocks unauthorized roles', () => {
  const engine = new PBankBackOfficeEngine({ stateFilePath: null });
  const maker = makePrincipal('compliance_1');
  const checker = makePrincipal('compliance_2');
  const support = makePrincipal('support_agent');

  const mlroCase = engine
    .getOverview()
    .kycCases.find((c) => c.status === 'escalated_to_mlro');
  assert.ok(mlroCase);

  // Support agent cannot decide KYC
  assert.throws(
    () => engine.decideKycCase(support, mlroCase.caseId, 'approved', 'unauthorized'),
    /افسر تطبیق/
  );

  // First officer records Maker approval -> stays escalated_to_mlro
  const afterMaker = engine.decideKycCase(maker, mlroCase.caseId, 'approved', 'بررسی اولیه انجام شد');
  assert.equal(afterMaker.status, 'escalated_to_mlro');
  assert.equal(afterMaker.makerAdminId, maker.adminId);

  // Same officer cannot act as Checker
  assert.throws(
    () => engine.decideKycCase(maker, mlroCase.caseId, 'approved', 'تلاش تکراری'),
    /کنترل دوگانه/
  );

  // Second distinct officer finalizes approval
  const afterChecker = engine.decideKycCase(checker, mlroCase.caseId, 'approved', 'تأیید نهایی MLRO');
  assert.equal(afterChecker.status, 'approved');
  assert.equal(afterChecker.checkerAdminId, checker.adminId);
});

test('ZEN live decision table hot-reloads atomically and updates live fee/cashback math', () => {
  const engine = new PBankBackOfficeEngine({ stateFilePath: null });
  const ops = makePrincipal('ops_admin');
  const support = makePrincipal('support_agent');

  const before = engine.evaluateDecisionRule({
    channel: 'breshna',
    kycTier: 2,
    isPremium: false,
    amountAfn: 10000,
  });
  assert.equal(before.tableVersion, 1);
  assert.equal(before.cashbackAfn, 100); // 100 bps = 1%

  // Support agent blocked by RBAC
  assert.throws(
    () => engine.hotReloadDecisionTable(support, engine.getOverview().decisionTable.rules, 'no perm'),
    /مدیر عملیات/
  );

  const nextRules = engine.getOverview().decisionTable.rules.map((r) =>
    r.ruleId === 'R-BRESHNA-CASHBACK' ? { ...r, cashbackBps: 250 } : r
  );
  const updated = engine.hotReloadDecisionTable(ops, nextRules, 'افزایش پاداش برشنا به ۲.۵٪');
  assert.equal(updated.version, 2);

  const after = engine.evaluateDecisionRule({
    channel: 'breshna',
    kycTier: 2,
    isPremium: false,
    amountAfn: 10000,
  });
  assert.equal(after.tableVersion, 2);
  assert.equal(after.cashbackAfn, 250);
});

test('Durable Saga executes compensating TigerBeetle refund on terminal external rail failure', () => {
  const engine = new PBankBackOfficeEngine({ stateFilePath: null });
  const ops = makePrincipal('ops_admin');
  const reservedSaga = engine
    .getOverview()
    .sagas.find((s) => s.state === 'ledger_debit_reserved');
  assert.ok(reservedSaga);

  const compensated = engine.compensateSaga(ops, reservedSaga.sagaId, 'breshna_gateway_504');
  assert.equal(compensated.state, 'compensated');
  assert.ok(compensated.steps.some((s) => s.stepName === 'compensating_tigerbeetle_refund'));
});

test('Binary ISO 8583 wire framing roundtrips bit-exactly and ISO 20022 pacs.008 escapes XML safely', () => {
  const frame = packIso8583Wire('0200', {
    2: '6037991000001001',
    3: '000000',
    4: '000002500000',
    11: '042918',
    41: 'PBANK001',
    49: '971',
  });
  const unpacked = unpackIso8583Wire(frame);
  assert.equal(unpacked.mti, '0200');
  assert.equal(unpacked.fields[2], '6037991000001001');
  assert.equal(unpacked.fields[4], '000002500000');
  assert.equal(unpacked.fields[49], '971');

  const xml = buildPacs008Xml({
    msgId: 'PBK-TEST-1',
    debtorName: 'Yousef <Admin> & Co',
    debtorIban: 'AF93001200004821904000000000',
    creditorName: 'Breshna "Kabul"',
    creditorIban: 'AF66001200009911002200000001',
    creditorBic: 'AIBAAFKAXXX',
    amountAfn: 50000,
    remittanceInfo: 'Payment <script>alert(1)</script>',
  });
  assert.ok(xml.includes('&lt;script&gt;alert(1)&lt;/script&gt;'));
  assert.ok(!xml.includes('<script>'));
  assert.ok(xml.includes('Ccy="AFN">50000.00</IntrBkSttlmAmt>'));
});

test('Multi-rail Circuit Breaker fails over after 3 consecutive failures and OpenBao KMS rotates & rewraps seamlessly', () => {
  const engine = new PBankBackOfficeEngine({ stateFilePath: null });
  const ops = makePrincipal('ops_admin');

  engine.recordRailFailureOrReset(ops, 'afpay_iso8583_primary', 'trip_failure');
  engine.recordRailFailureOrReset(ops, 'afpay_iso8583_primary', 'trip_failure');
  const third = engine.recordRailFailureOrReset(ops, 'afpay_iso8583_primary', 'trip_failure');
  assert.equal(third.rail.circuitState, 'open');
  assert.equal(third.activeRouteForGroup, 'afpay_iso8583_dr_kabul');

  // OpenBao KMS Encrypt v1 -> Rotate v2 -> Rewrap -> Decrypt exact match
  const aad = 'tazkira:user_10001';
  const secretTazkira = '1401-0822-55910';
  const ctV1 = engine.kmsEncrypt(aad, secretTazkira);
  assert.ok(ctV1.startsWith('vault:v1:'));
  assert.equal(engine.kmsDecrypt(aad, ctV1), secretTazkira);

  const rotated = engine.rotateKmsKey(ops);
  assert.equal(rotated.activeVersion, 2);

  const ctV2 = engine.kmsRewrap(aad, ctV1);
  assert.ok(ctV2.startsWith('vault:v2:'));
  assert.equal(engine.kmsDecrypt(aad, ctV2), secretTazkira);
  // Wrong AAD must fail GCM auth tag verification
  assert.throws(() => engine.kmsDecrypt('tazkira:wrong_user', ctV2));

  // Verify entire SHA-256 audit hash chain integrity
  const integrity = engine.verifyAuditChainIntegrity();
  assert.equal(integrity.valid, true);
  assert.ok(integrity.count >= 5);
});
