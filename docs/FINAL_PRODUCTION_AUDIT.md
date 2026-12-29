# SCWMS Final Production Readiness Audit Report

> **Repository:** `https://github.com/hothayfa12/SCWMS.git`
> **Branch Audited:** `feature/flutter-frontend` (synced on top of latest `origin/main` `989c6cb`)
> **Audit Stack:** Flutter Web (`http://localhost:8072`, `USE_FIXTURES=false`) → Spring Boot 4.0.10 (`http://localhost:8070`) → Docker MySQL 8.4 + MongoDB 8.0
> **Methodology:** Independent verification — no prior PASS claim was trusted. Every screen, workflow, calculation, security guard, and responsive breakpoint was re-tested live against the real backend and verified directly in MySQL and MongoDB.

---

## 1. Executive Audit Summary

- **Independent New Defects Discovered & Repaired in This Audit Cycle:** **13** (`AUDIT-01` through `AUDIT-13`) including the 4 targeted post-review corrections (`AUDIT-10` through `AUDIT-13`).
- **Automated Verification (Latest Build):**
  - `dart format lib test`: **PASS** (76 files clean)
  - `dart analyze lib test`: **PASS** (`0` errors, `0` warnings, `0` infos)
  - `flutter test --no-pub -r compact`: **35 / 35 PASS** (includes targeted regression tests for by-unit Inventory KPIs without cross-unit summing, Slow/Timeout/HTTP 500/Retry recovery, `AUDIT-02` session expiration, Dark Theme contrast, and RBAC)
  - `flutter build web --no-pub --pwa-strategy=none --dart-define=API_BASE_URL=http://localhost:8070`: **PASS** with **zero `CupertinoIcons` font warnings** (`MaterialIcons` + `packages/cupertino_icons/CupertinoIcons` both tree-shaken cleanly).
  - Production Bundle Secret Scan (`frontend/build/web/main.dart.js`): **0** hardcoded passwords, **0** DB URIs, **0** OAuth secrets, **0** `USE_FIXTURES` flags.
- **Honest Status Boundary:** Local full-stack functionality, math accuracy, RBAC, CSRF, concurrency (`409` conflict / idempotency), and 35/35 screen coverage are **PASS**. External Gmail OAuth delivery (`GMAIL_ENABLED=false` locally), MongoDB `notifications` REST exposure (no backend endpoint), and public HTTPS cloud deployment remain **BLOCKED** by backend/infrastructure dependencies documented in [`docs/BACKEND_DEPENDENCIES.md`](./BACKEND_DEPENDENCIES.md).

---

## 2. Detailed Defect Register (Discovered, Reproduced, Repaired & Verified)

### `AUDIT-01` — Missing `favicon.ico` Causing HTTP 404 on Every Page Load
- **Affected Screen:** All screens (browser root request `/favicon.ico`)
- **Severity:** `LOW`
- **Reproduction Steps:** Open `http://localhost:8072/#/login` and inspect browser Network tab.
- **Root Cause:** `frontend/web/index.html` referenced `favicon.png` only and `frontend/web/favicon.ico` did not exist.
- **Before / After:** Before: `GET /favicon.ico -> 404` on every cold load. After: Valid `frontend/web/favicon.ico` (939 bytes) added and linked in `frontend/web/index.html` → `GET /favicon.ico -> 200 OK` (zero 404s).
- **Files Modified:** `frontend/web/favicon.ico`, `frontend/web/index.html`
- **API / Browser Evidence:** `Invoke-WebRequest http://localhost:8072/favicon.ico` → `200`, live browser audit network log confirmed zero `404`s.
- **Final Status:** **PASS**

### `AUDIT-02` — Unwired Mid-Session HTTP `401` Session Expiration Auto-Redirect
- **Affected Screen:** Global (`ScwmsApiClient` → `AuthController` → `GoRouter`)
- **Severity:** `HIGH`
- **Reproduction Steps:** Sign in, invalidate the backend session (`POST /api/v1/auth/logout` from another tab or server restart), then trigger any authenticated API call.
- **Root Cause:** `AuthController.handleSessionExpired()` existed but was never hooked into `ScwmsApiClient`'s error pipeline, leaving expired users stuck on a protected route showing raw 401 banners instead of clearing auth state and redirecting to `/login`.
- **Before / After:** Before: Expired session left UI in authenticated state. After: `ScwmsApiClient.onUnauthorized` intercepts mid-session `HTTP 401` across all HTTP verbs (excluding `/api/v1/me`, `/api/v1/auth/login`, `/api/v1/auth/logout`), clears CSRF + session state, and redirects cleanly to `/login` with `"Your session expired. Please sign in again."`.
- **Files Modified:** `frontend/lib/core/network/dio_client.dart`, `frontend/lib/core/auth/auth_controller.dart`
- **Regression Test:** `test/release_audit_test.dart` (`AuthController.handleSessionExpired clears authenticated session`) — **PASS**.
- **Final Status:** **PASS**

### `AUDIT-03` — Top Header Account Menu Hit Target & Core Widget Dark-Mode Helpers
- **Affected Screen:** Global `AppShell`, `KpiCard`, `SectionCard`
- **Severity:** `MEDIUM`
- **Reproduction Steps:** Switch Theme to `Dark` in `/#/account` and inspect `KpiCard` and `_TopHeader`.
- **Root Cause:** `KpiCard` and `_TopHeader` used static light color tokens (`ScwmsColors.surface`, `ScwmsColors.textPrimary`).
- **Before / After:** Added theme-aware `ScwmsColors.isDark/surfaceOf/borderOf/textPrimaryOf/textSecondaryOf/tableHeaderOf(context)` helpers and padded `PopupMenuButton` hit area.
- **Files Modified:** `frontend/lib/app/theme/scwms_theme.dart`, `frontend/lib/shared/widgets/kpi_card.dart`, `frontend/lib/app/shell/app_shell.dart`
- **Regression Test:** `test/release_audit_test.dart` (`KpiCard adapts surface and text colors in Dark theme`) — **PASS**.
- **Final Status:** **PASS**

### `AUDIT-04` — Stale PO `Email Log` Tab Immediately After Clicking `Approve` (`S09`)
- **Affected Screen:** `S09` Purchase Order Details (`/purchase-orders/:id`)
- **Severity:** `HIGH`
- **Reproduction Steps:** As `ADMIN`, open a `PENDING_APPROVAL` PO (`PO #4`), click `Approve`, then immediately click the `Email Log` tab.
- **Root Cause:** `_runAction()` updated `_order = updated` without re-fetching `repo.listCorrespondence(widget.orderId)` and `repo.listReceipts(widget.orderId)`.
- **Before / After:** Before: Tab showed `Email Log (0)` ("No email dispatch records yet") until navigating away and reopening the PO. After: `_runAction()` refreshes both correspondence and receipts immediately after every PO transition, showing `Email Log (1)` immediately upon approval.
- **Files Modified:** `frontend/lib/features/procurement/presentation/purchase_order_details_screen.dart`
- **API / DB Evidence:** `GET /api/v1/purchase-orders/4/correspondence -> 200`; MySQL `purchase_email_dispatches.id = 2` (`recipient = audit.vendor@example.com`).
- **Final Status:** **PASS**

### `AUDIT-05` — Reports Inventory Tab Top KPI Cards Displayed `0` Despite Active Stock (`S22`)
- **Affected Screen:** `S22` Reports (`/reports`, Inventory tab)
- **Severity:** `HIGH`
- **Reproduction Steps:** As `ADMIN` or `WO`, open `/#/reports` on the `Inventory` tab when active stock exists in `inventory_balances`.
- **Root Cause:** Backend `/api/v1/reports/inventory` returns totals grouped inside `totals.byUnit` (`[{unit, usablePhysical, reserved, available, ...}]`) rather than top-level `totals.usablePhysical` / `totals.reserved` / `totals.available`.
- **Before / After:** Before: `Total Usable Physical`, `Total Reserved`, and `Total Available to Sell` all displayed `0`. After: Added `aggregateInventoryReportMetric()` parsing `totals.byUnit` and showing exact totals plus per-unit breakdown (`23` / `5 Pack · 18 Piece`, `2` / `0 Pack · 2 Piece`, `21` / `5 Pack · 16 Piece`).
- **Files Modified:** `frontend/lib/features/reports/presentation/reports_screen.dart`
- **API / Browser Evidence:** Verified live on `/#/reports` (`GET /api/v1/reports/inventory -> 200`, browser screenshot `step_204_shot_1.png`).
- **Regression Test:** `test/release_audit_test.dart` (`aggregateInventoryReportMetric sums real backend totals.byUnit array`) — **PASS**.
- **Final Status:** **PASS**

### `AUDIT-06` — Dark Mode Contrast Defects Across Shell Canvas, Feature Cards, `SectionCard` Titles, Headings & `DataTable` Headers
- **Affected Screen:** Global (`AppShell`, `SectionCard`, `PaginationBar`, `S02` Dashboard, `S13` Inventory, `S25` Account, and all 27 feature screen containers/tables)
- **Severity:** `HIGH`
- **Reproduction Steps:** Sign in as `WO` (saved `theme: DARK` in MongoDB `user_preferences`) or switch `ADMIN` to `Dark` theme, then visit `/#/dashboard`, `/#/inventory`, and `/#/account`.
- **Root Cause:** `AppShell` hardcoded `Scaffold(backgroundColor: ScwmsColors.background)`, 27 feature files hardcoded `BoxDecoration(color: ScwmsColors.surface)` and `Border.all(color: ScwmsColors.border)`, 20 table screens hardcoded `headingRowColor: WidgetStateProperty.all(ScwmsColors.tableHeader)`, and `SectionCard`/`Dashboard`/`Account` headings hardcoded `ScwmsColors.textPrimary`.
- **Before / After:** Before: Light `#FFFFFF` cards and `#F8FAFC` table headers rendered behind light-grey Dark Mode text; dark navy headings rendered on dark cards. After: Upgraded shell canvas (`Theme.of(context).scaffoldBackgroundColor`), all 27 feature surfaces/borders (`surfaceOf`/`borderOf`), all 20 DataTable headers (`tableHeaderOf` + `EnterpriseTableContainer`), `SectionCard`, `PaginationBar`, `Dashboard`, and `Account` titles to theme-aware tokens.
- **Files Modified:** `app_shell.dart`, `section_card.dart`, `confirm_and_pagination.dart`, `dashboard_screen.dart`, `account_screen.dart`, `inventory_screen.dart`, `reports_screen.dart`, plus 24 feature screen/dialog files.
- **Regression Test:** `test/release_audit_test.dart` (`SectionCard title adapts to light text in Dark theme`) — **PASS**.
- **Final Status:** **PASS**

### `AUDIT-07` — Inventory Search UX & Missing Server-Side Sort Control (`S13`)
- **Affected Screen:** `S13` Inventory (`/inventory`)
- **Severity:** `MEDIUM`
- **Reproduction Steps:** Type `SKU-UI-AUDIT-01` into the S13 search input.
- **Root Cause:** Search triggered only via keyboard Enter (`onSubmitted`) with no clickable search trigger button, and backend-supported `sort` (`sku`, `available`, `usablePhysical`, etc. in `InventoryService.java`) was not exposed in UI.
- **Before / After:** Added clickable `Search inventory` suffix button (`IconButton`) and server-side `Sort` dropdown (`sku,asc`, `available,asc`, `available,desc`, `usablePhysical,desc`).
- **Files Modified:** `frontend/lib/features/inventory/data/inventory_repository.dart`, `frontend/lib/features/inventory/presentation/inventory_screen.dart`
- **API / Browser Evidence:** Live browser test executed `GET /api/v1/inventory?page=0&size=20&q=SKU-UI-AUDIT-01&sort=sku%2Casc -> 200` and filtered cleanly from `2` down to `1` record (`step_214_shot_1.png`).
- **Final Status:** **PASS**

### `AUDIT-08` — Prior Production Fixture Removal, DTO Key Alignment, Missing Actions & Route Preservation (Verified Still Intact)
- **Summary of Hardened Repairs Re-Verified Live:**
  - Zero production fixture fallbacks across all 13 Riverpod providers (`USE_FIXTURES` removed from production execution; `login_screen.dart` demo chips removed).
  - Dashboard DTO keys (`recentCompletedOrders`, `lowStock`) & real-data `AnalyticsBarChartCard` verified across all 4 roles.
  - MongoDB `pageSize` applied across all 12 paginated screens; local `tableDensityProvider` applied via `EnterpriseTableContainer`.
  - Employee `Enable` button (`S23`) & PO `Email Log` (`S09`) verified live.
  - Deep-route reload preservation (`pendingLocation` in `app_router.dart`) and `S02-SO`/`S15` unclipped table columns verified live.
- **Final Status:** **PASS**

### `AUDIT-09` — Mobile `360px` Top Header Breadcrumb Clipping
- **Affected Screen:** Global `_TopHeader` at `360px` and `390px` viewports
- **Severity:** `MEDIUM`
- **Reproduction Steps:** Open `/#/dashboard` or `/#/inventory` at `360x800`.
- **Root Cause:** Full user full name + role label rendered next to the avatar pill on `<640px` viewports, squeezing `"Overview / Dashboard"` until the page name clipped.
- **Before / After:** Below `640px`, `_TopHeader` hides the section prefix and full user name text (keeping hamburger menu + crisp unclipped page title + compact avatar pill dropdown).
- **Files Modified:** `frontend/lib/app/shell/app_shell.dart`
- **Browser Evidence:** Verified at `360x800` (`step_214_shot_2.png`): hamburger icon + full unclipped `"Inventory"` title + compact `OF` pill with zero overflow.
- **Final Status:** **PASS**

### `AUDIT-10` — Inventory Report KPIs Incorrectly Summed Incompatible Units (`Pack` + `Piece`) (`S22`)
- **Affected Screen:** `S22` Reports (`/reports`, Inventory tab)
- **Severity:** `HIGH`
- **Reproduction Steps:** Open `/#/reports` on the `Inventory` tab when stock spans multiple incompatible units (`5 Pack` and `18 Piece`).
- **Root Cause:** `aggregateInventoryReportMetric` summed numeric values across `totals.byUnit` into a single cross-unit scalar (`23`), which is mathematically invalid without an authoritative conversion factor.
- **Before / After:** Before: KPI displayed `23` (`5 Pack · 18 Piece`). After: Replaced with `formatInventoryMetricByUnit()` showing separate totals by unit (`5 Pack · 18 Piece`, `0 Pack · 2 Piece`, `5 Pack · 16 Piece`) with subtitle `"Separate totals by unit (no cross-unit sum)"`, plus a dedicated `"Totals by Unit of Measure"` table directly below listing each unit independently.
- **Files Modified:** `frontend/lib/features/reports/presentation/reports_screen.dart`, `frontend/test/release_audit_test.dart`
- **Browser Evidence:** Verified live (`step_24_shot_1.png`, `step_26_shot_1.png`) — zero cross-unit scalar `23`.
- **Regression Test:** `test/release_audit_test.dart` (`formatInventoryMetricByUnit keeps incompatible units separate without cross-unit summing`) — **PASS**.
- **Final Status:** **PASS**

### `AUDIT-11` — `CupertinoIcons` Missing Font Warning in Production Web Build
- **Affected Screen:** Global Web Build (`flutter build web`)
- **Severity:** `MEDIUM`
- **Reproduction Steps:** Run `flutter build web --no-pub --pwa-strategy=none` and observe `Expected to find fonts for (MaterialIcons, packages/cupertino_icons/CupertinoIcons), but found (MaterialIcons).`
- **Root Cause:** Flutter framework Material widgets reference `CupertinoIcons` internally while `frontend/pubspec.yaml` omitted `cupertino_icons`.
- **Before / After:** Added `cupertino_icons: ^1.0.8` to `frontend/pubspec.yaml`. Build now tree-shakes both `CupertinoIcons.ttf` (`99.4%` reduction) and `MaterialIcons-Regular.otf` (`99.3%` reduction) with **zero warnings**, both registered in `build/web/assets/FontManifest.json`, and zero missing action icons observed live.
- **Files Modified:** `frontend/pubspec.yaml`, `frontend/pubspec.lock`
- **Final Status:** **PASS**

### `AUDIT-12` — Misleading Disabled `Email Notifications` Switch (`S25`) & Stale `409` Inline Banner (`S09`)
- **Affected Screen:** `S25` My Account (`/account` Security tab) and `S09` Purchase Order Details (`/purchase-orders/:id`)
- **Severity:** `MEDIUM`
- **Root Cause:** `S25` rendered a nonfunctional disabled `SwitchListTile(onChanged: null)` for backend-disabled employee email notifications, and `S09` only surfaced a transient SnackBar on `HTTP 409 VERSION_CONFLICT` without an inline `ErrorStateBanner`.
- **Before / After:** Replaced the disabled toggle in `S25` with a clear read-only `"Email Delivery Policy"` notice; upgraded `S09` to render an inline `ErrorStateBanner` (`Error code: VERSION_CONFLICT`, `Retry` button) + SnackBar (`Reload` action) while keeping the order visible.
- **Files Modified:** `frontend/lib/features/account/presentation/account_screen.dart`, `frontend/lib/features/procurement/presentation/purchase_order_details_screen.dart`
- **Browser Evidence:** Verified live on `#/account` and in the two-tab `409 VERSION_CONFLICT` test on PO `#8` (`step_84_shot_1.png`).
- **Final Status:** **PASS**

### `AUDIT-13` — 1-Frame Unstyled `AppShell` Transition Flash During Mid-Session `401` Redirect
- **Affected Screen:** Global `AppShell` (`frontend/lib/app/shell/app_shell.dart`)
- **Severity:** `LOW`
- **Reproduction Steps:** Trigger a live mid-session `HTTP 401` (e.g., after backend restart) on a protected screen such as `#/sales-orders`.
- **Root Cause:** When `auth.user` cleared to `null`, `AppShell` returned bare `child` without a `Scaffold` for 1 frame before `GoRouter` completed redirection to `/login`.
- **Before / After:** `AppShell` now returns `const Scaffold(body: Center(child: CircularProgressIndicator()))` while `user == null`, eliminating the 1-frame unstyled text flash during logout/session expiration.
- **Files Modified:** `frontend/lib/app/shell/app_shell.dart`
- **Final Status:** **PASS**
