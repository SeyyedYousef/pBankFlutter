import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import express from 'express';
import type { Request, Response, NextFunction } from 'express';
import {
  DEMO_ADMIN_PROFILES,
  PBankBackOfficeEngine,
  buildPacs008Xml,
  packIso8583Wire,
  unpackIso8583Wire,
  type AdminPrincipal,
  type DecisionRule,
  type KycCaseStatus,
  type SupportTicket,
} from './pbank/backoffice/engine.js';

const PERSISTED_PREVIEW_DIR = path.resolve(process.cwd(), 'flutter_preview');
const FLUTTER_BUILD_DIR = path.resolve(process.cwd(), 'pbank/mobile/build/web');
const BACKOFFICE_DIR = path.resolve(process.cwd(), 'pbank/backoffice');
const BACKOFFICE_FONTS_DIR = path.resolve(process.cwd(), 'pbank/mobile/assets/fonts');
const ALLOWED_ADMIN_FONTS = new Set([
  'Vazirmatn-Regular.ttf',
  'Vazirmatn-Medium.ttf',
  'Vazirmatn-SemiBold.ttf',
  'Vazirmatn-Bold.ttf',
  'PlusJakartaSans-Medium.ttf',
  'PlusJakartaSans-Bold.ttf',
  'JetBrainsMono-Medium.ttf',
]);

function resolveBundleDir(): string {
  if (fs.existsSync(path.join(PERSISTED_PREVIEW_DIR, 'index.html'))) {
    return PERSISTED_PREVIEW_DIR;
  }
  return FLUTTER_BUILD_DIR;
}

const KILLER_SW_SCRIPT = `
self.addEventListener('install', function () {
  self.skipWaiting();
});
self.addEventListener('activate', function (event) {
  event.waitUntil(
    caches.keys()
      .then(function (keys) {
        return Promise.all(keys.map(function (k) { return caches.delete(k); }));
      })
      .then(function () { return self.registration.unregister(); })
      .then(function () { return self.clients.matchAll({ type: 'window' }); })
      .then(function (clients) {
        clients.forEach(function (client) {
          if (client && typeof client.navigate === 'function') {
            client.navigate(client.url);
          }
        });
      })
  );
});
`;

const MIME_BY_EXT: Record<string, string> = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.map': 'application/json; charset=utf-8',
};

const COMPRESSIBLE_EXTS = new Set([
  '.html',
  '.js',
  '.mjs',
  '.css',
  '.json',
  '.wasm',
  '.svg',
  '.ttf',
  '.otf',
]);

const STATIC_ASSET_EXTS = new Set(Object.keys(MIME_BY_EXT));

function sendFileWithCompression(
  req: Request,
  res: Response,
  absPath: string,
  noCache: boolean
): void {
  const ext = path.extname(absPath).toLowerCase();
  const contentType = MIME_BY_EXT[ext] ?? 'application/octet-stream';
  res.setHeader('Content-Type', contentType);
  res.setHeader(
    'Cache-Control',
    noCache ? 'no-store, no-cache, must-revalidate' : 'public, max-age=3600'
  );

  const acceptEncoding = String(req.headers['accept-encoding'] ?? '');
  if (COMPRESSIBLE_EXTS.has(ext) && acceptEncoding.includes('gzip')) {
    res.setHeader('Content-Encoding', 'gzip');
    res.setHeader('Vary', 'Accept-Encoding');
    const stream = fs.createReadStream(absPath).pipe(zlib.createGzip({ level: 6 }));
    stream.on('error', () => {
      if (!res.headersSent) res.status(500).end();
    });
    stream.pipe(res);
    return;
  }

  res.sendFile(absPath);
}

export type SafeFileResolution =
  | { status: 'ok'; filePath: string; relPath: string }
  | { status: 'not_found'; relPath: string }
  | { status: 'forbidden' }
  | { status: 'bad_request' };

/**
 * Safely resolves a request path strictly inside `bundleDir`.
 * Defends against:
 * - Sibling-directory prefix bypass (`/flutter_preview_secret` matching `/flutter_preview`)
 * - Symlink escape outside `bundleDir` via `fs.realpathSync`
 * - Null-byte injection (`\0`)
 * - Malformed percent-encoding (`URIError` DoS)
 */
export function resolveSafeBundleFile(
  bundleDir: string,
  rawReqPath: string
): SafeFileResolution {
  if (rawReqPath.includes('\0')) {
    return { status: 'bad_request' };
  }

  let decodedPath: string;
  try {
    decodedPath = decodeURIComponent(rawReqPath);
  } catch {
    return { status: 'bad_request' };
  }

  if (decodedPath.includes('\0') || decodedPath.includes('\\')) {
    return { status: 'bad_request' };
  }

  const realBundleDir = fs.existsSync(bundleDir)
    ? fs.realpathSync(bundleDir)
    : path.resolve(bundleDir);
  const bundlePrefix = realBundleDir.endsWith(path.sep)
    ? realBundleDir
    : `${realBundleDir}${path.sep}`;

  const relPath = decodedPath === '/' ? 'index.html' : decodedPath.replace(/^\/+/, '');
  const candidatePath = path.resolve(realBundleDir, relPath);

  if (candidatePath !== realBundleDir && !candidatePath.startsWith(bundlePrefix)) {
    return { status: 'forbidden' };
  }

  if (!fs.existsSync(candidatePath)) {
    return { status: 'not_found', relPath };
  }

  let realCandidate: string;
  try {
    realCandidate = fs.realpathSync(candidatePath);
  } catch {
    return { status: 'forbidden' };
  }

  if (realCandidate !== realBundleDir && !realCandidate.startsWith(bundlePrefix)) {
    return { status: 'forbidden' };
  }

  if (!fs.statSync(realCandidate).isFile()) {
    return { status: 'not_found', relPath };
  }

  return { status: 'ok', filePath: realCandidate, relPath };
}

function classifyAdminErrorStatus(message: string): number {
  if (
    message.includes('مجوز') ||
    message.includes('فقط افسر') ||
    message.includes('فقط مدیر') ||
    message.includes('اصل کنترل دوگانه')
  ) {
    return 403;
  }
  if (message.includes('توکن') || message.includes('MFA') || message.includes('امضای')) {
    return 401;
  }
  return 400;
}

export function createFlutterMobileApp() {
  const app = express();
  app.disable('x-powered-by');

  const backOfficeEngine = new PBankBackOfficeEngine({
    stateFilePath:
      process.env.PBANK_BACKOFFICE_STATE_PATH === 'memory'
        ? null
        : process.env.PBANK_BACKOFFICE_STATE_PATH ||
          path.join(os.tmpdir(), 'pbank_backoffice_runtime_state.json'),
  });

  app.use((_req: Request, res: Response, next: NextFunction) => {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('Referrer-Policy', 'no-referrer');
    res.setHeader('Cross-Origin-Opener-Policy', 'same-origin');
    res.setHeader(
      'Permissions-Policy',
      'camera=(self), microphone=(), geolocation=(), payment=(), usb=()'
    );
    res.setHeader('X-PBank-Runtime', 'flutter-mobile');
    next();
  });

  // Self-destruct any previously installed VitePWA or legacy Flutter service workers
  app.get(
    [
      '/sw.js',
      '/dev-sw.js',
      '/registerSW.js',
      '/flutter_service_worker.js',
      '/workbox-:hash.js',
    ],
    (_req: Request, res: Response) => {
      res.setHeader('Content-Type', 'application/javascript; charset=utf-8');
      res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
      res.setHeader('Service-Worker-Allowed', '/');
      res.status(200).send(KILLER_SW_SCRIPT);
    }
  );

  app.get('/healthz', (_req: Request, res: Response) => {
    const bundleDir = resolveBundleDir();
    const bundleReady = fs.existsSync(path.join(bundleDir, 'index.html'));
    res.status(200).json({
      service: 'pbank-flutter-mobile',
      status: bundleReady ? 'ok' : 'building',
      engine: 'flutter',
      bundleDir: path.basename(bundleDir),
      backofficeConsole: '/admin',
    });
  });

  // Back-Office Operations Console static UI & local fonts
  app.get(['/admin', '/admin/'], (req: Request, res: Response) => {
    const indexFile = path.join(BACKOFFICE_DIR, 'index.html');
    if (!fs.existsSync(indexFile)) {
      res.status(404).type('text/plain').send('Back-Office console not found');
      return;
    }
    sendFileWithCompression(req, res, indexFile, true);
  });

  app.get('/admin/app.js', (req: Request, res: Response) => {
    const appJs = path.join(BACKOFFICE_DIR, 'app.js');
    if (!fs.existsSync(appJs)) {
      res.status(404).type('text/plain').send('Back-Office script not found');
      return;
    }
    sendFileWithCompression(req, res, appJs, true);
  });

  app.get('/admin/fonts/:file', (req: Request, res: Response) => {
    const file = String(req.params.file || '');
    if (!ALLOWED_ADMIN_FONTS.has(file)) {
      res.status(404).type('text/plain').send('Font not found');
      return;
    }
    const fontPath = path.join(BACKOFFICE_FONTS_DIR, file);
    if (!fs.existsSync(fontPath)) {
      res.status(404).type('text/plain').send('Font missing');
      return;
    }
    sendFileWithCompression(req, res, fontPath, false);
  });

  // Back-Office Authenticated API Router
  const adminRouter = express.Router();
  adminRouter.use(express.json({ limit: '256kb' }));

  const requireAdminPrincipal = (req: Request, res: Response): AdminPrincipal | null => {
    const token = String(req.header('x-pbank-admin-token') || '');
    if (!token) {
      res.status(401).json({ error: 'توکن احراز هویت مدیریت (X-PBank-Admin-Token) ارسال نشده است' });
      return null;
    }
    try {
      return backOfficeEngine.verifyAdminToken(token);
    } catch (err) {
      res.status(401).json({ error: err instanceof Error ? err.message : 'توکن نامعتبر است' });
      return null;
    }
  };

  adminRouter.post('/session', (req: Request, res: Response) => {
    const profileKey = String(req.body?.profileKey || 'super_admin');
    const baseProfile = DEMO_ADMIN_PROFILES[profileKey];
    if (!baseProfile) {
      res.status(400).json({ error: 'پروفایل اپراتور انتخاب‌شده معتبر نیست' });
      return;
    }
    const mfaVerified =
      typeof req.body?.mfaVerified === 'boolean' ? req.body.mfaVerified : baseProfile.mfaVerified;
    const principal: AdminPrincipal = {
      ...baseProfile,
      mfaVerified,
      expUnix: Math.floor(Date.now() / 1000) + 3600,
    };
    const token = backOfficeEngine.issueAdminToken(principal);
    res.status(200).json({ token, principal });
  });

  adminRouter.get('/overview', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    res.status(200).json(backOfficeEngine.getOverview());
  });

  adminRouter.post('/aml/screen', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const fullName = String(req.body?.fullName || '').trim();
      if (fullName.length < 2 || fullName.length > 120) {
        res.status(400).json({ error: 'نام کامل مشتری باید بین ۲ تا ۱۲۰ کاراکتر باشد' });
        return;
      }
      const documentId =
        typeof req.body?.documentId === 'string' ? req.body.documentId.trim() : undefined;
      const requestedTier = Number(req.body?.requestedTier || 2);
      const result = backOfficeEngine.runWatchmanAndCreateCase(
        principal,
        fullName,
        documentId,
        requestedTier
      );
      res.status(200).json(result);
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'خطا در غربالگری Watchman';
      res.status(classifyAdminErrorStatus(msg)).json({ error: msg });
    }
  });

  adminRouter.post('/kyc/cases/:caseId/decision', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const caseId = String(req.params.caseId || '');
      const targetStatus = String(req.body?.targetStatus || '') as KycCaseStatus;
      if (!['approved', 'rejected', 'escalated_to_mlro', 'pending_manual_review'].includes(targetStatus)) {
        res.status(400).json({ error: 'وضعیت مقصد پرونده KYC معتبر نیست' });
        return;
      }
      const note = String(req.body?.note || '');
      const updatedCase = backOfficeEngine.decideKycCase(principal, caseId, targetStatus, note);
      res.status(200).json({ case: updatedCase });
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'خطا در تصمیم‌گیری پرونده KYC';
      res.status(classifyAdminErrorStatus(msg)).json({ error: msg });
    }
  });

  adminRouter.post('/accounts/:tbAccountId/freeze', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const tbAccountId = String(req.params.tbAccountId || '');
      const freeze = Boolean(req.body?.freeze);
      const reason = String(req.body?.reason || '');
      const account = backOfficeEngine.setAccountFreeze(principal, tbAccountId, freeze, reason);
      res.status(200).json({ account });
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'خطا در تغییر وضعیت مسدودی حساب';
      res.status(classifyAdminErrorStatus(msg)).json({ error: msg });
    }
  });

  adminRouter.post('/rules/decision-table', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const rules = req.body?.rules as DecisionRule[];
      const reason = String(req.body?.reason || '');
      const decisionTable = backOfficeEngine.hotReloadDecisionTable(principal, rules, reason);
      res.status(200).json({ decisionTable });
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'خطا در انتشار جدول قوانین';
      res.status(classifyAdminErrorStatus(msg)).json({ error: msg });
    }
  });

  adminRouter.post('/rules/evaluate', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    const channel = String(req.body?.channel || 'p2p') as DecisionRule['channel'];
    const kycTier = Number(req.body?.kycTier || 1);
    const isPremium = Boolean(req.body?.isPremium);
    const amountAfn = Number(req.body?.amountAfn || 0);
    if (!Number.isFinite(amountAfn) || amountAfn <= 0) {
      res.status(400).json({ error: 'مبلغ تراکنش باید عدد مثبت باشد' });
      return;
    }
    const result = backOfficeEngine.evaluateDecisionRule({
      channel,
      kycTier,
      isPremium,
      amountAfn,
    });
    res.status(200).json(result);
  });

  adminRouter.post('/sagas/:sagaId/compensate', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const sagaId = String(req.params.sagaId || '');
      const failureReason = String(req.body?.failureReason || 'rail_timeout');
      const saga = backOfficeEngine.compensateSaga(principal, sagaId, failureReason);
      res.status(200).json({ saga });
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'خطا در اجرای بازگشت جبرانی Saga';
      res.status(classifyAdminErrorStatus(msg)).json({ error: msg });
    }
  });

  adminRouter.post('/rails/:railId/event', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const railId = String(req.params.railId || '');
      const mode = req.body?.mode === 'recover' ? 'recover' : 'trip_failure';
      const result = backOfficeEngine.recordRailFailureOrReset(principal, railId, mode);
      res.status(200).json(result);
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'خطا در کنترل مدار ریل';
      res.status(classifyAdminErrorStatus(msg)).json({ error: msg });
    }
  });

  adminRouter.post('/rails/iso8583/pack', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const amountAfn = Math.max(1, Math.floor(Number(req.body?.amountAfn || 25000)));
      const minorStr = String(amountAfn * 100).padStart(12, '0');
      const stan = String(Math.floor(Date.now() / 1000) % 999999).padStart(6, '0');
      const frame = packIso8583Wire('0200', {
        2: '6037991000001001',
        3: '000000',
        4: minorStr,
        11: stan,
        41: 'PBANK001',
        49: '971',
      });
      const unpacked = unpackIso8583Wire(frame);
      res.status(200).json({
        byteLength: frame.length,
        wireHex: frame.toString('hex').toUpperCase(),
        unpacked,
      });
    } catch (err) {
      res.status(400).json({ error: err instanceof Error ? err.message : 'خطا در بسته‌بندی ISO 8583' });
    }
  });

  adminRouter.post('/rails/iso20022/pacs008', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    const amountAfn = Math.max(1, Math.floor(Number(req.body?.amountAfn || 25000)));
    const creditorName = String(req.body?.creditorName || 'شرکت برشنا کابل').slice(0, 120);
    const creditorBic = String(req.body?.creditorBic || 'AIBAAFKAXXX')
      .toUpperCase()
      .replace(/[^A-Z0-9]/g, '')
      .slice(0, 11) || 'AIBAAFKAXXX';
    const xml = buildPacs008Xml({
      msgId: `PBK-${Date.now()}`,
      debtorName: 'Yousef Motamedi',
      debtorIban: 'AF93001200004821904000000000',
      creditorName,
      creditorIban: 'AF66001200009911002200000001',
      creditorBic,
      amountAfn,
      remittanceInfo: 'DAB RTGS Interbank Settlement via PBank',
    });
    res.status(200).json({ xml });
  });

  adminRouter.post('/kms/demo', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const op = String(req.body?.op || 'encrypt');
      const aad = String(req.body?.aad || 'tazkira:user_demo');
      if (op === 'rotate') {
        const rotated = backOfficeEngine.rotateKmsKey(principal);
        res.status(200).json(rotated);
        return;
      }
      if (op === 'rewrap') {
        const oldCt = String(req.body?.ciphertext || '');
        const newCt = backOfficeEngine.kmsRewrap(aad, oldCt);
        const decryptedCheck = backOfficeEngine.kmsDecrypt(aad, newCt);
        res.status(200).json({ ciphertext: newCt, decryptedCheck });
        return;
      }
      const plaintext = String(req.body?.plaintext || '1401-0822-55910');
      const ciphertext = backOfficeEngine.kmsEncrypt(aad, plaintext);
      const decryptedCheck = backOfficeEngine.kmsDecrypt(aad, ciphertext);
      res.status(200).json({ ciphertext, decryptedCheck });
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'خطا در عملیات KMS';
      res.status(classifyAdminErrorStatus(msg)).json({ error: msg });
    }
  });

  adminRouter.post('/support/tickets/:ticketId/reply', (req: Request, res: Response) => {
    const principal = requireAdminPrincipal(req, res);
    if (!principal) return;
    try {
      const ticketId = String(req.params.ticketId || '');
      const body = String(req.body?.body || '');
      const status = String(req.body?.status || 'resolved') as SupportTicket['status'];
      if (!['open', 'assigned_to_agent', 'resolved', 'closed'].includes(status)) {
        res.status(400).json({ error: 'وضعیت تکت پشتیبانی معتبر نیست' });
        return;
      }
      const ticket = backOfficeEngine.replySupportTicket(principal, ticketId, body, status);
      res.status(200).json({ ticket });
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'خطا در ثبت پاسخ پشتیبانی';
      res.status(classifyAdminErrorStatus(msg)).json({ error: msg });
    }
  });

  app.use('/api/admin', adminRouter);

  app.use((req: Request, res: Response, next: NextFunction) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      next();
      return;
    }

    const bundleDir = resolveBundleDir();
    const resolved = resolveSafeBundleFile(bundleDir, req.path);

    if (resolved.status === 'bad_request') {
      res.status(400).type('text/plain').send('Malformed request path');
      return;
    }
    if (resolved.status === 'forbidden') {
      res.status(403).end();
      return;
    }

    if (resolved.status === 'ok') {
      const ext = path.extname(resolved.relPath).toLowerCase();
      const noCache =
        resolved.relPath === 'index.html' ||
        resolved.relPath === 'flutter_bootstrap.js' ||
        resolved.relPath === 'main.dart.js' ||
        resolved.relPath === 'version.json' ||
        ext === '.js' ||
        ext === '.mjs' ||
        ext === '.html' ||
        ext === '.json' ||
        ext === '.wasm';
      sendFileWithCompression(req, res, resolved.filePath, noCache);
      return;
    }

    // Do not serve HTML fallback for missing static assets
    const ext = path.extname(resolved.relPath).toLowerCase();
    if (STATIC_ASSET_EXTS.has(ext) && ext !== '.html') {
      res.status(404).type('text/plain').send('Asset not found');
      return;
    }

    next();
  });

  app.get('*', (req: Request, res: Response) => {
    const bundleDir = resolveBundleDir();
    const indexPath = path.join(bundleDir, 'index.html');
    if (!fs.existsSync(indexPath)) {
      res
        .status(200)
        .type('text/html; charset=utf-8')
        .send(
          '<!doctype html><html lang="fa-AF" dir="rtl"><head><meta charset="utf-8"><title>PBank</title></head><body style="margin:0;background:#0B0D0C;color:#A8E66B;display:flex;align-items:center;justify-content:center;height:100vh;font-family:system-ui">در حال آماده‌سازی نسخه موبایل پی‌بانک...</body></html>'
        );
      return;
    }
    sendFileWithCompression(req, res, indexPath, true);
  });

  return app;
}

function startFlutterMobileHost(): void {
  const app = createFlutterMobileApp();
  const port = Number(process.env.PORT || 3000);
  app.listen(port, '0.0.0.0', () => {
    const bundleDir = resolveBundleDir();
    console.log(
      `[PBank Flutter Mobile] Serving compiled Flutter app from ${bundleDir} on http://0.0.0.0:${port}`
    );
  });
}

if (process.env.PBANK_SERVER_NO_LISTEN !== '1') {
  startFlutterMobileHost();
}
