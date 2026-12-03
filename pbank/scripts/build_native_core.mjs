#!/usr/bin/env node
/**
 * Cross-platform Rust FFI Builder for `pbank_native_core` (`cdylib` + `staticlib`).
 * Targets:
 *   --android : Compiles `aarch64-linux-android` via `cargo ndk` into `mobile/android/app/src/main/jniLibs/arm64-v8a/libpbank_native_core.so`
 *   --ios     : Compiles `aarch64-apple-ios` & `aarch64-apple-ios-sim` into `mobile/ios/Frameworks/libpbank_native_core.a`
 *   --host    : Compiles native host shared library (`.dll` / `.so` / `.dylib`) for desktop & `flutter test`
 */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PBANK_ROOT = path.resolve(__dirname, '..');
const CRATE_DIR = path.join(PBANK_ROOT, 'native_core');
const ANDROID_JNI_DIR = path.join(
  PBANK_ROOT,
  'mobile',
  'android',
  'app',
  'src',
  'main',
  'jniLibs',
  'arm64-v8a',
);
const IOS_FW_DIR = path.join(PBANK_ROOT, 'mobile', 'ios', 'Frameworks');

const mode = process.argv[2] || '--host';

function run(cmd, args, cwd = CRATE_DIR) {
  const res = spawnSync(cmd, args, { cwd, stdio: 'inherit', shell: process.platform === 'win32' });
  if (res.status !== 0) {
    process.exit(res.status ?? 1);
  }
}

if (mode === '--android') {
  fs.mkdirSync(ANDROID_JNI_DIR, { recursive: true });
  run('cargo', [
    'ndk',
    '-t',
    'arm64-v8a',
    '-o',
    path.join(PBANK_ROOT, 'mobile', 'android', 'app', 'src', 'main', 'jniLibs'),
    'build',
    '--release',
  ]);
  console.log(`Built Android NDK arm64-v8a FFI binary into ${ANDROID_JNI_DIR}`);
} else if (mode === '--ios') {
  fs.mkdirSync(IOS_FW_DIR, { recursive: true });
  run('cargo', ['build', '--release', '--target', 'aarch64-apple-ios']);
  fs.copyFileSync(
    path.join(CRATE_DIR, 'target', 'aarch64-apple-ios', 'release', 'libpbank_native_core.a'),
    path.join(IOS_FW_DIR, 'libpbank_native_core.a'),
  );
  console.log(`Built iOS ARM64 static library into ${IOS_FW_DIR}`);
} else {
  run('cargo', ['build', '--release']);
  console.log('Built host release library for pbank_native_core.');
}
