import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import express from 'express';
import type { Request, Response, NextFunction } from 'express';

const PERSISTED_PREVIEW_DIR = path.resolve(process.cwd(), 'flutter_preview');
const FLUTTER_BUILD_DIR = path.resolve(process.cwd(), 'pbank/mobile/build/web');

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

export function createFlutterMobileApp() {
  const app = express();
  app.disable('x-powered-by');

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
    });
  });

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
