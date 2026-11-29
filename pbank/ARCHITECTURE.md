# PBank (پی‌بانک — بانک پیشگام) Production Architecture & Binary Security Handbook
**Standard:** November 28, 2026 | **Jurisdiction:** Da Afghanistan Bank (DAB) & FinTRACA | **Currency:** `AFN` (`افغانی` / `Puls` minor units)

---

## 1. End-to-End Architectural Topology

```
┌────────────────────────────────────────────────────────────────────────────┐
│                   MOBILE CLIENT (Flutter 3.35+ / Dart 3.10+)               │
│  Impeller 120Hz (Vulkan/Metal) • Strict FSD v2.1 (app->features->entities) │
├───────────────────────────────────┬────────────────────────────────────────┤
│  Android Native (Kotlin + NDK)    │  iOS Native (Swift + Security.fw)      │
│  • Keystore StrongBox EC P-256    │  • Secure Enclave EC P-256 Biometric   │
│  • Google Play Integrity API      │  • Apple App Attest (DCAppAttest)      │
│  • FLAG_SECURE Dynamic Shield     │  • Hidden UITextField Screenshot Guard │
│  • R8 Full Mode + arm64-v8a only  │  • PT_DENY_ATTACH + ATS SPKI Pinning   │
├───────────────────────────────────┴────────────────────────────────────────┤
│               Rust Native FFI Binary Core (`pbank_native_core`)            │
│  • KYC Forensics: BT.709 Luma + 3x3 Laplacian + Sobel Edges + Glare + SHA2 │
│  • RASP: /proc/self/maps, /proc/self/mounts, TracerPid, Frida TCP 27042    │
│  • Crypto: HKDF SQLCipher 256-bit Key, HMAC-SHA256, AfPay Strong PIN       │
└───────────────────────────────────┬────────────────────────────────────────┘
                                    │ TLS 1.3 + SPKI Pinning + UUIDv7 Idempotency-Key
                                    ▼
┌────────────────────────────────────────────────────────────────────────────┐
│            CORE BANKING ENGINE (Rust 2024 + Axum 0.8 + Tokio)              │
│  Clean Hexagonal Modular Monolith • Anti-Replay (±30s) • 9 Core Services   │
├──────────────────────┬─────────────────────────┬───────────────────────────┤
│   TigerBeetle 0.16   │     PostgreSQL 17+      │  Valkey 8 + NATS JetStream│
│  • Double-Entry AFN  │  • RFC 9562 UUIDv7 PKs  │  • Atomic Lua Rate Limit  │
│  • u128 Puls Ledger  │  • FORCE RLS (NOBYPASS) │  • Undo Transition Lock   │
│  • Native 2PC 10s    │  • KMS PII Encryption   │  • Outbox Relay Worker    │
│    PENDING -> POST   │  • FinTRACA STR Alerts  │  • Nats-Msg-Id Dedup + DLQ│
│    or VOID_PENDING   │  • Monthly Partitioning │  • Live WebSocket Hub     │
└──────────────────────┴─────────────────────────┴───────────────────────────┘
```

---

## 2. Mobile Frontend: Flutter 3.35+ Impeller & FSD v2.1 Law

### 2.1 Unidirectional Feature-Sliced Design (FSD v2.1)
Every Dart source file under `pbank/mobile/lib/` obeys the strict 4-layer hierarchy verified automatically by `test/architecture_fitness_test.dart` and `scripts/verify_monorepo.mjs`:
1. `app/` (`theme/`, `router/`) — Composition root; may import `features/`, `entities/`, and `shared/`.
2. `features/<slice>/` (`domain/`, `presentation/`) — Self-contained business slices (`onboarding`, `home`, `transfer`, `services`, `rewards`, `kyc`, `white_card`, `premium`, `profile`). **Zero cross-feature imports allowed.**
3. `entities/` (`banking_models.dart`) — Pure domain value objects and entities; may import only `shared/`.
4. `shared/` (`formatters/`, `security/`, `database/`, `network/`, `ui/`) — Foundation layer; imports zero higher layers.

### 2.2 Impeller 120Hz & BiDi RTL Typography (`DESIGN.md` & `LANGUAGE.md`)
- **Impeller Forced On**: `io.flutter.embedding.android.EnableImpeller=true` in `AndroidManifest.xml` and `FLTEnableImpeller=true` + `CADisableMinimumFrameDurationOnPhone=true` in `Info.plist`.
- **Three Production Themes**: `Platinum Daylight` (`#F4F5F3` canvas, `#FFFFFF` sheet), `Obsidian Dark` (`#0B0D0C`), and `True AMOLED` (`#000000`) with **Two-Register Pistachio Accent** (`#A3E063` fill + `#0E2412` ink; `#215928` ink on light / `#A8E66B` on dark).
- **100% Standard Afghan Dari (`fa_AF`)**: Official Solar Hijri months (`حمل، ثور، جوزا، سرطان، اسد، سنبله، میزان، عقرب، قوس، جدی، دلو، حوت`), Unicode LTR isolation (`\u2066...\u2069`) for `+93` MSISDNs, `AF` IBANs, and `9704` AfPay PANs, and zero Iranian terminology.

---

## 3. Native Binary Security, Hardware Keystore & RASP

### 3.1 Android Native Hardening (`MainActivity.kt`, `build.gradle.kts`, `proguard-rules.pro`)
- **64-Bit ARMv8 Only**: `abiFilters += listOf("arm64-v8a")` with R8 Full Mode (`isMinifyEnabled = true`, `isShrinkResources = true`) and `android.util.Log` bytecode stripping.
- **Hardware Keystore StrongBox**: EC P-256 (`secp256r1`) transaction signing key generated inside Android StrongBox HSM (`setIsStrongBoxBacked(true)`) with automatic TEE fallback.
- **OS Network Stack Hardening**: `allowBackup="false"`, `usesCleartextTraffic="false"`, and `network_security_config.xml` enforcing TLS 1.3 SPKI SHA-256 pins and rejecting user-installed MitM CA certificates.
- **Dynamic Screen Shield**: `SecureScreenGuard` toggles `WindowManager.LayoutParams.FLAG_SECURE` automatically on Onboarding OTP, KYC e-Tazkira capture, and White Card screens.

### 3.2 iOS Native Hardening (`AppDelegate.swift`, `Info.plist`, `PrivacyInfo.xcprivacy`)
- **Anti-Debugger**: `ptrace(PT_DENY_ATTACH, 0, 0, 0)` invoked via `dlsym` at application launch in release builds.
- **Secure Enclave Biometric Key**: EC P-256 key generated with `kSecAttrTokenIDSecureEnclave` and `.biometryCurrentSet` (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
- **Screenshot & App Switcher Shield**: Attaches the Flutter window layer to a hidden secure `UITextField` (`isSecureTextEntry = true`) during sensitive screens and overlays a `UIVisualEffectView` dark blur on `applicationWillResignActive`.

### 3.3 Rust Native FFI Forensics & RASP (`pbank_native_core`)
- **8-Gate On-Device KYC Forensics (`forensics.rs`)**:
  1. Payload bomb guard (`<= 12 MiB`)
  2. Resolution gate (`>= 800×500` for e-Tazkira/Passport, `>= 480×480` for Live Selfie)
  3. Magic-byte header parser (JPEG `FF D8 FF`, PNG `89 50 4E 47`, WebP `RIFF..WEBP`)
  4. Rec. BT.709 luminance (`Y = 0.2126R + 0.7152G + 0.0722B` in `[42.0, 228.0]`)
  5. 3×3 Laplacian sharpness variance (`>= 85.0` via Welford's online algorithm)
  6. Specular glare ratio (`<= 8.5%` pixels with `Y >= 248`)
  7. Sobel L1 edge-coverage ratio (`>= 2.5%` strong gradient pixels)
  8. SHA-256 cryptographic digest bound directly to the KMS upload ticket.

---

## 4. Dual-Engine Financial Database & 10-Second Universal Undo

### 4.1 Atomic Two-Phase Transfer Lifecycle on TigerBeetle
1. **Phase 1 (`PENDING`, `timeout_secs = 10`)**: When a pioneer taps **انتقال پول**, `TransferApplicationService::initiate_p2p_transfer` verifies the `UUIDv7` `Idempotency-Key` SHA-256 body hash, checks DAB Tier 1/2/3 limits and FinTRACA AML risk score, and creates a TigerBeetle `PENDING` transfer reserving `debits_pending` in minor units (`Puls`, `1 AFN = 100 Puls`).
2. **Phase 2A (`POST_PENDING_TRANSFER`)**: If the 10-second Undo window elapses without cancellation, the pending reservation is atomically posted to `debits_posted` / `credits_posted`.
3. **Phase 2B (`VOID_PENDING_TRANSFER`)**: If the user taps **لغو (Undo)** within 10 seconds, `ValkeyGuard::acquire_undo_transition_lock` acquires an exclusive `SET NX PX 12000` lock and executes `VOID_PENDING_TRANSFER` on TigerBeetle, restoring the sender's available balance with zero race condition and zero accounting drift.
