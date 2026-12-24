# SCWMS — Frontend Engineering Section (University Project Report)

## 1. Frontend Responsibilities
Designed, implemented, integrated, and tested the complete **SCWMS (Supply Chain & Warehouse Management System)** web client across **35 approved screens**, adhering strictly to the `SCWMS_DESIGN_HANDOFF` visual system and integrating with the team's Spring Boot REST API, MySQL/TiDB relational database, and MongoDB document store.

## 2. Technology Stack & Architecture
- **Framework & Language**: Flutter Web (Dart 3.7+)
- **State Management**: Riverpod (`flutter_riverpod`)
- **Routing & Guards**: GoRouter (`go_router`) with reactive authentication, forced-password-change, and role-based route guards
- **Networking**: Dio (`dio`) with `BrowserHttpClientAdapter(withCredentials: true)`, automatic `X-CSRF-TOKEN` lifecycle handling, UUID v4 `Idempotency-Key` headers, and centralized `ApiFailure` mapping
- **Architecture**: Feature-first modular structure (`lib/core/`, `lib/app/`, `lib/shared/`, `lib/features/*`) using the Repository Pattern with strongly typed DTOs and isolated fixture repositories for automated testing

## 3. UI/UX Implementation & Approved Screens (35 / 35)
- **Authentication & Account**: `S01` Login, `/force-password-change`, `S25` My Account & Settings (MongoDB-backed `Light/Dark/System` theme & `Default Page Size` + `Table Row Density`), `S25-Dialog` Change Password.
- **Role Dashboards**: `S02` Admin, `S02-PO`, `S02-WO`, `S02-SO` featuring live KPIs, real-data `AnalyticsBarChartCard` visualizations, pending approvals, and low-stock alerts.
- **Master Data**: `S03/S03-Dialog/S04` Products, Categories & Units; `S05/S05-Dialog/S06` Suppliers & Offers; `S10/S11/S11-Dialog` Warehouses & Employee Scoping.
- **Procurement & Inventory**: `S07–S09/S09-Dialog` Purchase Orders (Draft → Submit → Approve/Reject → Confirm → In Transit → Cancel → Payment Status + Backend Gmail Dispatch Status); `S12` Receive Goods (Accepted + Damaged); `S13` Inventory Balances; `S14` Stock Movements.
- **Sales & Fulfillment**: `S15/S15-Dialog/S16` Customers & Multiple Addresses; `S17–S19` Sales Orders (Atomic Reservation, `409 INSUFFICIENT_STOCK` guard, Cancellation); `S20–S21` Shipments (`Prepare → Dispatch → Deliver` without double deduction).
- **Management & Governance**: `S22` Reports (Inventory/Sales/Procurement + Real CSV Export); `S23/S23-Dialog` Employee Management; `S24` Read-Only Audit Log.

## 4. Responsive Design, Validation & Testing
- Verified responsive shell (`248px` → `216px` → `72px` collapsed rail → mobile `Drawer`) across `1920px`, `1440px`, `1280px`, `1024px`, `768px`, `390px`, and `360px`.
- Enforced client-side validation complementing backend constraints (`400` validation, `403` RBAC, `409 VERSION_CONFLICT`, `409 INSUFFICIENT_STOCK`).
- Passed **28 / 28** automated Flutter unit/widget tests, **0** static analyzer issues, **100%** live E2E API lifecycle tests against real Spring Boot + MySQL 8.4 + MongoDB 8.0, and **0** console/CORS/API errors in live Chrome QA.

## 5. Repository & Deployment Status
- **GitHub Repository**: https://github.com/hothayfa12/SCWMS
- **Frontend Branch**: `feature/flutter-frontend`
- **Public Deployment Status**: Frontend production build (`--dart-define=API_BASE_URL=...`) is ready; public hosting awaits the team's public HTTPS backend URL and hosting provider approval.
