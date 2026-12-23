# SCWMS — Final SRS & BRD Requirements Coverage Matrix

> **Classifications**: `PASS` (verified with live/automated evidence), `FAIL` (broken), `NOT TESTED` (implemented/configurable but not verified in this environment), `BACKEND UNSUPPORTED` (out of scope or not exposed by current Spring Boot backend).

## 1. Core Functional Requirements (`SRS.md §2` & `BRD.md §3`)

| FR / BR ID | Requirement | Classification | Evidence |
|---|---|---|---|
| `FR-A01` / `BR-01` | Email/password login, HttpOnly session cookie, CSRF, RBAC/scope return | **PASS** | Live `e2e_phase4/5/6`, Browser QA, `core_test.dart` |
| `FR-A02` / `BR-01` | Logout, profile view/edit, password change + forced first-login change | **PASS** | Live Browser QA (`S25`, `S25-Dialog`, `403 PASSWORD_CHANGE_REQUIRED`) |
| `FR-D01` / `BR-02` | Dynamic role-specific Dashboards (`ADMIN`, `PO`, `WO`, `SO`) | **PASS** | Live `GET /api/v1/dashboard?period=MONTH` across roles |
| `FR-P01` / `BR-03` | Products list, search, filter, pagination, details, unique SKU | **PASS** | Live `POST/GET /api/v1/products`, `phase3_test.dart` |
| `FR-P02` / `BR-03` | PO manages Products, Categories, Units; blocks delete of referenced items | **PASS** | Live seeded Categories/Units + `S03`/`S03-Dialog` |
| `FR-SU01` / `BR-04` | Suppliers CRUD, contact details, status, PO history | **PASS** | Live `POST/GET /api/v1/suppliers`, `S05`/`S06` |
| `FR-SU02` / `BR-04` | Supplier-Product offer linking (price, currency, lead time) | **PASS** | `S06` Offer Dialog + `phase3_test.dart` |
| `FR-PO01` / `BR-05` | Purchase Orders list, details, create draft, server-computed totals | **PASS** | Live `e2e_phase4_live.py` (`PO-2026-9A12E80D677B449E`) |
| `FR-PO02` / `BR-05` | Submit, ADMIN approve/reject (non-creator), rejection reason | **PASS** | Live `e2e_phase4_live.py` (`403` PO self-approve, ADMIN approve) |
| `FR-PO03` / `BR-05` | Supplier confirmation, ETA, mark-in-transit (no auto stock increase) | **PASS** | Live `e2e_phase4_live.py` (`CONFIRMED` → `IN_TRANSIT`) |
| `FR-PO04` / `BR-05` | WO goods receipt (accepted + damaged), atomic stock & movement update | **PASS** | Live `e2e_phase4_live.py` (`28` accepted, `2` damaged, idempotent replay) |
| `FR-PO05` / `BR-05` | Administrative payment status (`UNPAID`/`PARTIAL`/`PAID`) | **PASS** | `S09` Payment Dialog + `phase4_test.dart` |
| `FR-W01` / `BR-06` | Warehouses list/details, ADMIN create/edit & assign employees | **PASS** | Live `Central Hub` (`WH-001`) + `PUT /employees/{id}/warehouses` |
| `FR-I01` / `BR-07` | Inventory balances (`usable`, `reserved`, `available`, `incoming`, `damaged`) | **PASS** | Live `S13` Browser QA (`18 / 2 / 16 / 0 / 2`) |
| `FR-I02` / `BR-07` | Read-only Stock Movements audit trail; no direct balance edit | **PASS** | Live `S14` Browser QA (`PURCHASE_RECEIPT`, `RESERVE`, `RELEASE`, `SALE_DISPATCH`) |
| `FR-C01` / `BR-08` | Customers CRUD, multiple delivery addresses, order history | **PASS** | Live `e2e_phase5_live.py` + Browser QA (`S15`, `S16`) |
| `FR-SO01` / `BR-09` | Create Sales Order, atomic stock reservation, reject overbooking | **PASS** | Live `e2e_phase5_live.py` (`201 RESERVED`, `409 INSUFFICIENT_STOCK`) |
| `FR-SO02` / `BR-09` | Sales Order details, cancel before dispatch & release reservation | **PASS** | Live `e2e_phase5_live.py` (`200 CANCELLED`, reservation released) |
| `FR-SH01` / `BR-10` | Shipments list/details, `prepare` → `dispatch` → `deliver` | **PASS** | Live `e2e_phase5_live.py` + Browser QA (`S20`, `S21`) |
| `FR-SH02` / `BR-10` | Deduct usable once at Dispatch; zero double deduction at Delivery | **PASS** | Live `e2e_phase5_live.py` + MySQL `inventory_balances` check |
| `FR-R01` / `BR-11` | Role-scoped Inventory/Sales/Procurement Reports + CSV Export | **PASS** | Live `e2e_phase6_live.py` + Browser QA (`S22`, CSV `200 OK`) |
| `FR-U01` / `BR-12` | ADMIN Employee CRUD, fixed roles, warehouse assignment, disable | **PASS** | Live `e2e_phase6_live.py` + Browser QA (`S23`, `S23-Dialog`) |
| `FR-U02` / `BR-12` | ADMIN-only read-only Audit Log with filters & pagination | **PASS** | Live `e2e_phase6_live.py` + Browser QA (`S24`, 30+ entries) |

---

## 2. Non-Negotiable Business Rules (`BRD.md §5`)

| Rule | Description | Classification | Evidence |
|---|---|---|---|
| `RULE-01` – `RULE-10` | Stock formula (`Available = Usable − Reserved`), no negative/double-deduction, RBAC server enforcement, no self-approval, administrative payment only | **PASS** | Verified end-to-end in MySQL 8.4 + Spring Boot `StockRulesTest` (4/4) + Live E2E scripts |

---

## 3. Non-Functional Requirements (`SRS.md §5`)

| NFR ID | Description | Classification | Evidence |
|---|---|---|---|
| `NFR-01` | Secrets via env vars, hashed passwords, zero secrets in logs/frontend | **PASS** | 0 secret scan hits in `lib/`, `test/`, `build/web/main.dart.js`; `.env` gitignored |
| `NFR-02` | Server-side RBAC & warehouse scope on every request | **PASS** | Live `401`/`403` + `#/forbidden` verified across all 4 roles |
| `NFR-03` | Atomic transactions, optimistic locking (`expectedVersion`), idempotency | **PASS** | `409 VERSION_CONFLICT`, `409 INSUFFICIENT_STOCK`, idempotent replays verified |
| `NFR-04` | Server-side pagination/filters (`size <= 100`) | **PASS** | Verified across all list endpoints & Browser QA |
| `NFR-05` | Unified JSON error handling without stack traces | **PASS** | `GlobalErrors.java` + `ApiFailure` + `ErrorStateBanner` |
| `NFR-06` | Immutable Audit Log with server-derived actor identity | **PASS** | 33 persisted `audit_events` rows in MySQL 8.4 |
| `NFR-07` | Responsive Flutter Web (`1440/1280/1024/768/390`), all UI states | **PASS** | All 5 viewports verified live in Chrome |
| `NFR-08` | Unit/Integration/Security tests | **PASS** | 26/26 Flutter tests + 9/9 Maven tests + 3 Live E2E scripts |
| `NFR-09` | External Gmail/Exchange-Rate providers | **NOT TESTED** | `GMAIL_ENABLED=false` locally (requires OAuth2 creds) |

---

## 4. Conditional PRD Requirements (`SRS.md §6`)

| ID | Feature | Classification | Notes |
|---|---|---|---|
| `FR-X01` | Auto PDF & Gmail OAuth2 | **NOT TESTED** | Disabled locally (`GMAIL_ENABLED=false`); backend scheduling enabled in `989c6cb` |
| `FR-X02` | Multi-currency exchange rate comparison | **BACKEND UNSUPPORTED** | Backend enforces `USD` on PO/SO |
| `FR-X03` | Partial receipt / Purchase returns | **PASS** (Partial receipt) / **BACKEND UNSUPPORTED** (Purchase returns) | Partial receipt supported in `S12`; returns endpoint not implemented |
| `FR-X04` | Sales returns | **BACKEND UNSUPPORTED** | Not exposed by backend |
| `FR-X05` | Inter-warehouse transfers | **BACKEND UNSUPPORTED** | Not exposed by backend |
| `FR-X06` | Stocktaking & manual adjustments | **BACKEND UNSUPPORTED** | Not exposed by backend |
| `FR-X07` | Automated replenishment suggestions | **BACKEND UNSUPPORTED** | Not exposed by backend |
| `FR-X08` | Reports CSV Export / Product CSV Import | **PASS** (Reports CSV Export with OWASP formula neutralization) / **NOT TESTED** (Product CSV Import UI not in 35 approved screens) | Verified live `200 OK` CSV download + `CsvExport.java` injection guard |
| `FR-X09` | Account Preferences in MongoDB | **PASS** | Verified live `GET/PUT /api/v1/me/preferences` in MongoDB 8.0 |
