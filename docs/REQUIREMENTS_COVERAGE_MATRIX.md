# SCWMS — Final SRS & BRD Requirements Coverage Matrix

> **Last Verified:** `2026-12-24` (`USE_FIXTURES=false`, branch `feature/flutter-frontend` against `origin/main` `989c6cb`)
> **Classifications**: `PASS` (verified with fresh `2026-12-24` live/automated evidence) | `PARTIAL` | `FAIL` | `BLOCKED` | `NOT TESTED` | `BACKEND UNSUPPORTED`

---

## 1. Core Mandatory Functional Requirements (`SRS.md §2` & `BRD.md §3`)

| FR / BR ID | Requirement | Classification | Fresh `2026-12-24` Evidence |
|---|---|---|---|
| `FR-A01` / `BR-01` | Email/password login, HttpOnly session cookie, CSRF, RBAC/scope return | **PASS** | Live 4-role Chrome Playwright + API E2E + `core_test.dart` |
| `FR-A02` / `BR-01` | Logout, profile view/edit, password change + forced first-login change | **PASS** | Live Chrome `S01-Force` rotation, `S25` Profile save + reload persistence, `S25-Dialog`, real UI Sign Out (`401` post-logout) |
| `FR-D01` / `BR-02` | Dynamic role-specific Dashboards (`ADMIN`, `PO`, `WO`, `SO`) + live charts | **PASS** | Live Chrome `S02`, `S02-PO` (post-fix unclipped table), `S02-WO` (masked financials), `S02-SO` |
| `FR-P01` / `BR-03` | Products list, search, filter, sort, pagination, details, unique SKU | **PASS** | Live Chrome `S03`, `S04`, `S03-Dialog` + `phase3_test.dart` |
| `FR-P02` / `BR-03` | PO manages Products, Categories, Units; FK delete guard | **PASS** | Live API `POST/PATCH/DELETE` Categories & Units (`201/200/204`) + live Chrome Categories/Units tabs |
| `FR-SU01` / `BR-04` | Suppliers CRUD, contact details, status, PO history | **PASS** | Live Chrome `S05`, `S05-Dialog`, `S06` + `account_and_dialogs_test.dart` |
| `FR-SU02` / `BR-04` | Supplier-Product offer linking (price, currency, lead time) | **PASS** | Live API `POST/PATCH/DELETE /suppliers/1/products` (`201/200/204`) + `phase3_test.dart` |
| `FR-PO01` / `BR-05` | Purchase Orders list, details, create draft, server-computed totals | **PASS** | Live Chrome `S07`, `S08`, `S09` + live API E2E |
| `FR-PO02` / `BR-05` | Submit, ADMIN approve/reject (non-creator), Revise, **Edit PO (Draft & post-approval reset to DRAFT)** | **PASS** | **FE-01 RESOLVED:** Live Chrome `S09 Edit Order` → `S08 Edit Mode` on Draft & Approved PO #11 (warning banner + reset to `DRAFT`), live API rejected→revise→edit→submit→approve + `403` ADMIN/WO/SO + `409 VERSION_CONFLICT` + `purchase_order_edit_test.dart` (6/6) |
| `FR-PO03` / `BR-05` | Supplier confirmation, ETA, mark-in-transit (no auto stock increase) | **PASS** | Live API PO #9 (`CONFIRMED` → `IN_TRANSIT`, zero premature stock change) |
| `FR-PO04` / `BR-05` | WO goods receipt (partial + accepted + damaged), atomic stock & movement update | **PASS** | Live API PO #9 Receipt #1 (`4` acc + `1` dmg + idempotent replay) + Receipt #2 (`1` acc → `RECEIVED`) + over-receipt `409` |
| `FR-PO05` / `BR-05` | Administrative payment status (`UNPAID`/`PARTIAL`/`PAID`) | **PASS** | Live API `PATCH /purchase-orders/14/payment` (`PARTIAL`, `200`) + `S09` Payment Dialog |
| `FR-W01` / `BR-06` | Warehouses list/details, ADMIN create/edit & assign employees | **PASS** | Live API `POST/PATCH /warehouses` (`201/200`) + `PUT /employees/{id}/warehouses` (`200`) + live Chrome `S10`, `S10-Dialog`, `S11`, `S11-Dialog` |
| `FR-I01` / `BR-07` | Read-only Inventory balances (`usable`, `reserved`, `available`, `incoming`, `damaged`) | **PASS** | Live Chrome `S13` + exact MySQL balance reconciliation (`7→12→10→12→9`, `1→2` damaged) |
| `FR-I02` / `BR-07` | Append-only Stock Movements audit trail; no direct balance edit | **PASS** | Live Chrome `S14` + `13` ledger rows + `SO` blocked `403` |
| `FR-C01` / `BR-08` | Customers CRUD, multiple delivery addresses, order history | **PASS** | Live Chrome `S15`, `S15-Dialog`, `S16` + live Customer #5 + `account_and_dialogs_test.dart` |
| `FR-SO01` / `BR-09` | Create Sales Order, atomic stock reservation, reject overbooking | **PASS** | Live Chrome `S17`, `S18` + live `201 RESERVED` & `409 INSUFFICIENT_STOCK` |
| `FR-SO02` / `BR-09` | Sales Order details, cancel before dispatch & single reservation release | **PASS** | Live Chrome `S19` + live SO #1 cancel (`reserved: 2→0`, `available: 10→12`) |
| `FR-SH01` / `BR-10` | Shipments list/details, `prepare` → `dispatch` → `deliver` | **PASS** | Live Chrome `S20`, `S21` + live Shipment #7 full lifecycle |
| `FR-SH02` / `BR-10` | Deduct usable once at Dispatch; zero double deduction at Delivery | **PASS** | Live Shipment #7 (`usable: 12→9` at dispatch, `9` unchanged at delivery; duplicate dispatch `409`) |
| `FR-R01` / `BR-11` | Role-scoped Inventory/Sales/Procurement Reports + separate by-unit KPIs + CSV Export | **PASS** | Live Chrome `S22` (`9 Pack · 18 Piece`, no cross-unit sum) + live CSV export (`200 OK`, `709 bytes`) |
| `FR-U01` / `BR-12` | ADMIN Employee CRUD, fixed roles, warehouse assignment, disable | **PASS** | Live Chrome `S23`, `S23-Dialog` + live Employee Create/Assign/Disable |
| `FR-U02` / `BR-12` | ADMIN-only read-only Audit Log with filters & pagination | **PASS** | Live Chrome `S24` + `99+` audit events + PO/WO/SO blocked `403` |
| **University Settings** | `>= 3` working personalization options (`Theme`, `Page Size`, `Table Density`) | **PASS** | Live Chrome `S25` Security tab: Dark Mode & Page Size persisted in MongoDB across reload; Table Density clearly labeled local UI session setting |
| **Public Cloud Deployment** | Hosted HTTPS frontend linked to public HTTPS backend | **BLOCKED** | Externally blocked by `BE-01` (`SameSite=Lax`), `BE-02` (no public backend URL), and `DB-01` (TiDB/Atlas pending) |

---

## 2. Non-Negotiable Business Rules (`BRD.md §5`) & NFRs (`SRS.md §5`)

| ID | Description | Classification | Fresh `2026-12-24` Evidence |
|---|---|---|---|
| `RULE-01`–`RULE-10` | Stock invariants, RBAC, no self-approval, administrative payment only | **PASS** | Post-QA `database/verify.sql` = **`22 / 22` checks = `0` problems** |
| `NFR-01` | Secrets via env vars, zero secrets in frontend/docs/ZIP | **PASS** | Automated secret scan = `0` hits; `.env` gitignored |
| `NFR-02` | Server-side RBAC & warehouse scope on every request | **PASS** | Live `401`/`403`/`404` + Chrome `#/forbidden` across all 4 roles |
| `NFR-03` | Atomic transactions, `expectedVersion` (`409`), `Idempotency-Key` | **PASS** | Verified live on PO Edit, Receipts, Shipments, and `purchase_order_edit_test.dart` |
| `NFR-04` / `NFR-05` | Server pagination/filters + unified JSON error handling | **PASS** | Verified across all list views and `ApiFailure` error banners |
| `NFR-06` | Immutable Audit Log | **PASS** | `99+` live persisted `audit_events` in MySQL |
| `NFR-07` | Responsive Flutter Web (`1920`, `1440`, `1280`, `1024`, `768`, `390`, `360px`) | **PASS** | All 7 viewports verified live in real Chrome with **`0px` horizontal overflow** |
| `NFR-08` | Unit/Integration/Security tests + CI | **PARTIAL** | Frontend **PASS** (`44/44` tests, `~61%` measured LCOV, live Chrome + API E2E); Backend **PARTIAL/FAIL** (`8` static unit tests only, no GitHub Actions CI — `BE-03`) |
| `NFR-09` | External Gmail/Exchange-Rate providers | **NOT TESTED** | `GMAIL_ENABLED=false` locally (`BE-06`) |

---

## 3. Conditional PRD Requirements (`SRS.md §6`)

| ID | Feature | Classification | Notes |
|---|---|---|---|
| `FR-X01` | Auto PDF & Gmail OAuth2 | **PARTIAL / NOT TESTED** | Email log tab (`S09`) wired; PDF generation unsupported; live Gmail send untested locally (`BE-06`) |
| `FR-X02` | Multi-currency FX comparison | **PARTIAL (Deferred UI)** | Backend `GET /exchange-rates` exists; UI intentionally deferred in `agent.md:71` |
| `FR-X03` | Partial receipt / Purchase returns | **PASS** (Partial receipt) / **BACKEND UNSUPPORTED** (Returns) | Partial receipt live-verified; returns not implemented in backend |
| `FR-X04`–`FR-X07` | Sales returns, transfers, stocktaking, replenishment | **BACKEND UNSUPPORTED** | Explicitly excluded from MVP (`backend/docs/INTEGRATION.md:6`) |
| `FR-X08` | Report CSV Export / Product CSV Import | **PASS** (Report CSV) / **DEFERRED** (Product Import UI) | Report CSV verified live (`200 OK`); Product Import UI deferred in `agent.md:72` |
| `FR-X09` | User Preferences / Notifications | **PASS** (Preferences) / **BACKEND UNSUPPORTED** (Notifications) | MongoDB `user_preferences` live-verified; `notifications` collection has `0` Java references (`BE-05`) |
