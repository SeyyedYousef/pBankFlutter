# PBank (پی‌بانک — بانک پیشگام | برای پیشگامان) Production Monorepo
### Executive Engineering & Security Dossier (November 28, 2026 Standard)

End-to-end production mobile & core banking system tailored 100% for Afghanistan (`AFN` / `افغانی`, Da Afghanistan Bank `DAB` regulatory compliance, FinTRACA AML/CFT, AfPay `9704` BIN, e-Tazkira 8-Stage Forensic KYC, DABS Breshna Electricity, and all 5 Afghan Telecoms).

---

## 1. Executive Delivery Summary (134 Verified Production Files)

| Layer | Technology Stack (Nov 28, 2026) | Architecture & Security Guarantees |
| :--- | :--- | :--- |
| **1. Mobile Frontend (`mobile/`)** | **Flutter `3.35+` / Dart `3.10+`** (Impeller 120Hz Vulkan/Metal, Riverpod 3.x) | **10/10 Symmetric Feature-Sliced Design (FSD v2.1) + Clean Architecture slices** (`splash`, `onboarding`, `home`, `transfer`, `services`, `rewards`, `kyc`, `white_card`, `premium`, `profile`), each with isolated `domain/`, `data/`, and `presentation/` layers. |
| **2. Native Binary Core (`native_core/`)** | **Rust `2024 Edition` C-ABI FFI (`pbank_native_core`)** + C header (`pbank_native_core.h`) | On-device 8-gate KYC binary forensics (BT.709 luminance, 3×3 Laplacian sharpness, Sobel edge density, glare ratio, magic-byte header validation, 12 MiB payload-bomb guard, SHA-256 digest), native RASP (Magisk/KernelSU/APatch mount scan, Frida TCP `27042` probe, `TracerPid` anti-debug), HKDF-SHA256 SQLCipher key derivation, AfPay strong PIN policy. |
| **3. Android Native (`mobile/android/`)** | **Kotlin + NDK `arm64-v8a` + R8 Full Mode** | Android Keystore **StrongBox HSM** (`ECDSA P-256` transaction signing), **Google Play Integrity API** nonce binding, dynamic `FLAG_SECURE` screen shield, TLS 1.3 + Dual-SPKI SHA-256 pinning (`network_security_config.xml`), Android 12+ adaptive day/night SplashScreen (`values/styles.xml` & `values-night/styles.xml`). |
| **4. iOS Native (`mobile/ios/`)** | **Swift + Security.framework + Mach-O Hardening** | **iOS Secure Enclave** (`kSecAttrTokenIDSecureEnclave`, `biometryCurrentSet`), **Apple App Attest (`DCAppAttestService`)**, `PT_DENY_ATTACH` syscall anti-debugger, DYLD injection scan, hidden secure `UITextField` screenshot shield + App Switcher Gaussian blur, `PrivacyInfo.xcprivacy`. |
| **5. Core Banking Backend (`backend/`)** | **Rust `2024` + Axum `0.8` + Tokio + ConnectRPC/gRPC** | **8/8 Symmetric Hexagonal (Ports & Adapters) modules** (`auth`, `cards`, `kyc`, `ledger`, `premium`, `rewards`, `transfer`, `utilities`), ASN.1 DER ECDSA P-256 verifier (CVE-2022-21449 zero-component guard), KMS AES-256-GCM PII envelope encryption, OpenMetrics `/metrics` exporter. |
| **6. Financial Databases (`backend/migrations/`)** | **TigerBeetle (Double-Entry Ledger) + PostgreSQL `17` + Valkey `8` + NATS JetStream** | **TigerBeetle 2-Phase Commit (`PENDING` -> `POST_PENDING` / `VOID_PENDING`)** powering the **Universal 10-Second Undo Transfer** in integer `uint128` Puls (`1 AFN = 100 Puls`, zero floating-point drift). PostgreSQL 17 with `UUIDv7`, forced RLS (`NOBYPASSRLS` runtime role), SHA-256 Merkle hash-chained append-only `audit_logs`, monthly partitioning, and Transactional Outbox. |
| **7. Infrastructure & SRE (`infra/`)** | **Docker Compose + Distroless K8s + Prometheus Alertmanager + GitHub Actions CI** | Non-root `distroless/cc-debian12:nonroot`, read-only root filesystem, `PodDisruptionBudget`, `NetworkPolicy`, Universal Links (`assetlinks.json` & `apple-app-site-association`), and automated architectural & linguistic fitness verifiers. |

---

## 2. Complete Directory & Module Map

### 2.1 Flutter Mobile App (`pbank/mobile/lib/`) — 10/10 Symmetric FSD v2.1 + Clean Architecture Slices
Every feature slice strictly obeys `app -> features -> entities -> shared` (zero cross-feature imports, zero UI imports in `domain/`):
1. `features/splash/` — Ultra-minimal `DESIGN.md` logo-only Splash Screen (`domain/splash_bootstrap_usecase.dart`, `data/splash_bootstrap_repository_impl.dart`, `presentation/splash_screen.dart`) adapting automatically to user's mobile theme (`#F4F5F3` Platinum Daylight, `#0B0D0C` Obsidian Dark, `#000000` True AMOLED).
2. `features/onboarding/` — Afghan mobile carrier detection (`070/071` AWCC, `079/072` Roshan, `078/073` Etisalat, `077/076` ATOMA, `074` Salaam), SMS OTP challenge, `@username` validator, and referral code binding.
3. `features/home/` — 44px LTR tabular `AFN` hero balance, 10-second live Undo countdown pill, Smart-5 recent contacts bar, and real-time read receipts (`دیده شد`).
4. `features/transfer/` — Multi-identifier recipient resolver (Phone / `@username` / `AF` IBAN / AfPay `9704` PAN), DAB 3-tier KYC limit guard, and Sharia contract tagging.
5. `features/services/` — Live 5-carrier mobile top-up with 10% ATRA tax calculation (`0 AFN` commission for Platinum), DABS Breshna 10–13 digit meter bill settlement, and 85g Gold Nisab 2.5% Zakat calculator.
6. `features/rewards/` — `3.14%` (`π`) Pioneer reward engine, `3-1-4` weekly Pulse rings, `164 AFN/user` Season 1 budget cap, and 1-tap Sharia `Hibah` Instant Claim Vault.
7. `features/kyc/` — 8-stage forensic e-Tazkira & Passport state machine (automatic Stage-4 Back-ID skip for Passports, surgical single-stage rejection repair, offline photo preservation).
8. `features/white_card/` — AfPay `9704` physical White Card activation, Luhn-16 validator, 4×4 vertical back-of-card PAN formatter, weak-PIN blocker, and instant freeze/unfreeze.
9. `features/premium/` — PBank Premium subscription engine with `590 AFN` 6-month anchor plan and all 9 approved Pioneer entitlements.
10. `features/profile/` — 3-mode theme switcher, hardware passkeys, 2FA recovery, active devices manager, and privacy controls.

### 2.2 Shared Mobile Security & Resilience (`pbank/mobile/lib/shared/`)
- `security/native_security_bridge.dart` — `dart:ffi` + `MethodChannel` bridge to `pbank_native_core`, StrongBox, and Secure Enclave.
- `security/secure_screen_guard.dart` — Automatic `FLAG_SECURE` / iOS screenshot shield lifecycle observer on sensitive routes.
- `security/certificate_pinning_interceptor.dart` — mTLS / TLS 1.3 Dual-SPKI SHA-256 certificate pin verifier & `±300s` anti-replay timestamp guard.
- `security/biometric_transaction_signer.dart` — Hardware-backed ECDSA P-256 canonical transaction signer with step-up biometric gate (`>= 10,000 AFN` or new recipient).
- `lifecycle/app_lifecycle_lock_observer.dart` — Instant privacy blur shield on backgrounding + 60-second inactivity auto-lock.
- `database/encrypted_db.dart` — Drift + SQLCipher AES-256-CBC (`PRAGMA cipher_page_size = 4096; PRAGMA kdf_iter = 256000; PRAGMA cipher_hmac_algorithm = HMAC_SHA512;`).
- `network/offline_sync_engine.dart` — Offline-first mutation outbox queue with exponential full-jitter backoff and preserved `UUIDv7` `Idempotency-Key`.

---

## 3. Automated Verification Commands

```bash
# 1. Verify all 134 monorepo files, FSD v2.1 + Clean Architecture boundaries, Rust Hexagonal isolation, and zero non-Afghan Dari terms:
node pbank/scripts/verify_monorepo.mjs

# 2. Run all pure-logic & cryptographic unit test suites (TypeScript + node:crypto TigerBeetle 2PC & ECDSA P-256):
npx --yes tsx --test src/utils/*.test.ts src/backend/*.test.ts

# 3. Run Rust workspace tests (native_core FFI + backend 2PC ledger):
make -f pbank/infra/Makefile test-all
```
