# SCWMS — Supply Chain & Warehouse Management System

Enterprise Supply Chain & Warehouse Management System built with **Flutter Web (Dart)**, **Spring Boot 4 (Java 21)**, **MySQL 8.4 / TiDB Cloud**, **MongoDB 8.0 / MongoDB Atlas**, and **Gmail API (OAuth 2.0)**.

---

## Architecture Overview

- **Frontend (`frontend/`)**: Flutter Web (`Flutter 3.29.1`, `Dart 3.7.0`), Riverpod, GoRouter, Dio (with browser credentials + CSRF), feature-first clean architecture, Repository Pattern, typed DTOs, and 35 approved responsive screens (`1920px` down to `360px`).
- **Backend (`backend/`)**: Spring Boot 4 REST API (`/api/v1/*`), HttpOnly Session Cookie + CSRF (`X-CSRF-TOKEN`), server-side RBAC, warehouse scoping, mandatory optimistic concurrency (`expectedVersion` -> HTTP `400`/`409`), `Idempotency-Key` protection, supplier Gmail correspondence, and employee email notifications.
- **Databases (`database/`)**: MySQL 8.4 / TiDB Cloud `scwms_v2` (24 relational tables + 22 integrity checks in `database/verify.sql`) and MongoDB 8.0 / MongoDB Atlas (`user_preferences`, `notifications`, and `purchase_order_messages`).

---

## Supported User Roles

| Role | Code | Core Responsibilities |
|---|---|---|
| **Administrator** | `ADMIN` | Global dashboard, approve/reject POs (non-creator), manage warehouses & employee assignments, manage employees (active `WO` requires ≥1 warehouse), view all 3 reports, read-only Audit Log |
| **Procurement Officer** | `PO` | Products, Categories, Units, Suppliers & Offers, create/edit/submit/confirm/revise/cancel POs, administrative payment status, procurement & inventory reports |
| **Warehouse Officer** | `WO` | Warehouse-scoped inventory & stock movements, goods receiving (partial + accepted/damaged split), shipment preparation/dispatch/delivery (financials masked) |
| **Sales Officer** | `SO` | Customers & multiple delivery addresses, create sales orders with atomic stock reservation & overbooking prevention, cancel orders, sales reports |

---

## Local Development Setup (Windows PowerShell)

### Prerequisites
- Flutter SDK `3.29.1+` (Dart `3.7.0+`)
- Docker Desktop (for isolated local MySQL 8.4 & MongoDB 8.0)
- Java 21+ (for Spring Boot backend on port `8070`)

### 1. Environment Configuration
Copy `.env.example` to `.env` (never commit `.env` to Git) and configure local or cloud credentials.

### 2. Start Local Databases & Backend
```powershell
cd SCWMS
docker compose up -d
cd backend
.\mvnw.cmd spring-boot:run -Dspring-boot.run.profiles=local
```

### 3. Run Flutter Web Locally (Real API Mode)
```powershell
cd SCWMS\frontend
flutter pub get
flutter run -d chrome --web-port 8072 --dart-define=API_BASE_URL=http://localhost:8070
```

### 4. Automated Verification Commands
```powershell
# Backend default test suite (105 active unit/API/security tests; 121 total with opt-in integration)
cd SCWMS\backend
.\mvnw.cmd test

# Frontend static analysis, unit/widget tests & production web build
cd SCWMS\frontend
flutter analyze
flutter test --no-pub
flutter build web --release --no-pub --pwa-strategy=none --dart-define=API_BASE_URL=http://localhost:8070 --dart-define=USE_FIXTURES=false
```

---

## Production Docker & Cloud Deployment (`compose.prod.yml`)

Production uses a **same-origin HTTPS architecture** (`frontend/Dockerfile` + `frontend/nginx.conf` + `backend/Dockerfile` + `compose.prod.yml`) connected to **TiDB Cloud** and **MongoDB Atlas** while keeping `compose.yml` intact for local development:

1. **Prepare `.env` on the deployment host** (based on `.env.example`, never committed):
   ```properties
   SPRING_PROFILES_ACTIVE=cloud,prod
   FRONTEND_ORIGIN=https://your-domain.example
   SWAGGER_ENABLED=false
   SESSION_SECURE=true
   SESSION_SAME_SITE=lax
   GMAIL_ENABLED=true
   NOTIFICATIONS_ENABLED=true
   SCHEDULING_ENABLED=true
   ```
   *(If deploying Frontend and Backend on separate domains instead of Nginx same-origin proxy, set `SESSION_SAME_SITE=none`, `SESSION_SECURE=true`, `FRONTEND_ORIGIN=https://frontend.example`, and `FRONTEND_API_BASE_URL=https://api.example`.)*
2. **Allowlist the deployment server IP** in TiDB Cloud and MongoDB Atlas network access settings.
3. **Build and launch containers** behind an HTTPS reverse proxy (Caddy, Nginx TLS, Cloudflare, or cloud load balancer):
   ```bash
   docker compose -f compose.prod.yml build
   docker compose -f compose.prod.yml up -d
   ```

---

## Key Documentation
- [backend/docs/BACKEND_FINALIZATION_REPORT.md](backend/docs/BACKEND_FINALIZATION_REPORT.md) — Final backend & cloud DB verification report
- [database/SCWMS_Database_Report.pdf](database/SCWMS_Database_Report.pdf) — Database architecture & cloud report
- [PROGRESS.md](PROGRESS.md) — Frontend implementation & QA progress
- [DECISIONS_AND_TESTS.md](DECISIONS_AND_TESTS.md) — Scope decisions, verified tests, and pending approvals
- [docs/REQUIREMENTS_COVERAGE_MATRIX.md](docs/REQUIREMENTS_COVERAGE_MATRIX.md) — SRS & BRD traceability matrix
- [docs/DEMO_WORKFLOW.md](docs/DEMO_WORKFLOW.md) — University live demonstration script
