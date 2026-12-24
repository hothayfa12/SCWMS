# SCWMS — Team Integration Gaps & GitHub Compatibility Status

- **Last Updated**: `2026-12-24`
- **Repository**: `https://github.com/hothayfa12/SCWMS.git`
- **Local Frontend Branch**: `feature/flutter-frontend` (`HEAD: 88c4c44` + audited local frontend completion edits)
- **Latest `origin/main` SHA**: `989c6cb9a689febd2745bf756e21e6c41bbcf384` (PR #3 merged)

---

## 1. Frontend–Backend Contract Compatibility

- **Mandatory API Compatibility**: **100% COMPATIBLE (`57 / 57` mandatory backend endpoints wired)** — including `PATCH /api/v1/purchase-orders/{id}` (`FE-01`), newly wired and verified live against `origin/main` `989c6cb`.
- **Zero Backend or Database Files Modified**: Confirmed via `git status --short -- backend database` (empty output).

---

## 2. Confirmed Remaining Blockers Owned by Backend & Database Teams

| ID | Owner | Severity | Blocker Description | Required Action Before Public Cloud Submission |
|---|---|---|---|---|
| **BE-01** | Backend | `CRITICAL` | `application.properties:26` hardcodes `same-site=lax` and `SecurityConfig.java:36` supports only 1 CORS origin | Parameterize `SESSION_SAME_SITE=none` + `secure=true` for HTTPS cross-origin prod (or unified reverse proxy) + multi-origin CORS |
| **BE-02** | Backend | `CRITICAL` | No public HTTPS backend URL deployed | Deploy Spring Boot to HTTPS host, verify `/actuator/health -> 200 UP`, and share URL so frontend can build & deploy (`FE-07`) |
| **BE-03** | Backend | `CRITICAL` | Only `8` static unit tests (`ApiTest`, `StockRulesTest`); zero MockMvc/security/integration tests; no `.github/workflows/ci.yml` (`NFR-08`) | Add MockMvc RBAC/CSRF, service workflow, and concurrency tests + GitHub Actions CI |
| **BE-04** | Backend | `HIGH` | Lifecycle DB columns stay perpetually `NULL` (`submitted_at`, `approved_by`, `approved_at`, `rejection_reason`, `received_at`, `cancelled_at`, `last_login_at`, `assigned_by`) | Populate all lifecycle timestamps/actor IDs in service transactions |
| **BE-05** | Backend | `HIGH` | 3 of 5 MongoDB collections unused (`notifications`, `product_import_jobs`, `exchange_rate_snapshots`); `purchase_order_messages` write-only | Wire collections or formally document them as reserved schemas for defense transparency |
| **BE-06** | Backend | `HIGH` | External Gmail OAuth2 send untested in prod (`GMAIL_ENABLED=false` locally); no token cache, no error column, no retry endpoint | Verify real send to authorized test address, confirm OAuth publishing status, add error logging |
| **BE-07** | Backend | `MEDIUM` | Optional `expectedVersion` skipped when `null` on several `PATCH` services; `POST /purchase-orders` lacks `Idempotency-Key` | Require `expectedVersion` on updates & idempotency key on PO creation |
| **BE-08** | Backend | `MEDIUM` | Active `WO` can be saved with empty `warehouseIds: []` (violates `database/verify.sql`) | Enforce `warehouseIds.size() >= 1` for active `WO` server-side |
| **DB-01** | Database | `CRITICAL` | TiDB Cloud & MongoDB Atlas live validation pending (local MySQL 8.4 passes `22/22` `verify.sql`) | Apply schema/seed to TiDB Cloud (`tidb_enable_check_constraint=ON`), initialize Atlas, verify Spring Boot boots cleanly |
| **DB-02** | Database | `MEDIUM` | No backup & recovery runbook | Document TiDB Cloud snapshot & Atlas backup/restore procedure |

---

## 3. Clean Frontend-Only Release Plan

- **Stage ONLY frontend source, tests, and frontend/project documentation** (`frontend/lib/`, `frontend/test/`, `frontend/web/`, `frontend/pubspec.*`, `PROGRESS.md`, `README.md`, `DECISIONS_AND_TESTS.md`, and reviewed `docs/`).
- **Exclude**: `backend/`, `database/`, `.env`, `frontend/build/`, `frontend/.dart_tool/`, `frontend/coverage/`, temporary files, and credentials.
- **No commit, push, or merge** until explicit user approval of the reviewed diff.
