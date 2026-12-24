# SCWMS — Frontend Implementation Plan

## Phases & Dependency Gates

1. **Phase 1 — Repository Audit, Local Environment & Documentation**
   - Clone repo, create isolated `feature/flutter-frontend` branch, extract `SCWMS_DESIGN_HANDOFF.zip`.
   - Verify Docker/local DB & Maven backend build (`ApiTest`, `StockRulesTest`, and `spring-boot:run` when DB daemon/credentials are available).
   - Deliver `FRONTEND_INTEGRATION_AUDIT.md`, `FRONTEND_API_MATRIX.md`, `TEAM_INTEGRATION_GAPS.md`, `PROGRESS.md`.
2. **Phase 2 — Flutter Web Foundation & Auth/Dashboard Vertical Slice (7 / 35 Screens)**
   - Initialize `frontend/` (Riverpod, GoRouter, Dio with `BrowserHttpClientAdapter(withCredentials: true)`).
   - Implement Design System (`DESIGN.md`), responsive `AppShell` (`>=1440` expanded `248px`, `1024-1439` compact, `768-1023` collapsed `72px`, `<768` Drawer), top header, breadcrumbs, user chip.
   - Implement Auth/Session/CSRF client, `/me` session restore, `403 PASSWORD_CHANGE_REQUIRED` forced password change guard, role-based permissions.
   - Implement screens: `S01` Login, `S02` Admin Dashboard, `S02-PO`, `S02-WO`, `S02-SO`, `S25` My Account, `S25-Dialog` Change Password.
   - **Gate**: `flutter analyze`, `flutter test`, `flutter build web`, Chrome visual QA at `1440px`, `1280px`, `1024px`.
3. **Phase 3 — Master Data (`S03–S06`, `S10–S11` + Dialogs)**
4. **Phase 4 — Procurement, Receiving & Inventory (`S07–S09`, `S12–S14` + Dialogs)**
5. **Phase 5 — Customers, Sales Orders & Shipments (`S15–S21` + Dialogs)**
6. **Phase 6 — Reports, Employees, Audit Log & Full E2E QA (`S22–S24` + Dialogs)**
