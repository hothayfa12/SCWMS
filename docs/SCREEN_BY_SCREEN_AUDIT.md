# SCWMS — Comprehensive Functional Audit & Before-vs-After Repair Report (35 / 35 Screens)

- **Audit Date**: 2026-12-23
- **Working Branch**: `feature/flutter-frontend` (synced with `origin/main` at `989c6cb` — ZERO backend/DB files modified)
- **Live Stack Verified**: Docker `mysql:8.4` (`:3306`) + `mongo:8.0` (`:27017`) + Spring Boot 4.0.10 (`:8070`, `UP`) + Flutter Web (`:8072`, `USE_FIXTURES=false`, `--pwa-strategy=none`)

---

## 1. Before-and-After Defect Resolution Table

| # | Area / Screen | Before (Confirmed Defect) | After (Implemented Fix) | Live / Automated Evidence |
|---|---|---|---|---|
| 1 | **Production Fixture Isolation (`lib/`)** | 13 Riverpod providers branched on `if (AppConfig.useFixtures)` and `login_screen.dart` contained `_fillFixture` (`DevFixturePass123!`) quick-fill chips + fixture banner in `app_shell.dart`. | Removed all `if (AppConfig.useFixtures)` provider branches, removed `_fillFixture` / quick-fill chips / dev banner from production UI; fixture classes remain strictly isolated in `test/` overrides. | Live Browser QA on `S01` confirmed zero fixture chips/banners; `POST /auth/login` rejected invalid password (`401`) with inline banner. |
| 2 | **Dashboard DTO Keys (`S02`, `S02-PO/WO/SO`)** | `DashboardPayload.fromJson` read `completedSalesOrders` & `lowStockAlerts` instead of `DashboardService.java`'s exact keys `recentCompletedOrders` & `lowStock`, causing SO Completed Orders to display empty. | Mapped `tables['recentCompletedOrders']` and `tables['lowStock']` directly; added live `AnalyticsBarChartCard` to all 4 role dashboards (`ADMIN`, `PO`, `WO`, `SO`). | Live Browser QA on `S02-SO` confirmed `SO-2026-3161BE192A094F3D ($11,500.00, Completed)` renders; `release_audit_test.dart` passes. |
| 3 | **Server-Side Sorting (`S03`, `S17`, `S23`, `S24`)** | Zero repositories passed `sort=field,asc|desc` even though `Store.java` natively supports server-side sorting. | Added `sort` param to repositories and Sort dropdowns (`Name`, `Price`, `Total`, `Role`, `Date`, `Action`) to `S03`, `S17`, `S23`, `S24`. | Live Browser QA verified `GET /employees?...&sort=fullName,asc (200)`, `GET /sales-orders?...&sort=total,desc (200)`, `GET /products?...&sort=name,asc (200)`. |
| 4 | **MongoDB `pageSize` Wiring (All 12 List Screens)** | All 12 paginated screens hardcoded `size: 20`, ignoring the user's saved MongoDB `pageSize`. | Wired `authControllerProvider.preferences?.pageSize ?? 20` across all 12 paginated screens. | Live Browser QA confirmed SO (`pageSize: 50` in MongoDB) sent `size=50` on `S17` & `S15`; ADMIN toggled `pageSize` to `10` & `Dark` theme, reloaded browser, and persisted from MongoDB (`PUT/GET /me/preferences 200`). |
| 5 | **Table Row Density Setting (`S25` + Tables)** | `tableDensityProvider` was not connected to any `DataTable`. | Wired `tableDensityProvider` into `EnterpriseTableContainer` (`DataTableTheme`) for live Comfortable/Compact spacing (labeled transparently as local UI session preference). | `section_card.dart` + `release_audit_test.dart`. |
| 6 | **PO Gmail Correspondence (`S09`)** | Backend `GET /api/v1/purchase-orders/{id}/correspondence` was not displayed in `S09`. | Added `PurchaseCorrespondenceItem`, `listCorrespondence()`, and live **Email Log** tab on `S09` for `ADMIN` and `PO`. | Live Browser QA on `#/purchase-orders/1` clicked `Email Log (1)` → `GET /purchase-orders/1/correspondence?size=50 -> 200 OK`. |
| 7 | **Missing `Enable` Action on Disabled Employees (`S23`)** | Only `Disable` existed for `ACTIVE` employees; no `Enable` action for `INACTIVE` accounts. | Added `Enable` button with confirmation dialog (`PATCH /api/v1/employees/{id}`, `status: ACTIVE`). | Live Browser QA enabled employee `id=6` (`PATCH -> 200`), reloaded browser, and verified `ACTIVE` in MySQL `employees` table! |
| 8 | **Silent API Error Catches (`S18`, `S22`, `S23`)** | Three `on ApiFailure {}` blocks silently ignored API errors. | Surfaced all failures into visible `ErrorStateBanner` states. | Verified in `create_sales_order_screen.dart`, `reports_screen.dart`, `employees_screen.dart`. |
| 9 | **Table Clipping (`S02-SO` & `S15`) & Reload Route Preservation (`app_router.dart`)** | `S02-SO` clipped `Action`/`View` (`Act`/`V`), `S15` clipped `Delete` (`Delet`), and `page.reload()` on deep routes redirected to `/dashboard`. | Constrained wide text cells (`ConstrainedBox` + `TextOverflow.ellipsis`) in `S02-SO` & `S15`; preserved `pendingLocation` during `AuthStatus.initializing` in `app_router.dart`. | Re-tested in `flutter test` (30/30) and verified in live Browser QA re-check. |

---

## 2. Live Browser CRUD + Refresh + Database Persistence Proof

- **S15 Customers (`POST -> Reload -> DELETE`)**: Created `Browser QA Corp` (`POST /api/v1/customers -> 201`), reloaded browser (`GET /api/v1/customers -> 200`, row persisted), then deleted via UI (`DELETE /api/v1/customers/2 -> 204`). MySQL confirmed original `id=1` intact and `id=2` removed.
- **S23 Employees (`PATCH Enable -> Reload`)**: Re-enabled `E2E Audit Staff 68DAB1 Updated` (`PATCH /api/v1/employees/6 -> 200`), reloaded browser, verified `ACTIVE` directly in MySQL `employees` table.
- **S25 Preferences (`PUT -> Reload -> Restore`)**: Saved `theme: DARK, pageSize: 10` (`PUT /api/v1/me/preferences -> 200`), reloaded browser (`GET /api/v1/me/preferences -> 200`, persisted in MongoDB `user_preferences`), then restored `LIGHT / 20`.
- **S09 Correspondence**: `GET /api/v1/purchase-orders/1/correspondence?size=50 -> 200 OK` displayed live `Email Log (1)`.
- **CORS / Console / Unexpected API Errors**: **0 CORS errors**, **0 unexpected 4xx/5xx API errors**.

---

## 3. Remaining Backend-Owned Items (Not Frontend Defects)
1. **No `DELETE /suppliers` or `DELETE /warehouses` endpoints** (correctly omitted blind Delete buttons; `status: INACTIVE` / Edit used instead).
2. **Product CSV Import (`POST /api/v1/products/import`)** & **Currency Exchange Rates (`GET /api/v1/exchange-rates`)** are not part of the 35 approved `SCWMS_DESIGN_HANDOFF` screens.
3. **Public HTTPS Backend URL**: Pending backend cloud deployment for public frontend hosting.
