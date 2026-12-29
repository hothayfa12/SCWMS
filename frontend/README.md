# SCWMS Frontend (Flutter Web)

Enterprise **Supply Chain & Warehouse Management System (SCWMS)** web client built with **Flutter Web**, **Dart**, **Riverpod**, **GoRouter**, and **Dio** (HttpOnly Session Cookies, `X-CSRF-TOKEN`, and `Idempotency-Key`).

## Overview
- **35 / 35 Approved Screens** implemented per `SCWMS_DESIGN_HANDOFF` & `DESIGN.md`.
- **4 Fixed Roles**: `ADMIN`, `PO` (Procurement Officer), `WO` (Warehouse Officer), `SO` (Sales Officer).
- **Real REST Integration**: Connects directly to the Spring Boot backend (`USE_FIXTURES=false` by default).
- **Live Personalization**: MongoDB-persisted `Light/Dark/System` theme & `Default Page Size` (`GET/PUT /api/v1/me/preferences`) + local `Table Row Density`.
- **Real Dashboard Charts**: Live backend-driven `AnalyticsBarChartCard` visualizations (zero fabricated data).

## Prerequisites
- Flutter SDK `3.29+` / Dart SDK `3.7+`
- Running SCWMS Spring Boot backend (`http://localhost:8070` locally) with MySQL & MongoDB

## Installation & Local Startup
```powershell
cd frontend
flutter pub get
flutter build web --pwa-strategy=none --dart-define=API_BASE_URL=http://localhost:8070
python -m http.server 8072 --bind 127.0.0.1 --directory build\web
```
Open `http://localhost:8072/#/login`.

## Environment Configuration
| Compile-Time Flag (`--dart-define`) | Default | Description |
|---|---|---|
| `API_BASE_URL` | `http://localhost:8070` | Backend REST API origin (set to HTTPS public URL in production) |
| `USE_FIXTURES` | `false` | Must remain `false` for real API integration and production builds |

## Testing & Verification Commands
```powershell
dart format --output=none --set-exit-if-changed lib test
dart analyze lib test
flutter test
flutter build web --release --pwa-strategy=none --dart-define=API_BASE_URL=http://localhost:8070
```

## Production Deployment
See [FRONTEND_DEPLOYMENT_GUIDE.md](../docs/FRONTEND_DEPLOYMENT_GUIDE.md) for hosting recommendations (Cloudflare Pages / Firebase Hosting / Netlify) and HTTPS CORS/cookie requirements.

## Known Limitations
- Public hosting is pending the backend team's public HTTPS URL and hosting provider approval.
- Gmail supplier dispatch runs automatically on the backend (`EmailQueue.java`); the frontend displays real `emailSendStatus` without embedding any Gmail credentials.

## Documentation Suite
- [PROGRESS.md](../PROGRESS.md)
- [FRONTEND_REQUIREMENTS_MATRIX.md](../docs/FRONTEND_REQUIREMENTS_MATRIX.md)
- [FRONTEND_API_MATRIX.md](../docs/FRONTEND_API_MATRIX.md)
- [FRONTEND_QA_REPORT.md](../docs/FRONTEND_QA_REPORT.md)
- [FRONTEND_DEPLOYMENT_GUIDE.md](../docs/FRONTEND_DEPLOYMENT_GUIDE.md)
- [FRONTEND_REPORT_SECTION.md](../docs/FRONTEND_REPORT_SECTION.md)
- [DEMO_WORKFLOW.md](../docs/DEMO_WORKFLOW.md)
