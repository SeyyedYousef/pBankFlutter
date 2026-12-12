# PBank (پی‌بانک — بانک پیشگام) 11-Layer Production Neobank Architecture Handbook
**Standard:** December 11, 2026 | **Jurisdiction:** Da Afghanistan Bank (DAB) & FinTRACA | **Currency:** `AFN` (`افغانی` / `Puls` minor units)

---

## 1. Complete 11-Layer Neobank System Architecture

| Layer | Domain | PBank Self-Hosted Binary Implementation | Production File / Service |
| :--- | :--- | :--- | :--- |
| **1** | **Core Banking & Ledger** | TigerBeetle 0.16 (`u128` Puls, Double-Entry, Atomic 2PC 10s Undo) + PostgreSQL 17 (UUIDv7, FORCE RLS) | `backend/src/platform/tigerbeetle.rs`, `postgres.rs`, `modules/ledger/` |
| **2** | **IAM & FAPI 2.0 Auth** | Hardware ECDSA P-256 Binding + **RFC 9449 FAPI 2.0 DPoP** (`ES256`, `jkt`, `ath`, `jti` anti-replay) + MFA-enforced Back-Office RBAC | `backend/src/platform/fapi_iam.rs`, `auth_middleware.rs` |
| **3** | **KYC / KYB / AML** | 8-Gate On-Device Forensic Rust FFI + **Watchman / OpenSanctions** multi-script fuzzy/phonetic screener + **Ballerine** Case Management (Maker-Checker) | `native_core/src/forensics.rs`, `backend/src/platform/aml_watchman.rs` |
| **4** | **Fraud & Rules Engine** | **GoRules / ZEN** Hot-Reloadable JSON Decision Tables + **Marble** sliding-window velocity/fan-out guard + **OPA** deny-by-default ABAC/RBAC | `backend/src/platform/rules_engine.rs`, `modules/ledger/afghan_compliance.rs` |
| **5** | **Workflow & Durable Execution** | **Temporal / Restate-grade Durable Saga Orchestrator** (persisted step journal, crash lease recovery, guaranteed compensating ledger refunds) | `backend/src/platform/saga_orchestrator.rs`, `migrations/0006_*.sql` |
| **6** | **Event Streaming & CDC** | **NATS JetStream** Transactional Outbox Relay (`Nats-Msg-Id` dedupe + DLQ) + PostgreSQL 17 Logical CDC (`PUBLICATION pbank_cdc_pub`) + Valkey 8 | `backend/src/platform/nats_outbox.rs`, `valkey.rs`, `migrations/0006_*.sql` |
| **7** | **Payment & Card Rails** | **jPOS-grade Binary ISO 8583 Codec** (MTI + 64-bit binary bitmap + DE49 `971`) + **ISO 20022** (`pacs.008`/`camt.054` XML) + **Hyperswitch** Multi-Rail Circuit-Breaker Router | `backend/src/platform/payment_rails.rs`, `modules/cards/` |
| **8** | **Security, KMS & App Shielding** | **OpenBao / Vault Transit KMS** (`vault:vN` AES-256-GCM envelope key rotation & `rewrap`) + **Coraza/CrowdSec** Edge WAF + **Native Rust RASP** + StrongBox/Secure Enclave | `backend/src/platform/kms_openbao.rs`, `device_crypto.rs`, `native_core/src/rasp.rs` |
| **9** | **Notifications & Support** | **Novu-style Multi-Channel Orchestrator** (Push -> Afghan SMS -> Email -> In-App failover + dedupe) + **Chatwoot-style Live Support Desk** | `backend/src/platform/notifications_support.rs` |
| **10** | **Observability, Audit & BI** | **OpenTelemetry W3C `traceparent`** distributed tracing + **Prometheus `/metrics`** + **ClickHouse OLAP** analytical ledger/FinTRACA LCTR materialized views + WORM hash-chained audit | `backend/src/platform/telemetry.rs`, `infra/clickhouse/init_olap.sql`, `infra/observability/otel-collector-config.yaml` |
| **11** | **Back-Office & Admin Ops** | MFA + RBAC-protected `/v1/admin/*` API (KYC Maker-Checker approval, live Account Freeze/Unfreeze, hot-reload Decision Tables, Saga monitor, Rail Health, Support replies) | `backend/src/main.rs` (`/v1/admin/*`), `migrations/0006_*.sql` |

---

## 2. End-to-End Topology & Binary Money Transfer Sequence

```
Mobile App (Flutter 3.35+ Impeller 120Hz • FSD v2.1 • Rust FFI RASP/Forensics • StrongBox/Secure Enclave)
  │  TLS 1.3 + SPKI Pinning + FAPI 2.0 DPoP (ES256) + W3C traceparent + UUIDv7 Idempotency-Key
  ▼
Edge WAF & Bot Guard (Coraza/CrowdSec pattern — SQLi/XSS/Path/Bot quarantine)
  │
  ▼
PBank Core Banking API (Rust 2024 + Axum 0.8 + Tokio Modular Monolith)
  ├──[1] IAM & FAPI 2.0: Verify Bearer + DPoP (ath/jkt/jti) + ECDSA P-256 hardware signature
  ├──[2] Rules & Fraud:  Evaluate ZEN Decision Table (fee/cashback/limits) + Marble Velocity + OPA Policy
  ├──[3] AML & Sanctions: Watchman multi-script screening + DAB 500k AFN LCTR / SIM-swap cooling-off
  ├──[4] Durable Saga:   Start persisted Saga step journal (`Started -> LedgerDebitReserved`)
  ├──[5] Core Ledger:    TigerBeetle 2PC `PENDING` (10s Universal Undo) -> `POST` or `VOID_PENDING`
  │                       (On external rail failure: Saga auto-runs compensating ledger refund!)
  ├──[6] Payment Rails:  Hyperswitch Multi-Rail Router selects healthiest rail (AfPay ISO 8583 binary /
  │                       DAB RTGS ISO 20022 pacs.008 XML / Breshna / 5 Afghan MNOs) with auto-failover
  ├──[7] Event CDC:      PostgreSQL 17 Outbox + Logical CDC -> NATS JetStream -> ClickHouse OLAP
  └──[8] Notify & Trace: Novu failover (Push -> Afghan SMS -> In-App) + OTel W3C traceparent + Audit Chain
```

---

## 3. Mobile Frontend: Flutter 3.35+ Impeller & FSD v2.1 Law

### 3.1 Unidirectional Feature-Sliced Design (FSD v2.1)
Every Dart source file under `pbank/mobile/lib/` obeys the strict 4-layer hierarchy verified automatically by `test/architecture_fitness_test.dart` and `scripts/verify_monorepo.mjs`:
1. `app/` (`theme/`, `router/`) — Composition root; may import `features/`, `entities/`, and `shared/`.
2. `features/<slice>/` (`domain/`, `data/`, `presentation/`) — 10 symmetric Clean Architecture feature slices (`splash`, `onboarding`, `home`, `transfer`, `services`, `rewards`, `kyc`, `white_card`, `premium`, `profile`). **Zero cross-feature imports allowed.**
3. `entities/` (`banking_models.dart`) — Pure domain value objects and entities; may import only `shared/`.
4. `shared/` (`algorithms/`, `formatters/`, `security/`, `database/`, `network/`, `ui/`) — Foundation layer; imports zero higher layers. Includes 2026 financial mathematics (Bloom Filter `@alias`, Verhoeff `D_5`, Benford + Chi-Square, MAD Z-Score + Shannon Entropy, Shamir `GF(256)` 2-of-3 Secret Sharing, and Cryptographic Receipt Seal + Merkle Statement Root).

### 3.2 Native Binary Security (Android 13–16 & iOS 17–26)
- **Android**: 64-bit `arm64-v8a`, R8 Full Mode, StrongBox EC P-256, Play Integrity API, `FLAG_SECURE`, `allowBackup="false"`, `usesCleartextTraffic="false"`, SPKI TLS pinning (`network_security_config.xml`), Adaptive + Monochrome launcher icons.
- **iOS**: `PT_DENY_ATTACH`, Secure Enclave `.biometryCurrentSet`, Apple App Attest (`DCAppAttest`), hidden secure `UITextField` screenshot shield, `PrivacyInfo.xcprivacy`.
- **Rust Native FFI (`pbank_native_core`)**: 8-gate KYC image forensics (BT.709 Luma, 3x3 Laplacian, Sobel edges, glare, SHA-256) + RASP (`/proc/self/maps`, `/proc/self/mounts`, `TracerPid`, Frida port 27042) + HKDF SQLCipher 256-bit key derivation.

---

## 4. Production Deployment & Self-Hosted Infrastructure (`pbank/infra/`)

Run the complete 11-layer self-hosted stack locally or on bare-metal/Kubernetes via:
- `pbank/infra/docker-compose.yml` — TigerBeetle 0.16, PostgreSQL 17 (`wal_level=logical`), Valkey 8, NATS JetStream 2.11, MinIO KMS Vault, **OpenBao 2.1**, **ClickHouse 24.12 OLAP**, **OpenTelemetry Collector**, and `pbank-api`.
- `pbank/infra/k8s/` — Kubernetes Deployment, PodDisruptionBudget, and Ingress manifests.
- `pbank/.env.example` — Complete list of required runtime secrets and endpoints (zero hardcoded production credentials).
