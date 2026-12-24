# SCWMS — Supply Chain & Warehouse Management System

Enterprise Supply Chain & Warehouse Management System built with **Flutter Web (Dart)**, **Spring Boot 4**, **MySQL 8.4 / TiDB**, and **MongoDB 8.0**.

---

## Architecture Overview

- **Frontend (`frontend/`)**: Flutter Web (`Flutter 3.29.1`, `Dart 3.7.0`), Riverpod, GoRouter, Dio (with browser credentials + CSRF), feature-first clean architecture, Repository Pattern, typed DTOs, and 35 approved responsive screens (`1920px` down to `360px`).
- **Backend (`backend/`)**: Spring Boot REST API (`/api/v1/*`), HttpOnly Session Cookie + CSRF (`X-CSRF-TOKEN`), server-side RBAC, warehouse scoping, optimistic locking (`expectedVersion`), and `Idempotency-Key` protection.
- **Databases (`database/`)**: MySQL 8.4 (24 relational tables + 22 integrity checks in `database/verify.sql`) and MongoDB 8.0 (`user_preferences` active via `/api/v1/me/preferences`).

---

## Supported User Roles

| Role | Code | Core Responsibilities |
|---|---|---|
| **Administrator** | `ADMIN` | Global dashboard, approve/reject POs (non-creator), manage warehouses & employee assignments, manage employees, view all 3 reports, read-only Audit Log |
| **Procurement Officer** | `PO` | Products, Categories, Units, Suppliers & Offers, create/edit/submit/confirm/revise/cancel POs, administrative payment status, procurement & inventory reports |
| **Warehouse Officer** | `WO` | Warehouse-scoped inventory & stock movements, goods receiving (partial + accepted/damaged split), shipment preparation/dispatch/delivery (financials masked) |
| **Sales Officer** | `SO` | Customers & multiple delivery addresses, create sales orders with atomic stock reservation & overbooking prevention, cancel orders, sales reports |

---

## Frontend Prerequisites & Local Setup (Windows PowerShell)

### Prerequisites
- Flutter SDK `3.29.1+` (Dart `3.7.0+`)
- Docker Desktop (for isolated local MySQL 8.4 & MongoDB 8.0)
- Java 21+ (for Spring Boot backend on port `8070`)

### 1. Start Local Databases & Backend
```powershell
cd SCWMS
docker compose up -d
# Start Spring Boot backend on http://localhost:8070 (see backend/README.md)
```

### 2. Install Frontend Dependencies & Run Locally (Real API Mode)
```powershell
cd SCWMS\frontend
flutter pub get
flutter run -d chrome --web-port 8072 --dart-define=API_BASE_URL=http://localhost:8070
```

### 3. Production Web Build (Zero Fixtures)
```powershell
cd SCWMS\frontend
flutter build web --no-pub --pwa-strategy=none --dart-define=API_BASE_URL=http://localhost:8070
```
For public cloud deployment, replace `API_BASE_URL` with the team's deployed public HTTPS backend URL (`--dart-define=API_BASE_URL=https://<backend-domain>`).

### 4. Verification Commands
```powershell
cd SCWMS\frontend
flutter analyze
flutter test --no-pub --coverage
```

---

## Deployment Readiness & Known Limitations

- **Local Full-Stack Status**: **Verified & Ready for Live Defense** (`USE_FIXTURES=false`, `44/44` Flutter tests, real Chrome Playwright E2E across all 4 roles & 7 viewports, `database/verify.sql` = `22/22` zero problems).
- **Public Cloud Deployment**: **Externally Blocked** until the backend teammate deploys a public HTTPS endpoint with cross-origin cookie settings (`SameSite=None; Secure`) and production CORS origin, and the database teammate validates TiDB Cloud & MongoDB Atlas.
- **Deferred Optional Features**: Product CSV Import UI, live FX currency quote preview, Gmail external OAuth delivery verification, PO PDF generation, returns, warehouse transfers, stocktaking, and in-app notifications (see [DECISIONS_AND_TESTS.md](DECISIONS_AND_TESTS.md)).

---

## Key Documentation
- [PROGRESS.md](PROGRESS.md) — Current implementation & QA progress
- [DECISIONS_AND_TESTS.md](DECISIONS_AND_TESTS.md) — Scope decisions, verified tests, and pending approvals
- [docs/REQUIREMENTS_COVERAGE_MATRIX.md](docs/REQUIREMENTS_COVERAGE_MATRIX.md) — SRS & BRD traceability matrix
- [docs/DEMO_WORKFLOW.md](docs/DEMO_WORKFLOW.md) — University live demonstration script
- [docs/TEAM_INTEGRATION_GAPS.md](docs/TEAM_INTEGRATION_GAPS.md) — Remaining backend/database blockers
- [docs/FINAL_FRONTEND_COMPLETION/FINAL_SUMMARY_AR.md](docs/FINAL_FRONTEND_COMPLETION/FINAL_SUMMARY_AR.md) — Final Arabic completion report
