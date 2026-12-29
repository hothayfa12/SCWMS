# 08 — Frontend Remaining Tasks (Owned Strictly by Frontend Developer)

> **Audit Principle:** This list contains ONLY tasks belonging to the **Frontend developer** (`feature/flutter-frontend`), cleanly separated from Backend and Database gaps. No code changes were made during this audit phase.

---

## 1. High-Priority Frontend Tasks (Recommended Before Final University Defense)

| Task ID | Priority | Scope | Issue & Root Cause | Affected Files | Acceptance Criteria | Est. Effort |
|---|---|---|---|---|---|---|
| **FE-01** | **HIGH** | Mandatory (`SRS FR-PO02`, `PRD Page 4 #04`) | **Wire Edit Purchase Order (`PATCH /api/v1/purchase-orders/{id}`):** Backend already implements `PATCH /purchase-orders/{id}` and returns `"EDIT"` in `allowedActions[]` for `DRAFT`, `AWAITING_CONFIRMATION`, and `CONFIRMED` orders (auto-resetting post-approval edits to `DRAFT` for Admin re-approval). Currently, after a rejected PO is revised back to `DRAFT` via `Revise Draft`, the PO has **no `Edit Order` button** in `S09` and cannot modify prices/quantities without cancelling and creating a new PO. | `purchase_repository.dart`, `purchase_order_details_screen.dart`, `create_purchase_order_screen.dart`, `app_router.dart` | Add `updateOrder()` calling `PATCH /api/v1/purchase-orders/{id}` with `expectedVersion`; add `Edit Order` button on `S09` whenever `o.can('EDIT')`; reuse `S08` in Edit mode; verify post-approval edit resets PO to `DRAFT` and requires Admin re-approval. | 3–4 hrs |
| **FE-02** | **HIGH** | Release Hygiene | **Commit & Push Audited Frontend Fixes on `feature/flutter-frontend` + Sync Stale Docs:** Local working tree has `64` uncommitted modified/untracked frontend files & audit docs; `SCWMS/PROGRESS.md` and `SCWMS/docs/REQUIREMENTS_COVERAGE_MATRIX.md` still show stale `2026-12-22` metrics (`22/22` tests, `PR #3 still open`). | `PROGRESS.md`, `docs/REQUIREMENTS_COVERAGE_MATRIX.md`, Git branch `feature/flutter-frontend` | Refresh stale docs to match `35/35` tests & `origin/main` `989c6cb`, review staged diff (`0` backend/DB files, `0` secrets), commit and push upon user approval. | 1 hr |
| **FE-03** | **MEDIUM** | Verification Completeness | **Complete Live Browser Write Verification on Untested Secondary Dialogs:** Currently `S01-Force` (live browser password rotation on a `mustChangePassword=true` user), `S25` Profile Save (`PATCH /api/v1/me`), `S03` Category/Unit Create/Delete, `S06-Dialog` Offer Link Save, `S09` Payment Status Save, `S10-Dialog` Warehouse Edit Save, and `S11-Dialog` Assign Employee Save are verified in automated widget tests only (`NOT TESTED` in live Chrome). | Live browser verification script / manual QA log | Execute each mutation live in Chrome against `:8070`, refresh page, confirm MySQL persistence, and upgrade those cells in the screen matrix from `PARTIAL` to `PASS`. | 1–2 hrs |

---

## 2. Medium / Conditional Frontend Tasks (Only If Team Approves Expanding Beyond 35 Stitch Screens)

| Task ID | Priority | Scope | Description | Backend Ready? | Est. Effort |
|---|---|---|---|---|---|
| **FE-04** | **MEDIUM (Conditional)** | `SRS FR-X08` | **Add Bulk Product CSV Import Dialog on `S03` (`POST /api/v1/products/import`):** Backend endpoint is already live (`multipart/form-data`, max 1000 rows, returns `importedCount`, `rejectedCount`, `errors[]`). | **YES** (`CsvImportController.java`) | 2–3 hrs |
| **FE-05** | **LOW (Conditional)** | `SRS FR-X02` | **Wire Supplier Offer Quote & Live FX Rate Preview in `S08` (`GET /api/v1/exchange-rates` + `supplierProductId`):** Backend already converts foreign-currency supplier offers to USD and verifies `PRICE_CHANGED`. | **YES** (`IntegrationController.java`, `PurchasePriceQuotes.java`) | 3–4 hrs |
| **FE-06** | **LOW (Optional)** | `PRD Page 4 #05` | **Add ETA Countdown / Overdue Badge on `S09` PO Details:** Display days remaining or `"Overdue by X days"` next to `Expected Arrival (ETA)` while keeping the disclaimer that ETA expiry is not proof of arrival. | **YES** (`expectedArrival` field already returned) | 1 hr |

---

## 3. Blocked Frontend Task (Waiting on Backend Deployment)

| Task ID | Priority | Blocker | Frontend Action Once Unblocked |
|---|---|---|---|
| **FE-07** | **CRITICAL (Externally Blocked)** | Waiting on Backend public HTTPS URL + `SameSite=None; Secure` + CORS `FRONTEND_ORIGIN` | Build with `flutter build web --no-pub --pwa-strategy=none --dart-define=API_BASE_URL=https://<backend-domain>`, deploy to approved static host (Cloudflare Pages / Netlify / Vercel), and execute final public smoke test from a clean browser session. |
