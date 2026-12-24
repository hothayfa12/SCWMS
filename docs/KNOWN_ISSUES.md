# SCWMS — Known Issues & Limitations

## 1. Backend / Team Blockers (Outside Frontend Scope)
1. **`backend/pom.xml` Line 1 Blank Line**: Causes Maven `Non-parseable POM` on fresh checkout. A temporary local fix is applied uncommitted for local verification; the Backend Owner must commit the permanent fix in PR #3.
2. **PR #3 Still Open**: `origin/feature/backend-integration` (`f2e0dea7`) has not yet been merged into `origin/main` (`53010385`).
3. **Cloud Database Verification Pending**: Shared cloud TiDB (`scwms_v2`) and MongoDB Atlas (`scwms`) have not been tested because rotated cloud credentials and authorized cloud test accounts have not yet been provided.

## 2. Minor UI / Environment Observations
1. **Google Fonts Offline Fallback**: When running in an environment blocking external requests to `fonts.googleapis.com`, Flutter gracefully falls back to the system sans-serif font (zero functional impact).
2. **Service Worker Caching on `localhost:8072`**: Always build Flutter Web with `--pwa-strategy=none` during local development/QA (or visit `/reset` on our local server) so Chrome never serves a stale cached `main.dart.js`.
3. **Pagination Upper Bound**: Backend rejects `size > 100` with `HTTP 400 Invalid pagination`; all frontend dropdown/table queries now cap `size <= 100`.
4. **Sidebar Bottom Logout Button vs Account Menu**: In some browser automation sessions, the top-right account dropdown (`Sign Out`) is the most reliable logout trigger; both call `AuthController.logout()`.
