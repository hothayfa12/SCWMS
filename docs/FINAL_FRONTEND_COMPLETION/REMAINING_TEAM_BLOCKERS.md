# 09 — Remaining Team Blockers (Non-Frontend Ownership)

> **Audit Date:** `2026-12-24` | **Scope:** Strictly Backend, Database, and Shared Team items outside the Frontend developer's ownership.

---

## 1. Critical Blockers Preventing Public Cloud Deployment (Must Resolve Before Jan 7, 2027)

| ID | Owner | Severity | Exact Blocker | Acceptance Criteria |
|---|---|---|---|---|
| **BE-01** | **Backend** | `CRITICAL` | `application.properties:26` hardcodes `same-site=lax` (not overridden in `application-prod.properties`); `SecurityConfig.java:36` accepts only a single CORS origin. Cross-origin HTTPS session cookies will fail in production. | Configure `SESSION_SAME_SITE=none` + `secure=true` in production (or serve frontend + backend behind one HTTPS domain) and support production `FRONTEND_ORIGIN`. |
| **BE-02** | **Backend** | `CRITICAL` | No publicly accessible HTTPS backend URL exists yet. | Deploy Spring Boot to HTTPS host with `GET https://<backend>/actuator/health -> 200 UP` connected to TiDB Cloud & MongoDB Atlas. |
| **DB-01** | **Database** | `CRITICAL` | TiDB Cloud (`tidb_enable_check_constraint=ON`, `utf8mb4_0900_ai_ci`, `ddl-auto=validate`) and MongoDB Atlas (`mongo-init.js`, IP allowlist) remain untested live (local Docker MySQL 8.4 passes `22/22` `verify.sql`). | Apply `schema.sql` + clean seed on TiDB Cloud (`verify.sql = 0`), initialize Atlas, verify Spring Boot connects and boots cleanly. |
| **FE-07** | **Frontend** *(Externally Blocked)* | `CRITICAL` | Public HTTPS frontend deployment cannot execute until `BE-01`, `BE-02`, and `DB-01` are live. | Build with `--dart-define=API_BASE_URL=https://<backend>`, deploy to approved static host (Cloudflare Pages / Netlify / Vercel), and run clean-browser smoke test. |

---

## 2. High / Medium Backend & Database Quality Gaps

| ID | Owner | Severity | Summary |
|---|---|---|---|
| **BE-03** | Backend | `CRITICAL` | Only `8` static unit tests (`ApiTest`, `StockRulesTest`); zero MockMvc/RBAC/concurrency tests; no GitHub Actions CI (`NFR-08`). |
| **BE-04** | Backend | `HIGH` | Lifecycle columns (`submitted_at`, `approved_by`, `approved_at`, `rejection_reason`, `received_at`, `cancelled_at`, `last_login_at`, `assigned_by`) remain `NULL` in MySQL. |
| **BE-05** | Backend | `HIGH` | 3 of 5 MongoDB collections (`notifications`, `product_import_jobs`, `exchange_rate_snapshots`) have `0` Java references; `purchase_order_messages` is write-only. |
| **BE-06** | Backend | `HIGH` | External Gmail OAuth2 sending untested (`GMAIL_ENABLED=false` locally); no token cache, error logging column, or retry endpoint. |
| **BE-07 / BE-08** | Backend | `MEDIUM` | Optional `expectedVersion` bypass when `null` on some `PATCH` services; active `WO` allowed with empty `warehouseIds: []` via direct API. |
| **DB-02** | Database | `MEDIUM` | Missing cloud backup & recovery runbook. |

---

## 3. Shared Team / Instructor Approvals Needed
1. Written sign-off on deferred `SRS §6` conditional features (`DECISIONS_AND_TESTS.md §5`).
2. Approval of static frontend hosting provider (Cloudflare Pages / Netlify / Vercel).
