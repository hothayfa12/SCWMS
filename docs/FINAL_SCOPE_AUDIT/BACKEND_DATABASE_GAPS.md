# 07 — Backend & Database Gaps Affecting Overall Delivery

> **Ownership Boundary:** The items below belong strictly to the **Backend**, **Database**, or **Shared Team** owners (NOT the Frontend developer). Verified directly against `origin/main` (`989c6cb`) on `2026-12-24`.

---

## 1. Backend Team Gaps

| ID | Severity | Gap Description | Root Cause & Evidence | Acceptance Criteria |
|---|---|---|---|---|
| **BE-01** | `CRITICAL` | **Cross-origin production session cookies broken by `SameSite=Lax`** & single-origin CORS | `application.properties:26` hardcodes `same-site=lax` (not overridden in `application-prod.properties`); `SecurityConfig.java:36` accepts only 1 origin. | Parameterize `SESSION_SAME_SITE` (`none` + `secure=true` in prod) or deploy behind single reverse-proxy origin; support multi-origin CORS. |
| **BE-02** | `CRITICAL` | **No public HTTPS backend URL deployed** | Spring Boot runs locally on `:8070` only; blocks public frontend deployment. | Live `https://<backend>/actuator/health -> 200 UP` connected to TiDB Cloud & MongoDB Atlas. |
| **BE-03** | `CRITICAL` | **Severely insufficient backend test suite & missing GitHub Actions CI (`NFR-08`)** | Only 3 files (`8` static unit assertions in `ApiTest` + `StockRulesTest` + empty `contextLoads()`); zero `MockMvc`/security/service/concurrency tests; `.github/workflows/` absent; `Dockerfile:6` builds with `-DskipTests`. | Add MockMvc RBAC/CSRF tests, service workflow tests, concurrency tests, and `.github/workflows/ci.yml`. |
| **BE-04** | `HIGH` | **Lifecycle & audit DB columns remain perpetually `NULL`** | `PurchaseService` never sets `submitted_at`, `approved_by`, `approved_at`, `rejection_reason`, `received_at`, `cancelled_at` (so DB constraint `ck_purchase_orders_no_self_approval` is never exercised!); `AuthService.login` (`readOnly=true`) never updates `last_login_at`; `SalesService.cancel` never sets `cancelled_by`/`cancelled_at`; `EmployeeService.replace` never sets `assigned_by`. | Populate all lifecycle columns in service transactions and verify non-NULL values in MySQL. |
| **BE-05** | `HIGH` | **3 of 5 MongoDB collections completely unused (`0` Java references)** | `notifications`, `product_import_jobs`, and `exchange_rate_snapshots` are seeded only (`mongo-init.js`); `purchase_order_messages` is write-only (never read via REST). | Either wire `CsvImportService`/`CurrencyService`/`NotificationController` to MongoDB or formally document them as reserved schemas for defense transparency. |
| **BE-06** | `HIGH` | **Gmail OAuth production resilience & external verification** | `GMAIL_ENABLED=false` locally; no `access_token` cache; no `error_message` column on `purchase_email_dispatches`; no manual retry endpoint; risk of 7-day refresh token expiration if Google OAuth app is in "Testing" mode. | Verify live external send (`status: SENT` + `messageId` + Mongo sync), confirm Google OAuth publishing status, add error logging & controlled retry. |
| **BE-07** | `MEDIUM` | **Optional `expectedVersion` bypass on `PATCH` + missing `Idempotency-Key` on `POST /purchase-orders`** | `CatalogService:49`, `SupplierService:44`, `CustomerService:47`, `WarehouseService:41` skip lock check when `expectedVersion == null`. | Require `expectedVersion` on updates and `Idempotency-Key` on `POST /purchase-orders`. |
| **BE-08** | `MEDIUM` | **Active `WO` can be created/updated with empty `warehouseIds`** | `EmployeeService.create()/assign()` accepts `[]`, violating `database/verify.sql:127`. | Enforce `warehouseIds.size() >= 1` for active `WO` accounts. |
| **BE-09** | `MEDIUM` | **N+1 queries / full-table JVM loads & dead repositories** | `DashboardService`, `ReportService`, `ShipmentService.list()` load entire order tables and issue per-row queries; `20/23` `JpaRepository` interfaces unused; `0/7` SQL views used. | Optimize hot queries or formally document scale limits. |
| **BE-10** | `MEDIUM` | **`LoginLimiter` proxy IP collision** | In-memory IP-only `HashMap` without `forward-headers-strategy` in default/cloud profiles. | Enable forwarded headers behind proxy + per-account throttle. |

---

## 2. Database Team Gaps

| ID | Severity | Gap Description | Evidence | Acceptance Criteria |
|---|---|---|---|---|
| **DB-01** | `CRITICAL` | **TiDB Cloud & MongoDB Atlas live verification pending** | Local MySQL 8.4 (`verify.sql` = `22/22` zero problems) & local MongoDB 8.0 pass, but TiDB Cloud (`tidb_enable_check_constraint=ON`, `utf8mb4_0900_ai_ci`, `ddl-auto=validate`) and Atlas (`SCWMS_SKIP_DEMO=true mongo-init.js`, IP allowlist) are **NOT TESTED**. | Apply `schema.sql` + clean `seed.sql` on TiDB Cloud, verify `verify.sql = 0`, initialize Atlas with `mongo-init.js`, confirm Spring Boot boots cleanly. |
| **DB-02** | `MEDIUM` | **No backup & recovery runbook** | Missing from `database/` documentation. | Document TiDB Cloud snapshot & MongoDB Atlas backup/restore procedure. |
| **DB-03** | `LOW` | **7 SQL views & `shipments.carrier` column unused by backend** | Confirmed `0` backend references. | Align documentation with Backend so report accurately distinguishes BI/analytics views from API queries. |

---

## 3. Shared Team Decisions Required (`DECISIONS_AND_TESTS.md` Missing)

1. Formally record team sign-off on deferred `SRS §6` items (`FR-X01` PDF/inbound replies, `FR-X03`–`FR-X07` returns/transfers/stocktaking/replenishment, `FR-X09` notifications) to close the gap noted in `BRD.md:71`.
2. Approve static frontend hosting provider (Cloudflare Pages, Netlify, or Vercel) once the public HTTPS backend URL is ready.
3. Decide whether `PATCH /purchase-orders/{id}` (Edit PO), `POST /products/import` (CSV Import), and `GET /exchange-rates` (FX comparison) will be wired in the frontend before Jan 7 or formally deferred.
