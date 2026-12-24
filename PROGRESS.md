# SCWMS — Persistent Progress Tracker

- **Last Updated**: `2026-12-24`
- **Current Status**: **ALL MANDATORY FRONTEND PHASES & FINAL REPAIRS COMPLETE (`FE-01`, `FE-02`, `FE-03` RESOLVED)** — Ready for Final Diff Review before Git Commit/Push/PR
- **Active Branch**: `feature/flutter-frontend` (`HEAD: 88c4c44` + reviewed local frontend completion edits; `origin/main` is at `989c6cb`, PR #3 merged; `0` backend or database source files modified; `.env` & `build/` gitignored)

---

## 1. UI & Mandatory Frontend Progress (**35 / 35 Screens — 100% UI · 100% Mandatory Local Frontend**)

| Phase | Screens & Key Capabilities | Count | Status (`2026-12-24`) |
|---|---|---|---|
| **Phase 2 — Auth, Shell & Dashboards** | `S01`, `S01-Force` (Forced Password Change), `S02`, `S02-PO`, `S02-WO`, `S02-SO`, `S25` (+ MongoDB Preferences & Dark Mode), `S25-Dialog` | 7 / 7 | **PASS** (Live Chrome + API Verified) |
| **Phase 3 — Master Data** | `S03` (+ Categories/Units tabs & CRUD), `S03-Dialog`, `S04`, `S05`, `S05-Dialog`, `S06` (+ Supplier Offer CRUD), `S10` (+ Warehouse Create/Edit), `S11`, `S11-Dialog` | 9 / 9 | **PASS** (Live Chrome + API Verified) |
| **Phase 4 — Procurement, Receiving & Inventory** | `S07`, `S08` (**Create + Edit Mode `FE-01`**), `S09` (**`Edit Order`**, Submit, Approve, Reject, Revise, Confirm, In-Transit, Payment, Cancel, Email Log), `S09-Dialog`, `S12`, `S13`, `S14` | 7 / 7 | **PASS** (Live Chrome + API Verified) |
| **Phase 5 — Customers, Sales & Shipments** | `S15`, `S15-Dialog`, `S16`, `S17`, `S18`, `S19`, `S20`, `S21` | 8 / 8 | **PASS** (Live Chrome + API Verified) |
| **Phase 6 — Reports, Employees & Audit** | `S22` (+ Separate By-Unit Inventory KPIs + CSV Export), `S23`, `S23-Dialog`, `S24` | 4 / 4 | **PASS** (Live Chrome + API Verified) |
| **TOTAL** | **All 35 Approved SCWMS Screens + Mandatory `FE-01` PO Editing** | **35 / 35** | **100% Mandatory Local Frontend Complete** |

---

## 2. Live API & Database Integration (`USE_FIXTURES=false`, `2026-12-24`)

- **Backend**: Spring Boot `4.0.10` (`origin/main` `989c6cb`) on `http://localhost:8070` (`GET /actuator/health` → `200 UP`, Maven unit tests `8/8 PASS`).
- **Frontend**: Flutter Web production build (`Flutter 3.29.1`, `Dart 3.7.0`) on `http://localhost:8072` (`--pwa-strategy=none --dart-define=API_BASE_URL=http://localhost:8070`).
- **Endpoint Coverage**: **`57 / 57` mandatory backend endpoints wired (100% mandatory)**; `58 / 61` total implemented backend endpoints wired (`95.1%`; only 3 deferred optional endpoints remain unwired: `POST /products/import`, `GET /exchange-rates`, `GET /integrations/status`).
- **MySQL 8.4 (`scwms-mysql-1`)**: Post-QA `database/verify.sql` → **22 / 22 invariant checks = `0` problems**.
- **MongoDB 8.0 (`scwms-mongodb-1`)**: `user_preferences` read/write verified live across browser reloads (`Theme` + `Page Size`).

---

## 3. Automated, Coverage & Real Chrome Browser QA Summary (`2026-12-24`)

- **`flutter analyze`**: **0 issues** (`exit=0`).
- **`flutter test --no-pub --coverage`**: **44 / 44 tests passed** (`core_test.dart`, `widget_test.dart`, `phase3_test.dart`, `phase4_test.dart`, `phase5_test.dart`, `phase6_test.dart`, `release_audit_test.dart`, `purchase_order_edit_test.dart`, `account_and_dialogs_test.dart`).
- **Actual Measured Code Coverage (`coverage/lcov.info`)**: **`~61%` line coverage** across `67` Dart source files (exact post-run numbers recorded in `docs/FINAL_FRONTEND_COMPLETION/ACTUAL_CODE_COVERAGE.md`).
- **`flutter build web`**: **PASS** (`USE_FIXTURES=false`, zero `CupertinoIcons` warnings, `favicon.ico` `200 OK`).
- **Real Chrome Playwright Live QA (`USE_FIXTURES=false`)**: **0 page errors, 0 unexpected HTTP errors, 0 RenderFlex overflows** across all 4 roles (`ADMIN`, `PO`, `WO`, `SO`), all 7 responsive widths (`1920`, `1440`, `1280`, `1024`, `768`, `390`, `360px`), `FE-01` Edit Draft & Approved PO (reset to `DRAFT`), `S01-Force` Forced Password Change, Profile Edit & Dark Mode reload persistence, and real UI Sign Out.

---

## 4. Remaining External / Team Blockers (Non-Frontend)

1. **Public Cloud Backend Deployment (`BE-01`, `BE-02`)**: Backend has no public HTTPS URL yet, hardcodes `SameSite=Lax` cookies, and allows only a single CORS origin — blocking public HTTPS frontend deployment (`FE-07`).
2. **Cloud Databases (`DB-01`)**: TiDB Cloud (`tidb_enable_check_constraint=ON`, `ddl-auto=validate`) and MongoDB Atlas live validation remain pending.
3. **Backend Quality & Data Gaps (`BE-03`–`BE-08`)**: Only `8` backend unit tests + missing GitHub Actions CI; lifecycle DB columns remain `NULL`; 3 of 5 MongoDB collections unused; Gmail external OAuth delivery unverified.
4. **Team / Instructor Decisions**: Formal sign-off on deferred `SRS §6` conditional features and approval of static frontend hosting provider (recorded in `DECISIONS_AND_TESTS.md`).
