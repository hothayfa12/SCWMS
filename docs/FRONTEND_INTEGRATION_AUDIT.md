# SCWMS — Frontend Integration Audit

- **Audit Date**: 2026-12-19
- **Repository**: `https://github.com/hothayfa12/SCWMS.git`
- **Local Working Branch**: `feature/flutter-frontend` (isolated local branch based on `origin/feature/backend-integration` at `61709c9`, upstream unset to prevent accidental pushes)

## 1. Remote Branches & PR Status

| Branch / PR | Commit SHA | Status vs `origin/main` | Summary |
|---|---|---|---|
| `origin/main` | `1309eea` | Base (PR #2 merged) | `database/` (24-table `schema.sql`, 7 views, `seed.sql`, `demo-data.sql`, `verify.sql`, `mongo-init.js`, `updates/001_backend_integration.sql`) |
| `origin/feature/backend-integration` (PR #3) | `61709c9` | OPEN (`MERGEABLE`, 0 behind, 8 ahead) | Contains both `backend/` (Java 21 / Spring Boot 4.0.10) and merged `database/` |
| `origin/docs/database-report` (PR #4) | `1cbe856` | OPEN (`MERGEABLE`, 0 behind, 1 ahead) | Database report PDF |
| `origin/chore/project-initialization` (PR #1) | `37215b3` | OPEN (`UNKNOWN`, 4 behind, 5 ahead) | Legacy initialization branch superseded by PR #2 & PR #3 |

## 2. Environment & Runtime Readiness

| Check | Result | Notes |
|---|---|---|
| Java JDK | `21.0.11 LTS` | Compatible with `backend/pom.xml` (`java.version=21`) |
| Flutter / Dart | `Flutter 3.29.1` / `Dart 3.7.0` | Stable channel, Web enabled |
| Docker CLI / Compose | `29.5.3` / `v5.1.4` | Installed, but Docker Desktop Engine daemon is **not running** (`npipe:////./pipe/dockerDesktopLinuxEngine` unavailable) |
| Cloud Credentials (`.env`) | Not present locally | Waiting for rotated TiDB `scwms_v2` & complete Atlas `scwms` URI |
| Backend Unit Tests (`ApiTest`, `StockRulesTest`) | Running / Pending verification | Recorded in `PROGRESS.md` upon completion |
| Live DB + `ddl-auto=validate` Smoke Test | **BLOCKED (External)** | Blocked by Docker daemon stopped (local) & missing rotated cloud credentials (cloud) |

## 3. Verified Backend Security & Protocol Contract (from Source)

- **Auth Mechanism**: HttpOnly session cookie (`JSESSIONID`, `SameSite=Lax`, 30m timeout) + `HttpSessionCsrfTokenRepository` (`X-CSRF-TOKEN`). **NOT JWT**.
- **CSRF Flow**: `GET /api/v1/auth/csrf` returns `{ token, headerName }`. `POST /api/v1/auth/login` calls `req.changeSessionId()` and `csrf.saveToken(null, req, res)` — frontend MUST refresh CSRF token after login.
- **Forced Password Change**: `SecurityConfig.java` returns `403 {"code":"PASSWORD_CHANGE_REQUIRED"}` on all endpoints except `GET /api/v1/me`, `POST /api/v1/me/change-password`, `GET /api/v1/auth/csrf`, and `POST /api/v1/auth/logout` when `mustChangePassword == true`.
- **Strict Deserialization**: `spring.jackson.deserialization.fail-on-unknown-properties=true`.
- **CORS**: `allowedOrigins = [${FRONTEND_ORIGIN}]` (`http://localhost:8072`), `allowCredentials = true`, `allowedHeaders = [Content-Type, X-CSRF-TOKEN, Idempotency-Key, Accept]`, `exposedHeaders = [Content-Disposition]`.
- **Precision Rules**: Money `DECIMAL(19,4)`, Quantities `DECIMAL(15,3)`, FX rates `10` decimal places, String IDs for all entities.

## 4. Decision & Blockers

- **Status**: `PARTIALLY READY`
- **Blockers & Owners**:
  1. Start Docker Desktop Engine (Local) or provide rotated TiDB `scwms_v2` + complete Atlas `scwms` credentials (Database/Backend Team) to complete live `ddl-auto=validate` and API smoke verification.
  2. Merge PR #3 into `main` (Backend Owner) so `feature/flutter-frontend` can rebase cleanly onto `main` before PR submission.
