# SCWMS — Scope Decisions, Deferred Features & Verified Test Register

> **Created:** `2026-12-24` | **Branch:** `feature/flutter-frontend` (`origin/main` `989c6cb`)
> **Honesty Rule:** This document records ONLY verifiable facts from repository documents and freshly executed tests. **No historical team or instructor approvals are fabricated.** Items lacking formal written sign-off are explicitly listed in §5 as **Pending Approval**.

---

## 1. Mandatory Project Scope (Source of Truth: `SCWMS_PRD_SRS_v1.0.pdf`, `BRD.md`, `SRS.md`, `SCREEN_MANIFEST.json`)

| Scope Area | Documentary Source | Owner | Status (`2026-12-24`) |
|---|---|---|---|
| All 4 user roles (`ADMIN`, `PO`, `WO`, `SO`) in one Flutter Web application | `PRD/SRS PDF pp. 3, 8–10`, `BRD.md §2`, `SCREEN_MANIFEST.json` | Frontend + Backend | **IMPLEMENTED & VERIFIED** |
| All 35 approved Stitch screens & dialogs (`S01`–`S25`, 4 role dashboards) | `SCWMS_DESIGN_HANDOFF/SCREEN_MANIFEST.json` | Frontend | **35 / 35 PASS** |
| Authentication, HttpOnly Session Cookies, CSRF, Forced First-Login Password Change, RBAC, Warehouse Scope | `SRS FR-A01..A02`, `NFR-02` | Frontend + Backend | **PASS** (Live Chrome + API) |
| Master Data: Products, Categories, Units, Suppliers, Supplier Offers, Warehouses, Employees | `SRS FR-P01..P02`, `FR-SU01..SU02`, `FR-W01`, `FR-U01` | Frontend + Backend | **PASS** (Live Chrome + API) |
| Procurement & Receiving: Create, **Edit (`PATCH /purchase-orders/{id}`)**, Submit, Non-Creator Approve/Reject, Revise, Confirm, In-Transit, Partial & Damaged Receipt, Payment Status | `SRS FR-PO01..PO05` | Frontend + Backend | **PASS** (`FE-01` resolved & verified live) |
| Inventory & Append-Only Stock Movements (`Available = Usable - Reserved`) | `SRS FR-I01..I02`, `BRD RULE-01..06` | Frontend + Backend + DB | **PASS** (`verify.sql 22/22 = 0`) |
| Sales & Shipments: Customers + Multi-Address, Atomic Reservation, Overbooking Guard, Cancel Release, Prepare → Dispatch → Deliver (Zero Double Deduction) | `SRS FR-C01`, `FR-SO01..SO02`, `FR-SH01..SH02` | Frontend + Backend | **PASS** (Live Chrome + API) |
| Role-Scoped Reports (By-Unit Inventory KPIs + CSV Export) & ADMIN Audit Log | `SRS FR-R01`, `FR-U02` | Frontend + Backend | **PASS** (Live Chrome + API) |
| Responsive Web (`1920`–`360px`), Dashboard Charts, Form Validation, `>= 3` Working Settings (`Theme`, `Page Size`, `Table Density`) | University Rubric, `NFR-07` | Frontend | **PASS** (Live Chrome 7/7 viewports = `0px` overflow) |
| Public Cloud HTTPS Deployment (Frontend + Backend + TiDB Cloud + MongoDB Atlas) | University Delivery Target | Shared (Blocked on Backend/DB) | **BLOCKED** (`BE-01`, `BE-02`, `DB-01`, `FE-07`) |

---

## 2. Conditional Requirements (`SRS.md §6 / FR-X01..X09`)

| ID | Feature | Current Implementation Status | Backend Support | Frontend Support | Classification |
|---|---|---|---|---|---|
| `FR-X01` | PO Correspondence / Gmail OAuth2 / PDF | Outbound Gmail queue + Email Log tab (`S09`) wired; PDF generation absent | Partial (queue exists; external Gmail untested; no PDF) | Email Log tab wired | **PARTIAL / NOT TESTED** |
| `FR-X02` | Multi-currency Exchange Rates & Offer FX Quote | Backend `GET /exchange-rates` & FX conversion implemented; PO UI kept in USD | Implemented | Intentionally deferred (`agent.md:71`) | **DEFERRED (UI)** |
| `FR-X03a` | Partial Goods Receiving | Fully supported end-to-end (`S12` + `S09` Receipts tab) | Implemented | Implemented & Live-Verified | **PASS** |
| `FR-X03b` | Purchase Returns | Not implemented | Unsupported (`INTEGRATION.md:6`) | Not implemented | **DEFERRED / UNSUPPORTED** |
| `FR-X04` | Sales Returns | Not implemented | Unsupported (`INTEGRATION.md:6`) | Not implemented | **DEFERRED / UNSUPPORTED** |
| `FR-X05` | Inter-Warehouse Transfers | Not implemented | Unsupported (`INTEGRATION.md:6`) | Not implemented | **DEFERRED / UNSUPPORTED** |
| `FR-X06` | Stocktaking & Manual Adjustments | Not implemented | Unsupported (`INTEGRATION.md:6`) | Not implemented | **DEFERRED / UNSUPPORTED** |
| `FR-X07` | Automated Replenishment Suggestions | Not implemented | Unsupported (`INTEGRATION.md:6`) | Not implemented | **DEFERRED / UNSUPPORTED** |
| `FR-X08a` | Report CSV Export | Fully supported with OWASP formula neutralization | Implemented | Implemented & Live-Verified | **PASS** |
| `FR-X08b` | Bulk Product CSV Import | Backend `POST /products/import` implemented; UI not in 35 Stitch screens | Implemented | Intentionally deferred (`agent.md:72`) | **DEFERRED (UI)** |
| `FR-X09a` | User Preferences (`Theme`, `Page Size`) in MongoDB | Fully supported & persisted across reloads | Implemented | Implemented & Live-Verified | **PASS** |
| `FR-X09b` | In-App Notifications | MongoDB collection seeded only (`0` Java references) | Unsupported (`BE-05`) | Not faked in UI | **BACKEND UNSUPPORTED** |

---

## 3. Verified Test Evidence Register (`2026-12-24`)

| Test Suite | Target / Mode | Actual Measured Result (`2026-12-24`) | Status |
|---|---|---|---|
| `flutter analyze` | `frontend/` (`Flutter 3.29.1`, `Dart 3.7.0`) | `No issues found!` (`exit=0`) | **PASS** |
| `flutter test --no-pub --coverage` | All 9 Dart test files | **44 / 44 tests passed** (`exit=0`) | **PASS** |
| Actual Measured Code Coverage (`lcov.info`) | `67` Dart files under `frontend/lib/` | Recorded verbatim in `docs/FINAL_FRONTEND_COMPLETION/ACTUAL_CODE_COVERAGE.md` (`~61%+` lines hit) | **MEASURED** |
| `flutter build web --no-pub --pwa-strategy=none` | Production build (`USE_FIXTURES=false`) | `√ Built build\web` (`exit=0`, zero `CupertinoIcons` warnings) | **PASS** |
| Backend Maven Unit Tests | `ApiTest`, `StockRulesTest` | `8 / 8 passed` (`exit=0`; coverage gap logged as `BE-03`) | **PASS** *(low coverage)* |
| Live API E2E (`fresh_scope_audit_live_20261224.py` + `phase3_live_api_full_e2e.py`) | Real Spring Boot `:8070` + MySQL 8.4 + MongoDB 8.0 | 4-role RBAC (`403`/`404`), FE-01 PO Edit (Draft + Approved reset + `409` + `403`), Cat/Unit/Offer/Warehouse CRUD, Forced Password, Profile & Preferences persistence, Partial/Damaged Receiving, Sales Reserve/Cancel, Shipment Dispatch/Deliver, CSV Export | **PASS** |
| Real Chrome Playwright Live Browser QA (`phase2_playwright_live_qa.py` + `phase2_playwright_deep_verify.py`) | Real Chrome on `http://localhost:8072` (`USE_FIXTURES=false`) | 0 page errors, 0 unexpected HTTP errors, 0 overflows across all 7 widths (`1920`–`360px`), 20 fresh screenshots, FE-01 UI Draft & Approved reset, S01-Force UI, Profile/Dark Mode reload persistence, UI Sign Out | **PASS** |
| MySQL Integrity Verification (`database/verify.sql`) | Post-E2E live Docker MySQL 8.4 | **22 / 22 invariant checks = `0` problems** | **PASS** |

---

## 4. Remaining Backend & Database Blockers
See [docs/TEAM_INTEGRATION_GAPS.md](docs/TEAM_INTEGRATION_GAPS.md) and [docs/FINAL_FRONTEND_COMPLETION/REMAINING_TEAM_BLOCKERS.md](docs/FINAL_FRONTEND_COMPLETION/REMAINING_TEAM_BLOCKERS.md) (`BE-01`–`BE-08`, `DB-01`–`DB-02`).

---

## 5. Decisions Explicitly Awaiting Team or Instructor Approval (No Prior Written Sign-Off Exists)

1. **Formal Scope Sign-Off on Deferred `SRS §6` Features**: Confirm in writing with the project team and course instructor that Purchase/Sales Returns, Warehouse Transfers, Stocktaking, Replenishment Suggestions, PO PDF generation, In-App Notifications, Bulk Product CSV Import UI, and Multi-Currency FX UI remain officially out-of-scope for the January 7, 2027 MVP submission.
2. **Static Frontend Hosting Provider**: Approve Cloudflare Pages, Netlify, or Vercel for deploying `frontend/build/web` once Backend provides a public HTTPS URL (`BE-02`) and fixes cross-origin session cookies (`BE-01`).
3. **Final PR Merge Order**: Approve committing and pushing `feature/flutter-frontend`, opening the final Pull Request targeting `main`, and merging only after reviewing the clean frontend-only diff.
