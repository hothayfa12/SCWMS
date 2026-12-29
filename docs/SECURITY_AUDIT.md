# SCWMS — Security & Code Quality Audit

- **Audit Date**: 2026-12-22
- **Scope**: `SCWMS/frontend/` (73 Dart files) + live interaction with `SCWMS/backend/` (`:8070`)

---

## 1. Security Checklist

| Domain | Check | Result | Notes |
|---|---|---|---|
| **Hardcoded Secrets** | Automated regex scan across `frontend/lib/**/*.dart` (`mongodb+srv`, `tidbcloud`, passwords, API keys, private keys) | **PASS (0 matches)** | Zero secrets or credentials in Dart source or `build/web`. |
| **Environment & Gitignore** | Local `.env` containing Docker DB credentials | **PASS** | `.env` is gitignored and NOT tracked by Git. |
| **Session & Cookie Security** | HttpOnly session cookie with `BrowserHttpClientAdapter(withCredentials: true)` | **PASS** | No tokens stored in `localStorage`/`sessionStorage`; session restored via `GET /api/v1/me`. |
| **CSRF Protection** | `X-CSRF-TOKEN` fetched before login, refreshed after login session rotation, attached to all mutating requests | **PASS** | Live test confirmed POST without CSRF returns `HTTP 403`. |
| **Unauthenticated Access** | Direct calls to `/api/v1/me`, `/api/v1/audit-log` without session | **PASS** | Backend returns `HTTP 401`; router redirects to `/login`. |
| **RBAC (Frontend + Backend)** | Role route guards (`canAccessRoute`) + backend `actor.require(...)` | **PASS** | Direct URL `#/employees` as `WO` redirects to `#/forbidden`; backend independently enforces `HTTP 403`. |
| **CSP / Eval Safety** | CSV export download helper (`file_download_web.dart`) | **PASS** | Pure `dart:js_interop` anchor download — **zero `eval()`**. |
| **Fixture Isolation** | `AppConfig.useFixtures` defaults to `false` | **PASS** | Production build compiled with `USE_FIXTURES=false`; fixture repos only used in unit/widget tests. |
| **Concurrency & Idempotency** | `Idempotency-Key` (UUID v4) + `expectedVersion` | **PASS** | Verified `409 VERSION_CONFLICT` and idempotent replays (`receive`, `deliver`). |

---

## 2. Code Quality & Resource Hygiene
- **`dart format`**: 100% formatted (73 files).
- **`dart analyze lib test`**: **0 errors, 0 warnings, 0 lints**.
- **Unused Code**: Removed `_ModulePlannedView` placeholder after completing all 35/35 screens.
- **Memory Leaks**: All `TextEditingController` instances properly disposed in `dispose()` across all screens and dialogs; `ChangeNotifier` router refresh listener disposed via `ref.onDispose`.
- **Dependencies**: Minimal, well-maintained set (`flutter_riverpod`, `go_router`, `dio`, `google_fonts`, `intl`, `uuid`) — zero unneeded third-party packages added.
