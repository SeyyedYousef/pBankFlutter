import test from 'node:test';
import assert from 'node:assert/strict';
import { PBankCoreBankingEngine } from './coreLedgerEngine.js';

test('ECDSA P-256 hardware transaction signature and ASN.1 DER verification succeed and reject tampering', () => {
  const engine = new PBankCoreBankingEngine();
  const payload = 'PBANK-V1|AF930012000048219040|0799123456|50000|1764316800|uuid-v7';
  const sigHex = engine.signCanonicalPayloadEcdsaP256(payload);

  assert.equal(engine.verifyCanonicalPayloadEcdsaP256(payload, sigHex), true);
  assert.equal(
    engine.verifyCanonicalPayloadEcdsaP256(`${payload}-TAMPERED`, sigHex),
    false
  );
  assert.equal(engine.verifyCanonicalPayloadEcdsaP256(payload, '00000000'), false);
});

test('TigerBeetle 2-Phase Commit (PENDING -> VOID_PENDING) atomically reserves and refunds AFN within 10s window', () => {
  const engine = new PBankCoreBankingEngine();
  const initialBalanceAfn = Number(engine.getAvailableBalancePuls('10001') / 100n);
  assert.equal(initialBalanceAfn, 8656);

  const tx = engine.initiateTwoPhaseTransfer({
    idempotencyKey: '01937000-0000-7000-8000-000000000001',
    debitAccountId: '10001',
    creditAccountId: '10002',
    amountAfn: 656,
    memo: 'انتقال آزمایشی دو مرحله‌ای',
  });

  assert.equal(tx.status, 'PENDING');
  assert.equal(Number(engine.getAvailableBalancePuls('10001') / 100n), 8000);

  // Idempotent retry with identical payload returns existing transfer without double-debiting
  const retryTx = engine.initiateTwoPhaseTransfer({
    idempotencyKey: '01937000-0000-7000-8000-000000000001',
    debitAccountId: '10001',
    creditAccountId: '10002',
    amountAfn: 656,
    memo: 'انتقال آزمایشی دو مرحله‌ای',
  });
  assert.equal(retryTx.transferId, tx.transferId);
  assert.equal(Number(engine.getAvailableBalancePuls('10001') / 100n), 8000);

  // Conflicting payload with same Idempotency-Key throws conflict error
  assert.throws(() => {
    engine.initiateTwoPhaseTransfer({
      idempotencyKey: '01937000-0000-7000-8000-000000000001',
      debitAccountId: '10001',
      creditAccountId: '10002',
      amountAfn: 999,
      memo: 'مبلغ تغییر یافته',
    });
  }, /IDEMPOTENCY_PAYLOAD_CONFLICT/);

  // Undo within 10-second window restores exact balance
  const voided = engine.undoTwoPhaseTransfer(tx.transferId, tx.createdAtUnixMs + 4000);
  assert.equal(voided.status, 'VOIDED');
  assert.equal(Number(engine.getAvailableBalancePuls('10001') / 100n), 8656);
});

test('8-Gate Live Mobile Security Self-Test and SHA-256 Merkle Audit Chain verify 100%', () => {
  const engine = new PBankCoreBankingEngine();
  const report = engine.runLive8GateSecuritySelfTest();

  assert.equal(report.overallStatus, 'VERIFIED_100_PERCENT');
  assert.equal(report.gates.length, 8);
  for (const gate of report.gates) {
    assert.equal(gate.verified, true, `Gate ${gate.id} must be verified`);
    assert.ok(gate.cryptoProofHex.length >= 4);
  }
  assert.equal(engine.verifyMerkleAuditChainIntegrity(), true);

  const stmt = engine.generateOfficialSignedStatement('10001');
  assert.equal(stmt.reconciliationVerdict, 'RECONCILED_100_PERCENT_ZERO_DRIFT');
  assert.equal(stmt.statementSha256Seal.length, 64);
});

test('UI Ledger Mutation Sync and 10-Second Undo keep TigerBeetle balance and SHA-256 Merkle chain 100% synchronized', () => {
  const engine = new PBankCoreBankingEngine();
  const res1 = engine.recordUiLedgerMutation({
    accountId: '10001',
    referenceId: 'PB-900100',
    direction: 'out',
    amountAfn: 500,
    feeAfn: 0,
    counterpartyName: 'احمد ولی قاسمی',
    shariaContract: 'Wakalah',
  });
  assert.equal(res1.availableBalanceAfn, 8156);

  const undoRes = engine.refundUiLedgerMutation({
    accountId: '10001',
    referenceId: 'PB-900100',
    amountAfn: 500,
    feeAfn: 0,
  });
  assert.equal(undoRes.availableBalanceAfn, 8656);

  const chain = engine.getMerkleAuditChain();
  assert.equal(chain.chainIntegrityVerified, true);
  assert.ok(chain.length >= 3);
  assert.equal(chain.entries[0].eventType, 'TRANSFER_2PC_UNDO_VOIDED');
});
