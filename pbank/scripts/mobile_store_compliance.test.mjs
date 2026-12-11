import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';

const ROOT = process.cwd();
const MOBILE = path.join(ROOT, 'pbank', 'mobile');

function read(relPath) {
  return fs.readFileSync(path.join(MOBILE, relPath), 'utf8');
}

test('Android 15/16 (API 36) & Google Play 2026 Banking Policy Compliance', () => {
  const gradle = read('android/app/build.gradle.kts');
  const manifest = read('android/app/src/main/AndroidManifest.xml');
  const mainActivity = read('android/app/src/main/kotlin/af/pbank/app/MainActivity.kt');
  const netSec = read('android/app/src/main/res/xml/network_security_config.xml');
  const proguard = read('android/app/proguard-rules.pro');

  // 1. Google Play 2026 Android 16 (API 36) targetSdk & compileSdk
  assert.match(gradle, /compileSdk\s*=\s*36/);
  assert.match(gradle, /targetSdk\s*=\s*36/);

  // 2. 16 KB Memory Page Size alignment mandate
  assert.match(gradle, /useLegacyPackaging\s*=\s*false/);
  assert.match(gradle, /max-page-size=16384/);

  // 3. R8 Full Mode + release hardening
  assert.match(gradle, /isMinifyEnabled\s*=\s*true/);
  assert.match(gradle, /isShrinkResources\s*=\s*true/);
  assert.match(gradle, /isDebuggable\s*=\s*false/);
  assert.match(proguard, /-repackageclasses/);

  // 4. Zero Google Play restricted/banned banking permissions
  const bannedPermissions = [
    'READ_SMS',
    'RECEIVE_SMS',
    'SEND_SMS',
    'READ_CALL_LOG',
    'READ_CONTACTS',
    'WRITE_CONTACTS',
    'QUERY_ALL_PACKAGES',
    'SYSTEM_ALERT_WINDOW',
    'BIND_ACCESSIBILITY_SERVICE',
    'ACCESS_FINE_LOCATION',
    'ACCESS_BACKGROUND_LOCATION',
    'REQUEST_INSTALL_PACKAGES',
  ];
  for (const perm of bannedPermissions) {
    assert.ok(
      !manifest.includes(`<uses-permission android:name="android.permission.${perm}"`),
      `AndroidManifest must not declare restricted permission ${perm}`,
    );
  }

  // 5. Required Android 15/16 security & non-required hardware features
  assert.ok(manifest.includes('android.permission.DETECT_SCREEN_RECORDING'));
  assert.ok(manifest.includes('android.permission.DETECT_SCREEN_CAPTURE'));
  assert.ok(manifest.includes('android.permission.HIDE_OVERLAY_WINDOWS'));
  assert.ok(manifest.includes('android:allowBackup="false"'));
  assert.ok(manifest.includes('android:usesCleartextTraffic="false"'));
  assert.ok(manifest.includes('android:allowCrossUidActivitySwitchFromBelow="false"'));
  assert.ok(manifest.includes('android:enableOnBackInvokedCallback="true"'));
  assert.ok(manifest.includes('android:name="android.hardware.nfc" android:required="false"'));

  // 6. MainActivity Android 15/16 runtime shields & telemetry
  assert.ok(mainActivity.includes('filterTouchesWhenObscured = true'));
  assert.ok(mainActivity.includes('addScreenRecordingCallback'));
  assert.ok(mainActivity.includes('registerScreenCaptureCallback'));
  assert.ok(mainActivity.includes('EXTRA_IS_SENSITIVE'));
  assert.ok(mainActivity.includes('setUnlockedDeviceRequired(true)'));
  assert.ok(mainActivity.includes('getDeviceSecurityTelemetry'));

  // 7. Network security config: zero cleartext, system CAs only, >=2 SPKI pins
  assert.ok(netSec.includes('cleartextTrafficPermitted="false"'));
  assert.ok(!netSec.includes('src="user"'));
  const pins = netSec.match(/<pin digest="SHA-256">/g) ?? [];
  assert.ok(pins.length >= 2, 'Android SPKI pin-set must contain primary + backup pins');
});

test('iOS 18/26 & Apple App Store 2026 Banking Policy Compliance', () => {
  const infoPlist = read('ios/Runner/Info.plist');
  const privacy = read('ios/Runner/PrivacyInfo.xcprivacy');
  const entitlements = read('ios/Runner/Runner.entitlements');
  const appDelegate = read('ios/Runner/AppDelegate.swift');
  const profileDart = read('lib/features/profile/presentation/profile_screen.dart');

  // 1. Complete PrivacyInfo.xcprivacy preventing ITMS-91053 rejections
  assert.ok(privacy.includes('<key>NSPrivacyTracking</key>'));
  assert.ok(privacy.includes('<false/>'));
  assert.ok(privacy.includes('NSPrivacyAccessedAPICategoryUserDefaults'));
  assert.ok(privacy.includes('NSPrivacyAccessedAPICategoryFileTimestamp'));
  assert.ok(privacy.includes('NSPrivacyAccessedAPICategorySystemBootTime'));
  assert.ok(privacy.includes('NSPrivacyAccessedAPICategoryDiskSpace'));
  assert.ok(privacy.includes('NSPrivacyCollectedDataTypes'));
  assert.ok(privacy.includes('NSPrivacyCollectedDataTypeOtherFinancialInfo'));

  // 2. Info.plist export compliance, purpose strings, ATS TLS 1.3 & dual SPKI pins
  assert.ok(infoPlist.includes('<key>ITSAppUsesNonExemptEncryption</key>'));
  assert.ok(infoPlist.includes('<key>NSFaceIDUsageDescription</key>'));
  assert.ok(infoPlist.includes('<key>NSCameraUsageDescription</key>'));
  assert.ok(infoPlist.includes('<key>NFCReaderUsageDescription</key>'));
  assert.ok(infoPlist.includes('<key>NSAllowsArbitraryLoads</key>'));
  assert.ok(infoPlist.includes('TLSv1.3'));
  const spkiPins = infoPlist.match(/<key>SPKI-SHA256-BASE64<\/key>/g) ?? [];
  assert.ok(spkiPins.length >= 4, 'iOS ATS must pin primary + backup keys for api.pbank.af & pay.pbank.af');

  // 3. Zero blanket contacts/location/microphone/photo-library plist prompts
  assert.ok(!infoPlist.includes('NSContactsUsageDescription'));
  assert.ok(!infoPlist.includes('NSLocationAlwaysUsageDescription'));
  assert.ok(!infoPlist.includes('NSMicrophoneUsageDescription'));

  // 4. Entitlements: Universal Links + FIDO2 Passkeys + App Attest + NFC
  assert.ok(entitlements.includes('applinks:pay.pbank.af'));
  assert.ok(entitlements.includes('webcredentials:pay.pbank.af'));
  assert.ok(entitlements.includes('com.apple.developer.devicecheck.appattest-environment'));
  assert.ok(entitlements.includes('com.apple.developer.nfc.readersession.formats'));

  // 5. AppDelegate Keychain vault, fresh-install wipe, CallKit vishing telemetry & localOnly pasteboard
  assert.ok(appDelegate.includes('wipeOrphanedKeychainOnFreshInstall'));
  assert.ok(appDelegate.includes('kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly'));
  assert.ok(appDelegate.includes('CXCallObserver'));
  assert.ok(appDelegate.includes('.localOnly: true'));
  assert.ok(appDelegate.includes('getDeviceSecurityTelemetry'));
  assert.ok(appDelegate.includes('DYLD_INSERT_LIBRARIES'));

  // 6. Apple Guideline 5.1.1(v) & Google Play In-App Account Deletion UI present
  assert.ok(profileDart.includes('_openAccountDeletionSheet'));
  assert.ok(profileDart.includes('StoreCompliancePolicyAuditor.evaluateAccountDeletion'));
});
