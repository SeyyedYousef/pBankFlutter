import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(process.cwd(), 'pbank');

const REQUIRED_FILES = [
  '.env.example',
  'proto/buf.yaml',
  'proto/buf.gen.yaml',
  'proto/pbank/v1/pbank.proto',
  'proto/pbank/v1/health.proto',
  'native_core/Cargo.toml',
  'native_core/include/pbank_native_core.h',
  'native_core/src/lib.rs',
  'native_core/src/forensics.rs',
  'native_core/src/crypto.rs',
  'native_core/src/rasp.rs',
  'native_core/tests/ffi_contract_test.rs',
  'backend/Cargo.toml',
  'backend/migrations/0001_pbank_core_schema.sql',
  'backend/migrations/0002_idempotency_and_fintraca.sql',
  'backend/migrations/0003_audit_hash_chain_and_partition_cron.sql',
  'backend/src/lib.rs',
  'backend/src/main.rs',
  'backend/src/platform/mod.rs',
  'backend/src/platform/tigerbeetle.rs',
  'backend/src/platform/postgres.rs',
  'backend/src/platform/valkey.rs',
  'backend/src/platform/nats_outbox.rs',
  'backend/src/platform/auth_middleware.rs',
  'backend/src/platform/device_crypto.rs',
  'backend/src/platform/minio_storage.rs',
  'backend/src/platform/telemetry.rs',
  'backend/src/modules/mod.rs',
  'backend/src/modules/auth/mod.rs',
  'backend/src/modules/auth/domain.rs',
  'backend/src/modules/auth/application.rs',
  'backend/src/modules/ledger/mod.rs',
  'backend/src/modules/ledger/domain.rs',
  'backend/src/modules/ledger/reconciliation.rs',
  'backend/src/modules/ledger/application.rs',
  'backend/src/modules/transfer/mod.rs',
  'backend/src/modules/transfer/domain.rs',
  'backend/src/modules/transfer/application.rs',
  'backend/src/modules/utilities/mod.rs',
  'backend/src/modules/utilities/domain.rs',
  'backend/src/modules/utilities/application.rs',
  'backend/src/modules/kyc/mod.rs',
  'backend/src/modules/kyc/domain.rs',
  'backend/src/modules/kyc/application.rs',
  'backend/src/modules/rewards/mod.rs',
  'backend/src/modules/rewards/domain.rs',
  'backend/src/modules/rewards/application.rs',
  'backend/src/modules/premium/mod.rs',
  'backend/src/modules/premium/domain.rs',
  'backend/src/modules/premium/application.rs',
  'backend/src/modules/cards/mod.rs',
  'backend/src/modules/cards/domain.rs',
  'backend/src/modules/cards/application.rs',
  'backend/tests/ledger_2pc_integration_test.rs',
  'mobile/pubspec.yaml',
  'mobile/assets/fonts/Vazirmatn-Regular.ttf',
  'mobile/assets/fonts/Vazirmatn-Medium.ttf',
  'mobile/assets/fonts/Vazirmatn-SemiBold.ttf',
  'mobile/assets/fonts/Vazirmatn-Bold.ttf',
  'mobile/assets/fonts/PlusJakartaSans-Medium.ttf',
  'mobile/assets/fonts/PlusJakartaSans-Bold.ttf',
  'mobile/assets/fonts/JetBrainsMono-Medium.ttf',
  'mobile/lib/features/home/presentation/history_screen.dart',
  'mobile/lib/features/services/presentation/afghan_daily_tools_screen.dart',
  'scripts/build_native_core.mjs',
  'mobile/analysis_options.yaml',
  'mobile/android/settings.gradle.kts',
  'mobile/android/gradle.properties',
  'mobile/android/app/build.gradle.kts',
  'mobile/android/app/proguard-rules.pro',
  'mobile/android/app/src/main/AndroidManifest.xml',
  'mobile/android/app/src/main/res/xml/network_security_config.xml',
  'mobile/android/app/src/main/res/values/styles.xml',
  'mobile/android/app/src/main/res/values-night/styles.xml',
  'mobile/android/app/src/main/res/drawable/launch_background.xml',
  'mobile/android/app/src/main/kotlin/af/pbank/app/MainActivity.kt',
  'mobile/ios/Podfile',
  'mobile/ios/Runner/AppDelegate.swift',
  'mobile/ios/Runner/Runner-Bridging-Header.h',
  'mobile/ios/Runner/Runner.entitlements',
  'mobile/ios/Runner/Info.plist',
  'mobile/ios/Runner/PrivacyInfo.xcprivacy',
  'mobile/ios/Runner/Base.lproj/LaunchScreen.storyboard',
  'mobile/lib/main.dart',
  'mobile/lib/app/theme/pbank_theme.dart',
  'mobile/lib/app/router/app_shell.dart',
  'mobile/lib/entities/banking_models.dart',
  'mobile/lib/shared/accessibility/pbank_semantics.dart',
  'mobile/lib/shared/formatters/afghan_dari_formatters.dart',
  'mobile/lib/shared/security/native_security_bridge.dart',
  'mobile/lib/shared/security/secure_screen_guard.dart',
  'mobile/lib/shared/security/certificate_pinning_interceptor.dart',
  'mobile/lib/shared/security/biometric_transaction_signer.dart',
  'mobile/lib/shared/lifecycle/app_lifecycle_lock_observer.dart',
  'mobile/lib/shared/navigation/deep_link_parser.dart',
  'mobile/lib/shared/database/encrypted_db.dart',
  'mobile/lib/shared/network/api_client.dart',
  'mobile/lib/shared/network/offline_sync_engine.dart',
  'mobile/lib/shared/ui/pbank_tokens.dart',
  'mobile/lib/features/splash/domain/splash_bootstrap_usecase.dart',
  'mobile/lib/features/splash/data/splash_bootstrap_repository_impl.dart',
  'mobile/lib/features/splash/presentation/splash_screen.dart',
  'mobile/lib/features/onboarding/domain/onboarding_validator.dart',
  'mobile/lib/features/onboarding/data/onboarding_repository_impl.dart',
  'mobile/lib/features/onboarding/presentation/onboarding_screen.dart',
  'mobile/lib/features/home/domain/home_wallet_usecase.dart',
  'mobile/lib/features/home/data/home_wallet_repository_impl.dart',
  'mobile/lib/features/home/presentation/home_screen.dart',
  'mobile/lib/features/home/presentation/wallet_controller.dart',
  'mobile/lib/features/transfer/domain/transfer_usecase.dart',
  'mobile/lib/features/transfer/data/transfer_repository_impl.dart',
  'mobile/lib/features/transfer/presentation/send_receive_sheets.dart',
  'mobile/lib/features/services/domain/utilities_usecase.dart',
  'mobile/lib/features/services/data/utilities_repository_impl.dart',
  'mobile/lib/features/services/presentation/services_screen.dart',
  'mobile/lib/features/rewards/domain/rewards_usecase.dart',
  'mobile/lib/features/rewards/data/rewards_repository_impl.dart',
  'mobile/lib/features/rewards/presentation/rewards_screen.dart',
  'mobile/lib/features/kyc/domain/kyc_state_machine.dart',
  'mobile/lib/features/kyc/data/kyc_repository_impl.dart',
  'mobile/lib/features/kyc/presentation/kyc_wizard_screen.dart',
  'mobile/lib/features/white_card/domain/white_card_validator.dart',
  'mobile/lib/features/white_card/data/white_card_repository_impl.dart',
  'mobile/lib/features/white_card/presentation/white_card_screen.dart',
  'mobile/lib/features/premium/domain/premium_plan_usecase.dart',
  'mobile/lib/features/premium/data/premium_repository_impl.dart',
  'mobile/lib/features/premium/presentation/premium_sheet.dart',
  'mobile/lib/features/profile/domain/profile_security_usecase.dart',
  'mobile/lib/features/profile/data/profile_repository_impl.dart',
  'mobile/lib/features/profile/presentation/profile_screen.dart',
  'mobile/test/architecture_fitness_test.dart',
  'mobile/test/domain_rules_test.dart',
  'mobile/test/widget_screens_test.dart',
  'infra/docker-compose.yml',
  'infra/Dockerfile.backend',
  'infra/Makefile',
  'infra/postgres/init_roles.sql',
  'infra/observability/pbank_alerts.yaml',
  'infra/k8s/pbank-api-deployment.yaml',
  'infra/k8s/pbank-pdb-and-ingress.yaml',
  'infra/well-known/assetlinks.json',
  'infra/well-known/apple-app-site-association',
  'infra/ci-workflows/ci.yml',
  'infra/ci-workflows/build_pbank_apk.yml',
  'ARCHITECTURE.md',
  'README.md',
];

const FLUTTER_FEATURE_SLICES = [
  'splash',
  'onboarding',
  'home',
  'transfer',
  'services',
  'rewards',
  'kyc',
  'white_card',
  'premium',
  'profile',
];

const BACKEND_HEXAGONAL_MODULES = [
  'auth',
  'cards',
  'kyc',
  'ledger',
  'premium',
  'rewards',
  'transfer',
  'utilities',
];

const FORBIDDEN_IRANIAN_TERMS = [
  'پیامک',
  'رمز پویا',
  'کارت ملی',
  'شبا',
  'قبض',
  'دلار',
  'فروردین',
  'اردیبهشت',
  'خرداد',
  'مرداد',
  'شهریور',
  'آبان',
  'آذر',
  'بهمن',
  'اسفند',
];

const REQUIRED_API_ROUTES = [
  '/healthz',
  '/metrics',
  '/v1/security/self-test',
  '/v1/auth/attestation/nonce',
  '/v1/auth/otp/request',
  '/v1/auth/otp/verify',
  '/v1/wallet/{tb_account_id}',
  '/v1/wallet/{tb_account_id}/reconcile',
  '/v1/wallet/{tb_account_id}/statement',
  '/v1/transfers',
  '/v1/transfers/{id}/undo',
  '/v1/utilities/topup/execute',
  '/v1/utilities/breshna/execute',
  '/v1/kyc/sessions',
  '/v1/kyc/sessions/{id}/submit',
  '/v1/cards/white/link',
  '/v1/rewards/claim',
  '/v1/premium/activate',
  '/v1/realtime/ws',
];

const PLACEHOLDER_REGEX = /\b(TODO|FIXME|PLACEHOLDER|unimplemented!|todo!)\b/;
const EMOJI_REGEX = /\p{Extended_Pictographic}/u;

const IGNORED_DIRS = new Set(['.dart_tool', 'build', 'target', 'node_modules', '.gradle', 'Pods']);
const BINARY_EXTS = new Set(['.ttf', '.otf', '.png', '.jpg', '.jpeg', '.webp', '.dill', '.so', '.a', '.dll', '.jar']);

function walk(dir, acc = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (IGNORED_DIRS.has(entry.name)) continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walk(full, acc);
    } else if (!BINARY_EXTS.has(path.extname(entry.name).toLowerCase())) {
      acc.push(full);
    }
  }
  return acc;
}

const errors = [];

// 1. Required files check
for (const rel of REQUIRED_FILES) {
  const abs = path.join(ROOT, rel);
  if (!fs.existsSync(abs)) {
    errors.push(`MISSING FILE: ${rel}`);
  } else if (fs.statSync(abs).size < 20) {
    errors.push(`EMPTY FILE: ${rel}`);
  }
}

// 2. Enforce 100% Symmetric Clean Architecture Folders inside every Flutter FSD Feature Slice
for (const slice of FLUTTER_FEATURE_SLICES) {
  for (const layer of ['domain', 'data', 'presentation']) {
    const dirPath = path.join(ROOT, 'mobile/lib/features', slice, layer);
    if (!fs.existsSync(dirPath) || !fs.statSync(dirPath).isDirectory()) {
      errors.push(`MISSING CLEAN ARCHITECTURE LAYER: mobile/lib/features/${slice}/${layer}/`);
      continue;
    }
    const dartFiles = fs.readdirSync(dirPath).filter((f) => f.endsWith('.dart'));
    if (dartFiles.length === 0) {
      errors.push(`EMPTY CLEAN ARCHITECTURE LAYER: mobile/lib/features/${slice}/${layer}/ has 0 .dart files`);
    }
  }
}

// 3. Enforce 100% Symmetric Hexagonal Folders inside every Rust Backend Module
for (const modName of BACKEND_HEXAGONAL_MODULES) {
  for (const file of ['mod.rs', 'domain.rs', 'application.rs']) {
    const filePath = path.join(ROOT, 'backend/src/modules', modName, file);
    if (!fs.existsSync(filePath)) {
      errors.push(`MISSING HEXAGONAL MODULE FILE: backend/src/modules/${modName}/${file}`);
    }
  }
}

const allFiles = walk(ROOT).filter(
  (f) => !f.endsWith('verify_monorepo.mjs') && !f.endsWith('architecture_fitness_test.dart')
);

for (const abs of allFiles) {
  const rel = path.relative(ROOT, abs).replaceAll('\\', '/');
  const content = fs.readFileSync(abs, 'utf8');

  if (PLACEHOLDER_REGEX.test(content)) {
    errors.push(`PLACEHOLDER/TODO FOUND in ${rel}`);
  }

  for (const term of FORBIDDEN_IRANIAN_TERMS) {
    if (content.includes(term)) {
      errors.push(`FORBIDDEN NON-AFGHAN TERM "${term}" in ${rel}`);
    }
  }

  if ((rel.endsWith('.dart') || rel.endsWith('.rs')) && EMOJI_REGEX.test(content)) {
    errors.push(`RAW UNICODE EMOJI FOUND in ${rel}`);
  }

  // Hexagonal Domain Isolation in Rust backend modules/*/domain.rs & reconciliation.rs
  if (/^backend\/src\/modules\/[^/]+\/(domain|reconciliation)\.rs$/.test(rel)) {
    const forbiddenInfra = ['axum::', 'sqlx::', 'redis::', 'async_nats::', 'crate::platform'];
    for (const infra of forbiddenInfra) {
      if (content.includes(infra)) {
        errors.push(`HEXAGONAL VIOLATION: ${rel} imports infrastructure "${infra}"`);
      }
    }
  }

  // FSD v2.1 + Clean Architecture Layer Isolation in Flutter mobile/lib/
  if (rel.startsWith('mobile/lib/') && rel.endsWith('.dart')) {
    const imports = [...content.matchAll(/import\s+['"]([^'"]+)['"]/g)].map((m) => m[1]);
    if (rel.startsWith('mobile/lib/shared/')) {
      for (const imp of imports) {
        if (imp.includes('/entities/') || imp.includes('/features/') || imp.includes('/app/')) {
          errors.push(`FSD VIOLATION: shared file ${rel} imports ${imp}`);
        }
      }
    }
    if (rel.startsWith('mobile/lib/entities/')) {
      for (const imp of imports) {
        if (imp.includes('/features/') || imp.includes('/app/')) {
          errors.push(`FSD VIOLATION: entity file ${rel} imports ${imp}`);
        }
      }
    }
    const featMatch = rel.match(/^mobile\/lib\/features\/([^/]+)\/(domain|data|presentation)\//);
    if (featMatch) {
      const currentFeature = featMatch[1];
      const currentSubLayer = featMatch[2];
      for (const imp of imports) {
        if (imp.includes('/app/')) {
          errors.push(`FSD VIOLATION: feature file ${rel} imports app layer (${imp})`);
        }
        const sibling = imp.match(/\/features\/([^/]+)\//);
        if (sibling && sibling[1] !== currentFeature) {
          errors.push(
            `FSD VIOLATION: feature "${currentFeature}" (${rel}) imports sibling feature "${sibling[1]}"`
          );
        }
        // Clean Architecture rule: domain/ must NEVER import Flutter UI, presentation/, or data/
        if (currentSubLayer === 'domain') {
          if (
            imp.includes('package:flutter/') ||
            imp.includes('/presentation/') ||
            imp.includes('/data/')
          ) {
            errors.push(`CLEAN ARCH VIOLATION: domain file ${rel} imports UI or data (${imp})`);
          }
        }
        // Clean Architecture rule: data/ must NEVER import presentation/
        if (currentSubLayer === 'data' && imp.includes('/presentation/')) {
          errors.push(`CLEAN ARCH VIOLATION: data file ${rel} imports presentation (${imp})`);
        }
      }
    }
  }
}

// 4. Security & 9-service API coverage assertions
const mainRs = fs.readFileSync(path.join(ROOT, 'backend/src/main.rs'), 'utf8');
for (const route of REQUIRED_API_ROUTES) {
  if (!mainRs.includes(route)) {
    errors.push(`MISSING BACKEND ROUTE: ${route} in backend/src/main.rs`);
  }
}

const manifestXml = fs.readFileSync(
  path.join(ROOT, 'mobile/android/app/src/main/AndroidManifest.xml'),
  'utf8'
);
if (
  !manifestXml.includes('android:allowBackup="false"') ||
  !manifestXml.includes('android:usesCleartextTraffic="false"')
) {
  errors.push('ANDROID MANIFEST SECURITY REGRESSION: allowBackup or usesCleartextTraffic misconfigured');
}

const infoPlist = fs.readFileSync(path.join(ROOT, 'mobile/ios/Runner/Info.plist'), 'utf8');
if (!infoPlist.includes('<key>NSAllowsArbitraryLoads</key>') || !infoPlist.includes('<false/>')) {
  errors.push('IOS INFO.PLIST ATS REGRESSION: NSAllowsArbitraryLoads must be false');
}

const rolesSql = fs.readFileSync(path.join(ROOT, 'infra/postgres/init_roles.sql'), 'utf8');
if (!rolesSql.includes('NOBYPASSRLS') || !rolesSql.includes('NOSUPERUSER')) {
  errors.push('POSTGRES ROLE REGRESSION: pbank_runtime must enforce NOBYPASSRLS and NOSUPERUSER');
}

// 5. Cryptographic, SQL Migration & Clean Repo Assertions
const cargoBackend = fs.readFileSync(path.join(ROOT, 'backend/Cargo.toml'), 'utf8');
for (const dep of ['p256', 'aes-gcm', 'subtle', 'zeroize']) {
  if (!cargoBackend.includes(dep)) {
    errors.push(`MISSING STANDARD CRYPTO CRATE "${dep}" in backend/Cargo.toml`);
  }
}

const schema0001 = fs.readFileSync(
  path.join(ROOT, 'backend/migrations/0001_pbank_core_schema.sql'),
  'utf8'
);
if (!schema0001.includes('CREATE TABLE audit_logs') || !schema0001.includes('topic VARCHAR')) {
  errors.push('SQL SCHEMA REGRESSION: 0001_pbank_core_schema.sql missing audit_logs or outbox topic');
}

if (fs.existsSync(path.resolve(process.cwd(), 'native_flutter_rust'))) {
  errors.push('DUPLICATE PROTOTYPE FOLDER: native_flutter_rust must remain removed');
}

if (errors.length > 0) {
  console.error('PBANK MONOREPO VERIFICATION FAILED:');
  for (const err of errors) {
    console.error(`  - ${err}`);
  }
  process.exit(1);
}

console.log(
  `PBANK MONOREPO 100/100 VERIFICATION PASSED (${allFiles.length} files, 10/10 symmetric Flutter FSD+Clean slices, 8/8 symmetric Rust Hexagonal modules, 9/9 API services, Android/iOS native hardening & splash screens, Postgres NOBYPASSRLS & Afghan Dari verified).`
);
