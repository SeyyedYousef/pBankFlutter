import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

export type PBankRole =
  | 'compliance_officer'
  | 'ops_admin'
  | 'support_agent'
  | 'super_admin';

export interface AdminPrincipal {
  adminId: string;
  email: string;
  displayNameDari: string;
  role: PBankRole;
  mfaVerified: boolean;
  expUnix: number;
}

export interface WatchlistEntity {
  entityId: string;
  canonicalName: string;
  aliases: string[];
  documentIds: string[];
  source: string;
  isPep: boolean;
}

export interface SanctionsHit {
  entityId: string;
  matchedName: string;
  source: string;
  isPep: boolean;
  score: number;
  matchedByDocumentId: boolean;
}

export interface SanctionsScreeningResult {
  normalizedQuery: string;
  disposition: 'clear' | 'escalate_to_manual_review' | 'block_and_file_str';
  topScore: number;
  hits: SanctionsHit[];
  screenedAt: string;
}

export type KycCaseStatus =
  | 'auto_approved'
  | 'pending_manual_review'
  | 'escalated_to_mlro'
  | 'approved'
  | 'rejected';

export interface KycReviewCase {
  caseId: string;
  userId: string;
  customerName: string;
  documentRefMasked: string;
  requestedTier: number;
  sanctionsScore: number;
  status: KycCaseStatus;
  makerAdminId: string | null;
  checkerAdminId: string | null;
  slaDueAt: string;
  createdAt: string;
  updatedAt: string;
  history: Array<{
    fromStatus: KycCaseStatus;
    toStatus: KycCaseStatus;
    actorEmail: string;
    note: string;
    timestamp: string;
  }>;
}

export interface ManagedAccount {
  tbAccountId: string;
  userId: string;
  fullNameDari: string;
  pbankAlias: string;
  afghanIban: string;
  kycTier: number;
  isPremium: boolean;
  isFrozen: boolean;
  balanceAfn: number;
  freezeReason: string | null;
}

export interface DecisionRule {
  ruleId: string;
  channel: 'p2p' | 'breshna' | 'topup' | 'afpay_card' | 'rtgs';
  minKycTier: number;
  isPremiumOnly: boolean;
  minAmountAfn: number;
  maxAmountAfn: number;
  flatFeeAfn: number;
  bpsFee: number;
  cashbackBps: number;
  allow: boolean;
  reason: string;
}

export interface DecisionTableState {
  version: number;
  updatedBy: string;
  updatedAt: string;
  checksumSha256: string;
  rules: DecisionRule[];
}

export interface DurableSaga {
  sagaId: string;
  kind: 'p2p_transfer' | 'breshna_bill' | 'mobile_topup' | 'interbank_rtgs';
  idempotencyKey: string;
  ownerAccountId: string;
  amountAfn: number;
  railName: string;
  state:
    | 'started'
    | 'ledger_debit_reserved'
    | 'external_rail_dispatched'
    | 'settled'
    | 'compensating'
    | 'compensated';
  updatedAt: string;
  steps: Array<{
    stepIndex: number;
    stepName: string;
    status: string;
    timestamp: string;
  }>;
}

export interface PaymentRailHealth {
  railId: string;
  group: 'afpay_card' | 'dab_interbank' | 'breshna_utility' | 'afghan_mno';
  priority: number;
  ewmaLatencyMs: number;
  totalRequests: number;
  failedRequests: number;
  consecutiveFailures: number;
  circuitState: 'closed' | 'open' | 'half_open';
  openedAtUnix: number | null;
}

export interface SupportTicket {
  ticketId: string;
  userId: string;
  customerName: string;
  category: string;
  subject: string;
  status: 'open' | 'assigned_to_agent' | 'resolved' | 'closed';
  updatedAt: string;
  messages: Array<{
    senderIsStaff: boolean;
    senderLabel: string;
    body: string;
    sentAt: string;
  }>;
}

export interface AuditChainEntry {
  auditId: string;
  adminId: string;
  adminEmail: string;
  adminRole: PBankRole;
  action: string;
  targetResource: string;
  reason: string;
  prevHash: string;
  entryHash: string;
  recordedAt: string;
}

interface PersistedBackOfficeState {
  kycCases: KycReviewCase[];
  accounts: ManagedAccount[];
  decisionTable: DecisionTableState;
  sagas: DurableSaga[];
  rails: PaymentRailHealth[];
  tickets: SupportTicket[];
  auditChain: AuditChainEntry[];
  kmsActiveVersion: number;
}

export const ROLE_PERMISSIONS = {
  canReviewKyc: (r: PBankRole) => r === 'compliance_officer' || r === 'super_admin',
  canFreezeAccount: (r: PBankRole) =>
    r === 'compliance_officer' || r === 'ops_admin' || r === 'super_admin',
  canEditRules: (r: PBankRole) => r === 'ops_admin' || r === 'super_admin',
  canManageSupport: (r: PBankRole) =>
    r === 'support_agent' || r === 'ops_admin' || r === 'super_admin',
  canOperateInfra: (r: PBankRole) => r === 'ops_admin' || r === 'super_admin',
  canViewOps: (_r: PBankRole) => true,
};

export const DEMO_ADMIN_PROFILES: Record<string, Omit<AdminPrincipal, 'expUnix'>> = {
  compliance_1: {
    adminId: '01960000-0001-7000-8000-000000000001',
    email: 'mlro.maker@pbank.af',
    displayNameDari: 'فرهاد ناصری — افسر اول تطبیق',
    role: 'compliance_officer',
    mfaVerified: true,
  },
  compliance_2: {
    adminId: '01960000-0002-7000-8000-000000000002',
    email: 'mlro.checker@pbank.af',
    displayNameDari: 'مریم عظیمی — افسر دوم MLRO',
    role: 'compliance_officer',
    mfaVerified: true,
  },
  ops_admin: {
    adminId: '01960000-0003-7000-8000-000000000003',
    email: 'ops.lead@pbank.af',
    displayNameDari: 'احمد ضیا کریمی — مدیر عملیات',
    role: 'ops_admin',
    mfaVerified: true,
  },
  support_agent: {
    adminId: '01960000-0004-7000-8000-000000000004',
    email: 'support.desk@pbank.af',
    displayNameDari: 'سارا رحیمی — کارشناس پشتیبانی',
    role: 'support_agent',
    mfaVerified: true,
  },
  super_admin: {
    adminId: '01960000-0005-7000-8000-000000000005',
    email: 'chief.risk@pbank.af',
    displayNameDari: 'یوسف معتمدی — مدیر ارشد بانک',
    role: 'super_admin',
    mfaVerified: true,
  },
};

const BASELINE_WATCHLIST: WatchlistEntity[] = [
  {
    entityId: 'UN-1988-001',
    canonicalName: 'Sirajuddin Haqqani',
    aliases: ['سراج الدین حقانی', 'Haqqani Sirajuddin', 'Siraj Haqani'],
    documentIds: ['UN-SANCTION-1988-001'],
    source: 'UN 1988 Consolidated',
    isPep: true,
  },
  {
    entityId: 'OFAC-SDN-7741',
    canonicalName: 'Haji Khairullah Haji Sattar',
    aliases: ['حاجی خیرالله حاجی ستار', 'Khairullah Sattar Money Exchange'],
    documentIds: ['OFAC-7741'],
    source: 'OFAC SDN',
    isPep: false,
  },
  {
    entityId: 'FINTRACA-PEP-204',
    canonicalName: 'Mohammad Zahir Karimi',
    aliases: ['محمد ظاهر کریمی', 'Muhammad Zahir Karimi'],
    documentIds: ['1395-0102-99104'],
    source: 'FinTRACA Domestic PEP',
    isPep: true,
  },
];

export function normalizeMultilingualName(raw: string): string {
  let out = '';
  let prevSpace = true;
  for (const ch of raw) {
    const code = ch.charCodeAt(0);
    if ((code >= 0x064b && code <= 0x065f) || code === 0x0640 || code === 0x200c) {
      continue;
    }
    let mapped = ch;
    if (ch === 'ي' || ch === 'ئ' || ch === 'ى') mapped = 'ی';
    else if (ch === 'ك') mapped = 'ک';
    else if (ch === 'أ' || ch === 'إ' || ch === 'آ') mapped = 'ا';
    else if (ch === 'ة') mapped = 'ه';
    else if (ch === 'ؤ') mapped = 'و';
    else if (/[A-Za-z0-9]/.test(ch)) mapped = ch.toLowerCase();
    else if (!/\p{L}/u.test(ch)) mapped = ' ';

    if (mapped === ' ') {
      if (!prevSpace) {
        out += ' ';
        prevSpace = true;
      }
    } else {
      out += mapped;
      prevSpace = false;
    }
  }
  return out.trim();
}

export function soundexToken(token: string): string {
  const letters = token.replace(/[^A-Za-z]/g, '').toUpperCase();
  if (!letters) return '';
  const codeOf = (c: string): string => {
    if ('BFPV'.includes(c)) return '1';
    if ('CGJKQSXZ'.includes(c)) return '2';
    if ('DT'.includes(c)) return '3';
    if (c === 'L') return '4';
    if ('MN'.includes(c)) return '5';
    if (c === 'R') return '6';
    return '';
  };
  let res = letters[0];
  let prev = codeOf(letters[0]);
  for (let i = 1; i < letters.length && res.length < 4; i++) {
    const curr = codeOf(letters[i]);
    if (curr && curr !== prev) res += curr;
    if (letters[i] !== 'H' && letters[i] !== 'W') prev = curr;
  }
  return res.padEnd(4, '0');
}

export function jaroWinklerSimilarity(a: string, b: string): number {
  if (a === b) return a.length === 0 ? 0 : 1;
  const s1 = [...a];
  const s2 = [...b];
  if (s1.length === 0 || s2.length === 0) return 0;
  const matchDist = Math.max(0, Math.floor(Math.max(s1.length, s2.length) / 2) - 1);
  const m1 = new Array<boolean>(s1.length).fill(false);
  const m2 = new Array<boolean>(s2.length).fill(false);
  let matches = 0;

  for (let i = 0; i < s1.length; i++) {
    const start = Math.max(0, i - matchDist);
    const end = Math.min(s2.length, i + matchDist + 1);
    for (let j = start; j < end; j++) {
      if (m2[j] || s1[i] !== s2[j]) continue;
      m1[i] = true;
      m2[j] = true;
      matches++;
      break;
    }
  }
  if (matches === 0) return 0;
  let transpositions = 0;
  let k = 0;
  for (let i = 0; i < s1.length; i++) {
    if (!m1[i]) continue;
    while (!m2[k]) k++;
    if (s1[i] !== s2[k]) transpositions++;
    k++;
  }
  const jaro =
    (matches / s1.length + matches / s2.length + (matches - transpositions / 2) / matches) / 3;
  let prefix = 0;
  const maxP = Math.min(4, s1.length, s2.length);
  while (prefix < maxP && s1[prefix] === s2[prefix]) prefix++;
  return Math.min(1, jaro + prefix * 0.1 * (1 - jaro));
}

export function screenWatchman(
  fullName: string,
  documentId?: string
): SanctionsScreeningResult {
  const queryNorm = normalizeMultilingualName(fullName);
  const docClean = documentId?.trim().toUpperCase() || '';
  const hits: SanctionsHit[] = [];

  const sorted = (s: string) => s.split(/\s+/).sort().join(' ');
  const phoneticScore = (a: string, b: string) => {
    const sa = new Set(a.split(/\s+/).map(soundexToken).filter(Boolean));
    const sb = new Set(b.split(/\s+/).map(soundexToken).filter(Boolean));
    if (sa.size === 0 || sb.size === 0) return 0;
    let inter = 0;
    for (const t of sa) if (sb.has(t)) inter++;
    return inter / (sa.size + sb.size - inter);
  };
  const composite = (a: string, b: string) => {
    if (!a || !b) return 0;
    const jwFull = jaroWinklerSimilarity(a, b);
    const jwSort = jaroWinklerSimilarity(sorted(a), sorted(b));
    const ph = phoneticScore(a, b);
    return ph > 0 ? Math.min(1, jwFull * 0.5 + jwSort * 0.35 + ph * 0.15) : Math.min(1, jwFull * 0.58 + jwSort * 0.42);
  };

  for (const entity of BASELINE_WATCHLIST) {
    let best = 0;
    let matchedName = entity.canonicalName;
    let docHit = false;
    if (docClean && entity.documentIds.some((d) => d.toUpperCase() === docClean)) {
      best = 1.0;
      docHit = true;
    } else {
      best = composite(queryNorm, normalizeMultilingualName(entity.canonicalName));
      for (const alias of entity.aliases) {
        const s = composite(queryNorm, normalizeMultilingualName(alias));
        if (s > best) {
          best = s;
          matchedName = alias;
        }
      }
    }
    if (best >= 0.8) {
      hits.push({
        entityId: entity.entityId,
        matchedName,
        source: entity.source,
        isPep: entity.isPep,
        score: Math.round(best * 10000) / 10000,
        matchedByDocumentId: docHit,
      });
    }
  }

  hits.sort((a, b) => b.score - a.score);
  const topScore = hits[0]?.score ?? 0;
  const disposition =
    topScore >= 0.92
      ? 'block_and_file_str'
      : topScore >= 0.8
        ? 'escalate_to_manual_review'
        : 'clear';

  return {
    normalizedQuery: queryNorm,
    disposition,
    topScore,
    hits,
    screenedAt: new Date().toISOString(),
  };
}

export function packIso8583Wire(mti: string, fields: Record<number, string>): Buffer {
  if (!/^\d{4}$/.test(mti)) throw new Error('MTI باید دقیقاً ۴ رقم باشد');
  let bitmap = 0n;
  const bodyChunks: Buffer[] = [];
  const fixedLens: Record<number, number> = {
    3: 6,
    4: 12,
    7: 10,
    11: 6,
    37: 12,
    39: 2,
    41: 8,
    49: 3,
  };
  const keys = Object.keys(fields)
    .map(Number)
    .sort((a, b) => a - b);

  for (const f of keys) {
    if (f < 2 || f > 64) throw new Error(`شماره فیلد ISO 8583 نامعتبر است: ${f}`);
    bitmap |= 1n << BigInt(64 - f);
    const val = fields[f];
    if (f === 2) {
      bodyChunks.push(Buffer.from(`${String(val.length).padStart(2, '0')}${val}`, 'ascii'));
    } else if (fixedLens[f]) {
      const padded = val.padStart(fixedLens[f], '0').slice(0, fixedLens[f]);
      bodyChunks.push(Buffer.from(padded, 'ascii'));
    } else {
      bodyChunks.push(Buffer.from(`${String(val.length).padStart(3, '0')}${val}`, 'ascii'));
    }
  }
  const bmBuf = Buffer.alloc(8);
  bmBuf.writeBigUInt64BE(bitmap, 0);
  const payload = Buffer.concat([Buffer.from(mti, 'ascii'), bmBuf, ...bodyChunks]);
  const lenBuf = Buffer.alloc(2);
  lenBuf.writeUInt16BE(payload.length, 0);
  return Buffer.concat([lenBuf, payload]);
}

export function unpackIso8583Wire(frame: Buffer): { mti: string; fields: Record<number, string> } {
  if (frame.length < 14) throw new Error('فریم باینری ISO 8583 ناقص است');
  const declaredLen = frame.readUInt16BE(0);
  if (frame.length !== 2 + declaredLen) throw new Error('طول فریم ISO 8583 با هدر مطابقت ندارد');
  const mti = frame.subarray(2, 6).toString('ascii');
  const bitmap = frame.readBigUInt64BE(6);
  const fixedLens: Record<number, number> = {
    3: 6,
    4: 12,
    7: 10,
    11: 6,
    37: 12,
    39: 2,
    41: 8,
    49: 3,
  };
  let cursor = 14;
  const fields: Record<number, string> = {};
  for (let f = 2; f <= 64; f++) {
    if ((bitmap & (1n << BigInt(64 - f))) === 0n) continue;
    if (f === 2) {
      const len = Number(frame.subarray(cursor, cursor + 2).toString('ascii'));
      cursor += 2;
      fields[f] = frame.subarray(cursor, cursor + len).toString('ascii');
      cursor += len;
    } else if (fixedLens[f]) {
      const len = fixedLens[f];
      fields[f] = frame.subarray(cursor, cursor + len).toString('ascii');
      cursor += len;
    } else {
      const len = Number(frame.subarray(cursor, cursor + 3).toString('ascii'));
      cursor += 3;
      fields[f] = frame.subarray(cursor, cursor + len).toString('ascii');
      cursor += len;
    }
  }
  return { mti, fields };
}

export function escapeXml(raw: string): string {
  return raw
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

export function buildPacs008Xml(input: {
  msgId: string;
  debtorName: string;
  debtorIban: string;
  creditorName: string;
  creditorIban: string;
  creditorBic: string;
  amountAfn: number;
  remittanceInfo: string;
}): string {
  const nowIso = new Date().toISOString().replace(/\.\d{3}Z$/, 'Z');
  const settleDate = nowIso.slice(0, 10);
  const uetr = crypto.randomUUID();
  return `<?xml version="1.0" encoding="UTF-8"?>
<Document xmlns="urn:iso:std:iso:20022:tech:xsd:pacs.008.001.10">
  <FIToFICstmrCdtTrf>
    <GrpHdr>
      <MsgId>${escapeXml(input.msgId)}</MsgId>
      <CreDtTm>${nowIso}</CreDtTm>
      <NbOfTxs>1</NbOfTxs>
      <SttlmInf><SttlmMtd>CLRG</SttlmMtd></SttlmInf>
    </GrpHdr>
    <CdtTrfTxInf>
      <PmtId><EndToEndId>E2E-${escapeXml(input.msgId)}</EndToEndId><UETR>${uetr}</UETR></PmtId>
      <IntrBkSttlmAmt Ccy="AFN">${Math.max(1, Math.floor(input.amountAfn))}.00</IntrBkSttlmAmt>
      <IntrBkSttlmDt>${settleDate}</IntrBkSttlmDt>
      <ChrgBr>SLEV</ChrgBr>
      <Dbtr><Nm>${escapeXml(input.debtorName)}</Nm></Dbtr>
      <DbtrAcct><Id><IBAN>${escapeXml(input.debtorIban)}</IBAN></Id></DbtrAcct>
      <DbtrAgt><FinInstnId><BICFI>PBKAAFKAXXX</BICFI></FinInstnId></DbtrAgt>
      <CdtrAgt><FinInstnId><BICFI>${escapeXml(input.creditorBic)}</BICFI></FinInstnId></CdtrAgt>
      <Cdtr><Nm>${escapeXml(input.creditorName)}</Nm></Cdtr>
      <CdtrAcct><Id><IBAN>${escapeXml(input.creditorIban)}</IBAN></Id></CdtrAcct>
      <RmtInf><Ustrd>${escapeXml(input.remittanceInfo)}</Ustrd></RmtInf>
    </CdtTrfTxInf>
  </FIToFICstmrCdtTrf>
</Document>`;
}

export class PBankBackOfficeEngine {
  private readonly adminSecret: Buffer;
  private readonly kmsSeed: string;
  private readonly stateFilePath: string | null;
  private readonly kmsKeys = new Map<number, Buffer>();
  private state: PersistedBackOfficeState;

  constructor(options?: { secret?: string; stateFilePath?: string | null }) {
    const envSecret = options?.secret ?? process.env.PBANK_ADMIN_API_SECRET;
    const isProd = process.env.NODE_ENV === 'production' && process.env.APP_ENV === 'production';
    if (isProd && (!envSecret || envSecret.length < 32)) {
      throw new Error('PBANK_ADMIN_API_SECRET must be >= 32 chars in production');
    }
    this.adminSecret = Buffer.from(
      envSecret && envSecret.length >= 16
        ? envSecret
        : 'pbank-kabul-dev-backoffice-admin-hmac-secret-32b',
      'utf8'
    );
    this.stateFilePath = options?.stateFilePath === undefined ? null : options.stateFilePath;
    this.state = this.loadOrSeedState();

    // Derive deterministic versioned KEKs from env seed up to active version
    this.kmsSeed =
      process.env.PBANK_OPENBAO_TRANSIT_SEED || 'pbank-kabul-dev-openbao-transit-master-seed-v1';
    for (let v = 1; v <= this.state.kmsActiveVersion; v++) {
      this.kmsKeys.set(
        v,
        crypto.createHash('sha256').update(`${this.kmsSeed}:kek:v${v}`).digest()
      );
    }
  }

  private loadOrSeedState(): PersistedBackOfficeState {
    if (this.stateFilePath && fs.existsSync(this.stateFilePath)) {
      try {
        const parsed = JSON.parse(fs.readFileSync(this.stateFilePath, 'utf8'));
        if (parsed && Array.isArray(parsed.kycCases) && Array.isArray(parsed.auditChain)) {
          return parsed as PersistedBackOfficeState;
        }
      } catch {
        // Fallback to clean seed if journal corrupted
      }
    }
    const now = new Date().toISOString();
    const sla4h = new Date(Date.now() + 4 * 3600_000).toISOString();
    const sla12h = new Date(Date.now() + 12 * 3600_000).toISOString();

    const defaultRules: DecisionRule[] = [
      {
        ruleId: 'R-P2P-PREMIUM-ZERO',
        channel: 'p2p',
        minKycTier: 1,
        isPremiumOnly: true,
        minAmountAfn: 10,
        maxAmountAfn: 500_000,
        flatFeeAfn: 0,
        bpsFee: 0,
        cashbackBps: 50,
        allow: true,
        reason: 'انتقال رایگان عضویت ویژه پی‌بانک با ۰.۵٪ پاداش',
      },
      {
        ruleId: 'R-P2P-STD-TIER1',
        channel: 'p2p',
        minKycTier: 1,
        isPremiumOnly: false,
        minAmountAfn: 10,
        maxAmountAfn: 50_000,
        flatFeeAfn: 0,
        bpsFee: 0,
        cashbackBps: 0,
        allow: true,
        reason: 'انتقال استاندارد داخلی رایگان تا ۵۰٬۰۰۰ افغانی',
      },
      {
        ruleId: 'R-P2P-STD-HIGH',
        channel: 'p2p',
        minKycTier: 2,
        isPremiumOnly: false,
        minAmountAfn: 50_001,
        maxAmountAfn: 500_000,
        flatFeeAfn: 15,
        bpsFee: 10,
        cashbackBps: 0,
        allow: true,
        reason: 'تعرفه پلکانی انتقال مبالغ بالا مطابق مقررات د افغانستان بانک',
      },
      {
        ruleId: 'R-BRESHNA-CASHBACK',
        channel: 'breshna',
        minKycTier: 1,
        isPremiumOnly: false,
        minAmountAfn: 50,
        maxAmountAfn: 250_000,
        flatFeeAfn: 0,
        bpsFee: 0,
        cashbackBps: 100,
        allow: true,
        reason: 'پرداخت بل برق برشنا بدون کمیشن با ۱٪ پاداش نقدی',
      },
      {
        ruleId: 'R-TOPUP-MNO',
        channel: 'topup',
        minKycTier: 1,
        isPremiumOnly: false,
        minAmountAfn: 20,
        maxAmountAfn: 20_000,
        flatFeeAfn: 0,
        bpsFee: 0,
        cashbackBps: 200,
        allow: true,
        reason: 'کریدیت موبایل شبکه‌های افغانستان با ۲٪ پاداش',
      },
      {
        ruleId: 'R-RTGS-CORPORATE',
        channel: 'rtgs',
        minKycTier: 3,
        isPremiumOnly: false,
        minAmountAfn: 100_000,
        maxAmountAfn: 20_000_000,
        flatFeeAfn: 150,
        bpsFee: 5,
        cashbackBps: 0,
        allow: true,
        reason: 'حواله بین‌بانکی RTGS د افغانستان بانک',
      },
    ];

    const seed: PersistedBackOfficeState = {
      kycCases: [
        {
          caseId: '01960010-0001-7000-8000-000000000101',
          userId: '0195f1b2-7b4c-7000-8000-000000000019',
          customerName: 'محمد ظاهر کریمی',
          documentRefMasked: '1395-****-99104',
          requestedTier: 3,
          sanctionsScore: 0.9412,
          status: 'escalated_to_mlro',
          makerAdminId: null,
          checkerAdminId: null,
          slaDueAt: sla4h,
          createdAt: now,
          updatedAt: now,
          history: [],
        },
        {
          caseId: '01960010-0002-7000-8000-000000000102',
          userId: '0195f1b2-7b4c-7000-8000-000000000024',
          customerName: 'احمد فرهاد نوری',
          documentRefMasked: '1401-****-44821',
          requestedTier: 2,
          sanctionsScore: 0.142,
          status: 'pending_manual_review',
          makerAdminId: null,
          checkerAdminId: null,
          slaDueAt: sla12h,
          createdAt: now,
          updatedAt: now,
          history: [],
        },
      ],
      accounts: [
        {
          tbAccountId: '10001',
          userId: '0195f1b2-7b4c-7000-8000-000000000001',
          fullNameDari: 'یوسف معتمدی',
          pbankAlias: '@yousef_af',
          afghanIban: 'AF93001200004821904000000000',
          kycTier: 2,
          isPremium: true,
          isFrozen: false,
          balanceAfn: 8656,
          freezeReason: null,
        },
        {
          tbAccountId: '10002',
          userId: '0195f1b2-7b4c-7000-8000-000000000002',
          fullNameDari: 'ضیا احمدی',
          pbankAlias: '@zia_kabul',
          afghanIban: 'AF42001200004821904000001002',
          kycTier: 2,
          isPremium: false,
          isFrozen: false,
          balanceAfn: 42500,
          freezeReason: null,
        },
        {
          tbAccountId: '10003',
          userId: '0195f1b2-7b4c-7000-8000-000000000003',
          fullNameDari: 'شرکت تجارتی هرات پلس',
          pbankAlias: '@herat_trade',
          afghanIban: 'AF88001200004821904000001003',
          kycTier: 3,
          isPremium: true,
          isFrozen: false,
          balanceAfn: 485000,
          freezeReason: null,
        },
      ],
      decisionTable: {
        version: 1,
        updatedBy: 'system-bootstrap',
        updatedAt: now,
        checksumSha256: crypto
          .createHash('sha256')
          .update(JSON.stringify(defaultRules))
          .digest('hex'),
        rules: defaultRules,
      },
      sagas: [
        {
          sagaId: '01960020-0001-7000-8000-000000000201',
          kind: 'breshna_bill',
          idempotencyKey: 'idem-breshna-kbl-8841',
          ownerAccountId: '10001',
          amountAfn: 4200,
          railName: 'breshna_kabul_direct',
          state: 'ledger_debit_reserved',
          updatedAt: now,
          steps: [
            { stepIndex: 0, stepName: 'saga_initialized', status: 'succeeded', timestamp: now },
            {
              stepIndex: 1,
              stepName: 'tigerbeetle_debit_reserved',
              status: 'succeeded',
              timestamp: now,
            },
          ],
        },
        {
          sagaId: '01960020-0002-7000-8000-000000000202',
          kind: 'interbank_rtgs',
          idempotencyKey: 'idem-rtgs-dab-9912',
          ownerAccountId: '10003',
          amountAfn: 250000,
          railName: 'dab_rtgs_iso20022',
          state: 'settled',
          updatedAt: now,
          steps: [
            { stepIndex: 0, stepName: 'saga_initialized', status: 'succeeded', timestamp: now },
            {
              stepIndex: 1,
              stepName: 'tigerbeetle_debit_reserved',
              status: 'succeeded',
              timestamp: now,
            },
            {
              stepIndex: 2,
              stepName: 'dab_rtgs_pacs008_settled',
              status: 'succeeded',
              timestamp: now,
            },
          ],
        },
      ],
      rails: [
        {
          railId: 'afpay_iso8583_primary',
          group: 'afpay_card',
          priority: 1,
          ewmaLatencyMs: 44,
          totalRequests: 1420,
          failedRequests: 3,
          consecutiveFailures: 0,
          circuitState: 'closed',
          openedAtUnix: null,
        },
        {
          railId: 'afpay_iso8583_dr_kabul',
          group: 'afpay_card',
          priority: 2,
          ewmaLatencyMs: 71,
          totalRequests: 210,
          failedRequests: 0,
          consecutiveFailures: 0,
          circuitState: 'closed',
          openedAtUnix: null,
        },
        {
          railId: 'dab_rtgs_iso20022',
          group: 'dab_interbank',
          priority: 1,
          ewmaLatencyMs: 112,
          totalRequests: 380,
          failedRequests: 1,
          consecutiveFailures: 0,
          circuitState: 'closed',
          openedAtUnix: null,
        },
        {
          railId: 'dab_ach_clearing_backup',
          group: 'dab_interbank',
          priority: 2,
          ewmaLatencyMs: 228,
          totalRequests: 95,
          failedRequests: 0,
          consecutiveFailures: 0,
          circuitState: 'closed',
          openedAtUnix: null,
        },
        {
          railId: 'breshna_kabul_direct',
          group: 'breshna_utility',
          priority: 1,
          ewmaLatencyMs: 175,
          totalRequests: 860,
          failedRequests: 4,
          consecutiveFailures: 0,
          circuitState: 'closed',
          openedAtUnix: null,
        },
        {
          railId: 'breshna_national_agg',
          group: 'breshna_utility',
          priority: 2,
          ewmaLatencyMs: 290,
          totalRequests: 120,
          failedRequests: 0,
          consecutiveFailures: 0,
          circuitState: 'closed',
          openedAtUnix: null,
        },
      ],
      tickets: [
        {
          ticketId: '01960030-0001-7000-8000-000000000301',
          userId: '0195f1b2-7b4c-7000-8000-000000000001',
          customerName: 'یوسف معتمدی',
          category: 'breshna_or_topup_issue',
          subject: 'بررسی وضعیت بل برق برشنا کابل',
          status: 'open',
          updatedAt: now,
          messages: [
            {
              senderIsStaff: false,
              senderLabel: 'یوسف معتمدی',
              body: 'مبلغ ۴٬۲۰۰ افغانی برای میتر برشنا پرداخت شد و در انتظار تأیید نهایی است.',
              sentAt: now,
            },
          ],
        },
      ],
      auditChain: [],
      kmsActiveVersion: 1,
    };

    const genesisHash = crypto
      .createHash('sha256')
      .update(`${'0'.repeat(64)}|genesis|system-bootstrap|init`)
      .digest('hex');
    seed.auditChain.push({
      auditId: '01960099-0001-7000-8000-000000000901',
      adminId: '00000000-0000-7000-8000-000000000000',
      adminEmail: 'system-bootstrap@pbank.af',
      adminRole: 'super_admin',
      action: 'bootstrap_11_layer_console',
      targetResource: 'pbank_core',
      reason: 'راه‌اندازی اولیه کنسول عملیات و زنجیره ممیزی غیرقابل‌تغییر',
      prevHash: '0'.repeat(64),
      entryHash: genesisHash,
      recordedAt: now,
    });
    return seed;
  }

  private persist(): void {
    if (!this.stateFilePath) return;
    const dir = path.dirname(this.stateFilePath);
    if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(this.stateFilePath, JSON.stringify(this.state, null, 2), 'utf8');
  }

  issueAdminToken(principal: AdminPrincipal): string {
    const payloadB64 = Buffer.from(JSON.stringify(principal), 'utf8').toString('base64url');
    const sigHex = crypto
      .createHmac('sha256', this.adminSecret)
      .update(`pbank_adm_v1.${payloadB64}`)
      .digest('hex');
    return `pbank_adm_v1.${payloadB64}.${sigHex}`;
  }

  verifyAdminToken(token: string): AdminPrincipal {
    const parts = token.trim().split('.');
    if (parts.length !== 3 || parts[0] !== 'pbank_adm_v1') {
      throw new Error('ساختار توکن مدیریت پی‌بانک معتبر نیست');
    }
    const expectedHex = crypto
      .createHmac('sha256', this.adminSecret)
      .update(`pbank_adm_v1.${parts[1]}`)
      .digest('hex');
    const a = Buffer.from(parts[2], 'hex');
    const b = Buffer.from(expectedHex, 'hex');
    if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
      throw new Error('امضای توکن مدیریت نامعتبر یا دست‌کاری شده است');
    }
    const principal = JSON.parse(
      Buffer.from(parts[1], 'base64url').toString('utf8')
    ) as AdminPrincipal;
    if (Math.floor(Date.now() / 1000) > principal.expUnix) {
      throw new Error('توکن مدیریت منقضی شده است');
    }
    if (!principal.mfaVerified) {
      throw new Error('تأیید دومرحله‌ای سخت‌افزاری (MFA) برای عملیات مدیریت الزامی است');
    }
    return principal;
  }

  private appendAudit(
    admin: AdminPrincipal,
    action: string,
    targetResource: string,
    reason: string
  ): AuditChainEntry {
    const prevHash =
      this.state.auditChain.length > 0
        ? this.state.auditChain[this.state.auditChain.length - 1].entryHash
        : '0'.repeat(64);
    const auditId = crypto.randomUUID();
    const recordedAt = new Date().toISOString();
    const material = `${prevHash}|${auditId}|${admin.adminId}|${admin.role}|${action}|${targetResource}|${reason}`;
    const entryHash = crypto.createHash('sha256').update(material).digest('hex');
    const entry: AuditChainEntry = {
      auditId,
      adminId: admin.adminId,
      adminEmail: admin.email,
      adminRole: admin.role,
      action,
      targetResource,
      reason,
      prevHash,
      entryHash,
      recordedAt,
    };
    this.state.auditChain.push(entry);
    this.persist();
    return entry;
  }

  verifyAuditChainIntegrity(): { valid: boolean; count: number; brokenIndex: number | null } {
    for (let i = 1; i < this.state.auditChain.length; i++) {
      const prev = this.state.auditChain[i - 1];
      const curr = this.state.auditChain[i];
      if (curr.prevHash !== prev.entryHash) {
        return { valid: false, count: this.state.auditChain.length, brokenIndex: i };
      }
      const recomputed = crypto
        .createHash('sha256')
        .update(
          `${curr.prevHash}|${curr.auditId}|${curr.adminId}|${curr.adminRole}|${curr.action}|${curr.targetResource}|${curr.reason}`
        )
        .digest('hex');
      if (recomputed !== curr.entryHash) {
        return { valid: false, count: this.state.auditChain.length, brokenIndex: i };
      }
    }
    return { valid: true, count: this.state.auditChain.length, brokenIndex: null };
  }

  getOverview() {
    return {
      kycCases: this.state.kycCases,
      accounts: this.state.accounts,
      decisionTable: this.state.decisionTable,
      sagas: this.state.sagas,
      rails: this.state.rails,
      tickets: this.state.tickets,
      auditChain: [...this.state.auditChain].reverse(),
      auditIntegrity: this.verifyAuditChainIntegrity(),
      kmsActiveVersion: this.state.kmsActiveVersion,
    };
  }

  runWatchmanAndCreateCase(
    admin: AdminPrincipal,
    fullName: string,
    documentId?: string,
    requestedTier = 2
  ) {
    if (!ROLE_PERMISSIONS.canReviewKyc(admin.role)) {
      throw new Error('نقش سازمانی شما مجوز غربالگری و بررسی KYC را ندارد');
    }
    const screening = screenWatchman(fullName, documentId);
    const now = new Date().toISOString();
    const status: KycCaseStatus =
      screening.disposition === 'block_and_file_str'
        ? 'escalated_to_mlro'
        : screening.disposition === 'escalate_to_manual_review' || requestedTier >= 3
          ? 'pending_manual_review'
          : 'auto_approved';
    const newCase: KycReviewCase = {
      caseId: crypto.randomUUID(),
      userId: crypto.randomUUID(),
      customerName: fullName.trim(),
      documentRefMasked: documentId?.trim() ? `${documentId.trim().slice(0, 4)}-****` : '1402-****-01',
      requestedTier: Math.min(3, Math.max(1, requestedTier)),
      sanctionsScore: screening.topScore,
      status,
      makerAdminId: null,
      checkerAdminId: null,
      slaDueAt: new Date(
        Date.now() + (status === 'escalated_to_mlro' ? 4 : 24) * 3600_000
      ).toISOString(),
      createdAt: now,
      updatedAt: now,
      history: [],
    };
    this.state.kycCases.unshift(newCase);
    this.appendAudit(admin, 'watchman_aml_screen', newCase.caseId, `score=${screening.topScore}`);
    return { screening, createdCase: newCase };
  }

  decideKycCase(
    admin: AdminPrincipal,
    caseId: string,
    targetStatus: KycCaseStatus,
    note: string
  ): KycReviewCase {
    if (!ROLE_PERMISSIONS.canReviewKyc(admin.role)) {
      throw new Error('فقط افسر تطبیق یا مدیر ارشد مجاز به تصمیم‌گیری پرونده KYC است');
    }
    const kycCase = this.state.kycCases.find((c) => c.caseId === caseId);
    if (!kycCase) throw new Error('پرونده احراز هویت یافت نشد');
    const cleanNote = note.trim() || 'بررسی کامل مدارک انجام شد';
    const now = new Date().toISOString();

    if (kycCase.status === 'escalated_to_mlro' && targetStatus === 'approved') {
      if (!kycCase.makerAdminId) {
        kycCase.makerAdminId = admin.adminId;
        kycCase.updatedAt = now;
        kycCase.history.push({
          fromStatus: kycCase.status,
          toStatus: 'escalated_to_mlro',
          actorEmail: admin.email,
          note: `تأیید مرحله اول (Maker): ${cleanNote}`,
          timestamp: now,
        });
        this.appendAudit(admin, 'kyc_mlro_maker_approve', caseId, cleanNote);
        return kycCase;
      }
      if (kycCase.makerAdminId === admin.adminId) {
        throw new Error(
          'اصل کنترل دوگانه (Maker-Checker): افسر دوم متفاوت برای تأیید نهایی MLRO الزامی است'
        );
      }
      kycCase.checkerAdminId = admin.adminId;
    }

    const prev = kycCase.status;
    kycCase.status = targetStatus;
    kycCase.updatedAt = now;
    kycCase.history.push({
      fromStatus: prev,
      toStatus: targetStatus,
      actorEmail: admin.email,
      note: cleanNote,
      timestamp: now,
    });
    this.appendAudit(admin, `kyc_case_${targetStatus}`, caseId, cleanNote);
    return kycCase;
  }

  setAccountFreeze(
    admin: AdminPrincipal,
    tbAccountId: string,
    freeze: boolean,
    reason: string
  ): ManagedAccount {
    if (!ROLE_PERMISSIONS.canFreezeAccount(admin.role)) {
      throw new Error('نقش سازمانی شما مجوز مسدودسازی یا رفع مسدودی حساب را ندارد');
    }
    const cleanReason = reason.trim();
    if (cleanReason.length < 4) {
      throw new Error('ثبت دلیل رسمی حداقل ۴ کاراکتر برای مسدودسازی یا رفع مسدودی الزامی است');
    }
    const acct = this.state.accounts.find((a) => a.tbAccountId === tbAccountId);
    if (!acct) throw new Error('حساب مشتری یافت نشد');
    acct.isFrozen = freeze;
    acct.freezeReason = freeze ? cleanReason : null;
    this.appendAudit(
      admin,
      freeze ? 'freeze_account' : 'unfreeze_account',
      tbAccountId,
      cleanReason
    );
    return acct;
  }

  hotReloadDecisionTable(
    admin: AdminPrincipal,
    rules: DecisionRule[],
    reason: string
  ): DecisionTableState {
    if (!ROLE_PERMISSIONS.canEditRules(admin.role)) {
      throw new Error('فقط مدیر عملیات یا مدیر ارشد مجاز به تغییر زنده جدول قوانین است');
    }
    if (!Array.isArray(rules) || rules.length === 0 || rules.length > 64) {
      throw new Error('جدول قوانین باید حداقل ۱ قانون معتبر داشته باشد');
    }
    for (const r of rules) {
      if (!r.ruleId || r.minAmountAfn > r.maxAmountAfn || r.bpsFee > 1000 || r.cashbackBps > 1000) {
        throw new Error(`قانون ${r.ruleId || 'نامشخص'} خارج از محدوده ایمن (حداکثر ۱۰٪) است`);
      }
    }
    const nextVersion = this.state.decisionTable.version + 1;
    const checksumSha256 = crypto
      .createHash('sha256')
      .update(JSON.stringify(rules))
      .digest('hex');
    this.state.decisionTable = {
      version: nextVersion,
      updatedBy: admin.email,
      updatedAt: new Date().toISOString(),
      checksumSha256,
      rules,
    };
    this.appendAudit(
      admin,
      'hot_reload_decision_table',
      `v${nextVersion}`,
      reason.trim() || 'به‌روزرسانی زنده تعرفه‌ها'
    );
    return this.state.decisionTable;
  }

  evaluateDecisionRule(ctx: {
    channel: DecisionRule['channel'];
    kycTier: number;
    isPremium: boolean;
    amountAfn: number;
  }) {
    for (const r of this.state.decisionTable.rules) {
      if (r.channel !== ctx.channel) continue;
      if (r.isPremiumOnly && !ctx.isPremium) continue;
      if (ctx.kycTier < r.minKycTier) continue;
      if (ctx.amountAfn < r.minAmountAfn || ctx.amountAfn > r.maxAmountAfn) continue;
      const variableFee = Math.floor((ctx.amountAfn * r.bpsFee) / 10_000);
      const feeAfn = r.flatFeeAfn + variableFee;
      const cashbackAfn = Math.floor((ctx.amountAfn * r.cashbackBps) / 10_000);
      return {
        tableVersion: this.state.decisionTable.version,
        matchedRuleId: r.ruleId,
        allowed: r.allow,
        feeAfn,
        cashbackAfn,
        reason: r.reason,
      };
    }
    return {
      tableVersion: this.state.decisionTable.version,
      matchedRuleId: 'DEFAULT-DENY',
      allowed: false,
      feeAfn: 0,
      cashbackAfn: 0,
      reason: 'مبلغ یا سطح احراز هویت خارج از سقف مجاز جدول قوانین است',
    };
  }

  compensateSaga(admin: AdminPrincipal, sagaId: string, failureReason: string): DurableSaga {
    if (!ROLE_PERMISSIONS.canOperateInfra(admin.role)) {
      throw new Error('فقط مدیر عملیات مجاز به اجرای بازگشت جبرانی Saga است');
    }
    const saga = this.state.sagas.find((s) => s.sagaId === sagaId);
    if (!saga) throw new Error('شناسه Saga یافت نشد');
    if (saga.state === 'compensated') return saga;
    const now = new Date().toISOString();
    saga.steps.push({
      stepIndex: saga.steps.length,
      stepName: `rail_failure:${failureReason.trim() || 'timeout'}`,
      status: 'failed_terminal',
      timestamp: now,
    });
    saga.steps.push({
      stepIndex: saga.steps.length,
      stepName: 'compensating_tigerbeetle_refund',
      status: 'compensated',
      timestamp: now,
    });
    saga.state = 'compensated';
    saga.updatedAt = now;
    this.appendAudit(admin, 'saga_compensating_refund', sagaId, failureReason || 'rail timeout');
    return saga;
  }

  recordRailFailureOrReset(
    admin: AdminPrincipal,
    railId: string,
    mode: 'trip_failure' | 'recover'
  ) {
    if (!ROLE_PERMISSIONS.canOperateInfra(admin.role)) {
      throw new Error('فقط مدیر عملیات مجاز به مدیریت کلید قطع مدار ریل‌ها است');
    }
    const rail = this.state.rails.find((r) => r.railId === railId);
    if (!rail) throw new Error('ریل پرداخت یافت نشد');
    const nowUnix = Math.floor(Date.now() / 1000);
    if (mode === 'trip_failure') {
      rail.totalRequests += 1;
      rail.failedRequests += 1;
      rail.consecutiveFailures += 1;
      rail.ewmaLatencyMs = Math.round(rail.ewmaLatencyMs * 0.75 + 1450 * 0.25);
      if (rail.consecutiveFailures >= 3) {
        rail.circuitState = 'open';
        rail.openedAtUnix = nowUnix;
      }
    } else {
      rail.consecutiveFailures = 0;
      rail.circuitState = 'closed';
      rail.openedAtUnix = null;
      rail.ewmaLatencyMs = Math.max(40, Math.round(rail.ewmaLatencyMs * 0.4));
    }
    const bestInGroup = this.state.rails
      .filter((r) => r.group === rail.group && r.circuitState !== 'open')
      .sort((a, b) => a.priority - b.priority)[0];
    this.appendAudit(admin, `rail_${mode}`, railId, `active=${bestInGroup?.railId ?? 'none'}`);
    return { rail, activeRouteForGroup: bestInGroup?.railId ?? null };
  }

  kmsEncrypt(aad: string, plaintext: string): string {
    const version = this.state.kmsActiveVersion;
    const kek = this.kmsKeys.get(version)!;
    const nonce = crypto.randomBytes(12);
    const dek = crypto
      .createHmac('sha256', kek)
      .update(`pbank-openbao-transit-dek:v${version}:`)
      .update(nonce)
      .digest();
    const cipher = crypto.createCipheriv('aes-256-gcm', dek, nonce);
    cipher.setAAD(Buffer.from(aad, 'utf8'));
    const encrypted = Buffer.concat([cipher.update(plaintext, 'utf8'), cipher.final()]);
    const tag = cipher.getAuthTag();
    return `vault:v${version}:${nonce.toString('base64url')}:${Buffer.concat([encrypted, tag]).toString('base64url')}`;
  }

  kmsDecrypt(aad: string, vaultToken: string): string {
    const parts = vaultToken.split(':');
    if (parts.length !== 4 || parts[0] !== 'vault' || !parts[1].startsWith('v')) {
      throw new Error('قالب متن رمزگذاری‌شده OpenBao معتبر نیست');
    }
    const version = Number(parts[1].slice(1));
    const kek = this.kmsKeys.get(version);
    if (!kek) throw new Error('نسخه کلید KMS یافت نشد');
    const nonce = Buffer.from(parts[2], 'base64url');
    const ctAndTag = Buffer.from(parts[3], 'base64url');
    const ct = ctAndTag.subarray(0, ctAndTag.length - 16);
    const tag = ctAndTag.subarray(ctAndTag.length - 16);
    const dek = crypto
      .createHmac('sha256', kek)
      .update(`pbank-openbao-transit-dek:v${version}:`)
      .update(nonce)
      .digest();
    const decipher = crypto.createDecipheriv('aes-256-gcm', dek, nonce);
    decipher.setAAD(Buffer.from(aad, 'utf8'));
    decipher.setAuthTag(tag);
    return Buffer.concat([decipher.update(ct), decipher.final()]).toString('utf8');
  }

  rotateKmsKey(admin: AdminPrincipal): { activeVersion: number } {
    if (!ROLE_PERMISSIONS.canOperateInfra(admin.role)) {
      throw new Error('فقط مدیر عملیات مجاز به چرخش کلید KMS است');
    }
    const next = this.state.kmsActiveVersion + 1;
    this.kmsKeys.set(
      next,
      crypto.createHash('sha256').update(`${this.kmsSeed}:kek:v${next}`).digest()
    );
    this.state.kmsActiveVersion = next;
    this.appendAudit(admin, 'openbao_kms_rotate', `v${next}`, 'چرخش دوره‌ای کلید ارشد Transit KMS');
    return { activeVersion: next };
  }

  kmsRewrap(aad: string, oldVaultToken: string): string {
    const plain = this.kmsDecrypt(aad, oldVaultToken);
    return this.kmsEncrypt(aad, plain);
  }

  replySupportTicket(
    admin: AdminPrincipal,
    ticketId: string,
    body: string,
    status: SupportTicket['status']
  ): SupportTicket {
    if (!ROLE_PERMISSIONS.canManageSupport(admin.role)) {
      throw new Error('نقش سازمانی شما مجوز پاسخ به تکت پشتیبانی را ندارد');
    }
    const ticket = this.state.tickets.find((t) => t.ticketId === ticketId);
    if (!ticket) throw new Error('تکت پشتیبانی یافت نشد');
    const cleanBody = body.trim();
    if (cleanBody.length < 3) throw new Error('متن پاسخ پشتیبانی بسیار کوتاه است');
    const now = new Date().toISOString();
    ticket.status = status;
    ticket.updatedAt = now;
    ticket.messages.push({
      senderIsStaff: true,
      senderLabel: admin.email,
      body: cleanBody,
      sentAt: now,
    });
    this.appendAudit(admin, 'support_ticket_reply', ticketId, `status=${status}`);
    return ticket;
  }
}
