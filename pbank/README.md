# PBank (پی‌بانک — بانک پیشگام | برای پیشگامان) Production Monorepo v2.0

End-to-end production mobile & core banking system engineered 100% for Afghanistan (`AFN` / `افغانی`, Da Afghanistan Bank `DAB` regulatory compliance, FinTRACA AML/CFT, AfPay `9704` BIN, e-Tazkira 8-Stage Forensic KYC, DABS Breshna Electricity, all 5 Afghan Telecoms, and 12 Afghan Daily Tools).

---

## 1. Architecture & Production Stack

| Layer | Technology Stack | Security & Engineering Guarantees |
| :--- | :--- | :--- |
| **1. Mobile Frontend (`mobile/`)** | **Flutter `3.47+` / Dart `3.13+`** (Impeller 120Hz, Riverpod, SQLite/SQLCipher) | **10/10 Symmetric Feature-Sliced Design (FSD v2.1) + Clean Architecture slices** (`splash`, `onboarding`, `home`, `transfer`, `services`, `rewards`, `kyc`, `white_card`, `premium`, `profile`), reactive 3-mode `PBankPalette` (`Platinum Daylight`, `Obsidian Dark`, `True AMOLED`), bundled `Vazirmatn`, `PlusJakartaSans` & `JetBrainsMono` TTF fonts. |
| **2. Native Binary Core (`native_core/`)** | **Rust `2024 Edition` C-ABI FFI (`pbank_native_core`)** + C header (`pbank_native_core.h`) | On-device 8-gate KYC binary forensics (`BT.709` luminance, 3×3 Laplacian sharpness, Sobel edge density, glare ratio, magic-byte header validation, 12 MiB payload-bomb guard, `SHA-256` digest), native RASP (`Magisk`/`KernelSU`/`APatch`, Frida TCP `27042`, `TracerPid`), zeroized RFC 5869 `HKDF-SHA256` SQLCipher key derivation, AfPay Luhn-16 & strong PIN validators. |
| **3. Android Native (`mobile/android/`)** | **Kotlin + Cargo-NDK `arm64-v8a` + R8 Full Mode** | Android Keystore **StrongBox HSM** (`ECDSA P-256` key generation, X.509 SPKI export & signing), **AndroidX BiometricPrompt** Class-3 step-up authentication, **Google Play Integrity API**, dynamic `FLAG_SECURE`, automated `buildRustNativeCore` Gradle task. |
| **4. iOS Native (`mobile/ios/`)** | **Swift + Security.framework + LocalAuthentication** | **iOS Secure Enclave** (`kSecAttrTokenIDSecureEnclave` + RFC 5480 SPKI DER export), persistent **Apple App Attest (`DCAppAttestService`)**, `PT_DENY_ATTACH` syscall anti-debugger, cycle-free `UIScreen.capturedDidChangeNotification` capture shield + App Switcher blur. |
| **5. Core Banking Backend (`backend/`)** | **Rust `2024` + Axum `0.8` + Tokio + RustCrypto** | **8/8 Symmetric Hexagonal modules**, mathematical **NIST `p256` ECDSA signature verification** (CVE-2022-21449 Psychic Signature defense), **NIST `AES-256-GCM` KMS envelope encryption** (`zeroize` DEK cleanup), signed `HMAC-SHA256` bearer session tokens, server-authoritative KYC limits, tenant-isolated WebSocket hub. |
| **6. Financial Databases (`backend/migrations/`)** | **TigerBeetle WAL Adapter + PostgreSQL `17` + Valkey `8` + NATS JetStream** | **2-Phase Commit (`PENDING` -> `POST_PENDING` / `VOID_PENDING`)** with crash-safe `SHA-256` Write-Ahead Log (`PBANK_TB_WAL_PATH`) powering the **Universal 10-Second Undo Transfer** in `u128` Puls (`1 AFN = 100 Puls`). PostgreSQL 17 with `UUIDv7`, `FORCE ROW LEVEL SECURITY` (`NOBYPASSRLS`), Merkle hash-chained `audit_logs`, monthly partitioning, and Transactional Outbox. |

---

## 2. Complete Mobile Feature Coverage

1. **Splash & 8-Layer Security Lock:** Minimalist `PBankVaultMonogram` splash, 4-digit strong PIN + Biometric lock screen, and interactive 8-layer security audit sheet.
2. **4-Step Pioneer Onboarding:** Welcome -> `+93` phone with live 5-carrier detection & confirmation sheet -> 5-digit OTP with 60s timer -> Avatar & `@username` setup.
3. **Home, History & Official Statements:** 44px `tabularFigures()` AFN hero balance with privacy eye mask, Smart-5 recent contacts, live 10-second Universal Undo banner, Royal Gold / Platinum official receipts with Dari amount-in-words, searchable `HistoryScreen`, and `SHA-256` Official Statement & TigerBeetle Reconciliation certificate.
4. **4-Step Send & 2-Mode QR Receive:** Multi-identifier search/paste resolver, live Dari words (`Zero-Mistake`), step-up biometric gate (`>= 10,000 AFN`), deterministic 25×25 Version-2 QR matrix painter, Business Shop QR banner, Dari voice payment announcer, and QR URI scanner.
5. **Afghanistan Services & 12 Daily Tools:** 5-carrier mobile top-up (10% ATRA tax), 4 telecom data bundles, DABS Breshna saved meters + physical paper bill preview, and all **12 Afghan Daily Tools** (Sarai Shahzada FX across 4 markets, MoF Salary/Rent Tax, Gold & Tola, Sharia Zakat & Ushr, Land Jerib/Beswa, Kabul Seer/Charak, Breshna Estimator, Home Solar & Battery Planner, 3-Way Afghan Calendar Converter, Hanafi Prayer & Qibla Compass, 6-City Weather, and Highway Fuel/Fare Calculator).
6. **8-Stage Forensic KYC Wizard:** Personal details, e-Tazkira / Passport (auto Stage-4 skip), real on-device 8-gate forensic telemetry (`BT.709` + Laplacian + Glare + `SHA-256`), surgical single-stage repair, Afghan province selector, and digital finger signature pad.
7. **Vertical AfPay `9704` White Card:** Interactive Front/Back flip in 4 factory colors, vertical `4×4` stacked back PAN, Luhn-16 QR pairing, dynamic 60s online OTP, instant freeze, ATM/POS toggles, and DAB limits.
8. **Pi-Cycle Rewards (`3.14%`) & PBank Premium:** Concentric `3-1-4` Pulse rings, 5 banking quests, referral invite, `164 AFN` Season 1 vault, and Behavioral Decoy Premium (`590 AFN` 6-month anchor) with live toggles for all 9 entitlements.
9. **Complete Profile & Security Control Center:** Reactive 3-mode theme switcher, IBAN ownership certificate, Passkey FIDO2 & 2FA controls, granular privacy rules, Active Devices manager (per-device transfer permission & remote revoke), Kabul `1524` support, and safe sign-out.

---

## 3. Verification Commands

```bash
# 1. Verify monorepo structure, FSD v2.1 + Clean Architecture, Rust Hexagonal isolation, crypto crates, SQL schema & Afghan Dari:
node pbank/scripts/verify_monorepo.mjs

# 2. Run strict Dart static analysis (zero issues) & Flutter unit/widget/architectural tests:
cd pbank/mobile && flutter analyze && flutter test

# 3. Build & test Rust native_core FFI and Core Banking Backend:
cargo test --manifest-path pbank/native_core/Cargo.toml
cargo test --manifest-path pbank/backend/Cargo.toml
```
