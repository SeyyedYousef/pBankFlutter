import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';

const ROOT_DIR = process.cwd();
const MOBILE_DIR = path.resolve(ROOT_DIR, 'pbank/mobile');
const FLUTTER_BUILD_DIR = path.join(MOBILE_DIR, 'build/web');
const PERSISTED_PREVIEW_DIR = path.resolve(ROOT_DIR, 'flutter_preview');

const PREVIEW_MAIN_JS = path.join(PERSISTED_PREVIEW_DIR, 'main.dart.js');
const PREVIEW_INDEX_HTML = path.join(PERSISTED_PREVIEW_DIR, 'index.html');

function resolveFlutterBinary() {
  const candidates = ['/tmp/flutter/bin/flutter'];
  for (const candidate of candidates) {
    if (fs.existsSync(candidate)) {
      return candidate;
    }
  }
  try {
    const found = execSync('which flutter', { encoding: 'utf8' }).trim();
    if (found) return found;
  } catch {
    // Flutter not in PATH
  }
  return null;
}

function getLatestMtimeMs(targetPath) {
  if (!fs.existsSync(targetPath)) return 0;
  const stat = fs.statSync(targetPath);
  if (!stat.isDirectory()) return stat.mtimeMs;
  let latest = stat.mtimeMs;
  for (const entry of fs.readdirSync(targetPath, { withFileTypes: true })) {
    const full = path.join(targetPath, entry.name);
    const mtime = getLatestMtimeMs(full);
    if (mtime > latest) latest = mtime;
  }
  return latest;
}

function hasValidPreviewBundle() {
  return (
    fs.existsSync(PREVIEW_MAIN_JS) &&
    fs.existsSync(PREVIEW_INDEX_HTML) &&
    fs.existsSync(path.join(PERSISTED_PREVIEW_DIR, 'flutter_bootstrap.js'))
  );
}

function sourcesNewerThanBundle() {
  if (!hasValidPreviewBundle()) return true;
  const builtTime = Math.min(
    fs.statSync(PREVIEW_MAIN_JS).mtimeMs,
    fs.statSync(PREVIEW_INDEX_HTML).mtimeMs
  );
  const watchTargets = [
    path.join(MOBILE_DIR, 'lib'),
    path.join(MOBILE_DIR, 'web'),
    path.join(MOBILE_DIR, 'assets'),
    path.join(MOBILE_DIR, 'pubspec.yaml'),
  ];
  return watchTargets.some((t) => getLatestMtimeMs(t) > builtTime);
}

function shouldIncludeInPreview(relPath) {
  const normalized = relPath.replaceAll('\\', '/');
  if (normalized === '.last_build_id') return false;
  if (normalized.endsWith('.symbols') || normalized.endsWith('.map')) return false;
  if (normalized.startsWith('canvaskit/')) {
    const base = path.basename(normalized);
    if (base.startsWith('skwasm') || base.startsWith('wimp')) return false;
  }
  return true;
}

function syncBuildToPersistedPreview() {
  fs.rmSync(PERSISTED_PREVIEW_DIR, { recursive: true, force: true });
  fs.mkdirSync(PERSISTED_PREVIEW_DIR, { recursive: true });

  function copyRecursive(srcDir, relBase = '') {
    for (const entry of fs.readdirSync(srcDir, { withFileTypes: true })) {
      const rel = relBase ? `${relBase}/${entry.name}` : entry.name;
      if (!shouldIncludeInPreview(rel)) continue;
      const srcPath = path.join(srcDir, entry.name);
      const dstPath = path.join(PERSISTED_PREVIEW_DIR, rel);
      if (entry.isDirectory()) {
        fs.mkdirSync(dstPath, { recursive: true });
        copyRecursive(srcPath, rel);
      } else {
        fs.copyFileSync(srcPath, dstPath);
      }
    }
  }

  copyRecursive(FLUTTER_BUILD_DIR);
  pruneAndStampPreviewDir();
}

function pruneAndStampPreviewDir() {
  if (!fs.existsSync(PERSISTED_PREVIEW_DIR)) return;

  function pruneRecursive(dir, relBase = '') {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const rel = relBase ? `${relBase}/${entry.name}` : entry.name;
      const fullPath = path.join(dir, entry.name);
      if (!shouldIncludeInPreview(rel)) {
        fs.rmSync(fullPath, { recursive: true, force: true });
      } else if (entry.isDirectory()) {
        pruneRecursive(fullPath, rel);
      }
    }
  }

  pruneRecursive(PERSISTED_PREVIEW_DIR);
}

pruneAndStampPreviewDir();

const flutterBin = resolveFlutterBinary();
const forceRebuild = process.argv.includes('--force');

if (forceRebuild || sourcesNewerThanBundle()) {
  if (flutterBin) {
    const sanitizedEnv = { ...process.env };
    for (const key of Object.keys(sanitizedEnv)) {
      if (
        key.startsWith('FLUTTER_') ||
        key === 'DART_OBFUSCATION' ||
        key === 'TRACK_WIDGET_CREATION' ||
        key === 'TREE_SHAKE_ICONS' ||
        key === 'PACKAGE_CONFIG' ||
        key === 'COCOAPODS_PARALLEL_CODE_SIGN'
      ) {
        delete sanitizedEnv[key];
      }
    }
    console.log(`[PBank Flutter Build] Compiling pbank/mobile using ${flutterBin}...`);
    execSync(`${flutterBin} pub get`, {
      cwd: MOBILE_DIR,
      env: sanitizedEnv,
      stdio: 'inherit',
    });
    execSync(`${flutterBin} build web --release --no-wasm-dry-run`, {
      cwd: MOBILE_DIR,
      env: sanitizedEnv,
      stdio: 'inherit',
    });
    syncBuildToPersistedPreview();
    console.log('[PBank Flutter Build] Synced compiled Flutter bundle to /flutter_preview.');
  } else if (hasValidPreviewBundle()) {
    console.log(
      '[PBank Flutter Build] Flutter SDK not installed in this container; using persisted /flutter_preview bundle.'
    );
  } else {
    console.error(
      'ERROR: Flutter SDK not found and persisted /flutter_preview bundle is missing.'
    );
    process.exit(1);
  }
} else {
  console.log('[PBank Flutter Build] Persisted /flutter_preview bundle is up to date.');
}

execSync('node pbank/scripts/verify_monorepo.mjs', {
  cwd: ROOT_DIR,
  stdio: 'inherit',
});
