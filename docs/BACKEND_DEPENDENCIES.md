# SCWMS Backend & Database Dependencies (Frontend Integration Audit)

> **Audit Scope:** Frontend (`feature/flutter-frontend`) verified against `origin/main` (`989c6cb`, Spring Boot 4.0.10 + MySQL 8.4 + MongoDB 8.0).
> **Rule Applied:** No backend business logic or database schema files were modified by the frontend engineer. Every unsupported operation or external blocker is documented below for the responsible backend/database/DevOps teammates.

---

## 1. Missing or Intentionally Unsupported Backend Operations

| # | Area | Missing / Unsupported Capability | Current Backend Reality (`origin/main` `989c6cb`) | Frontend Handling (Verified) | Owner |
|---|---|---|---|---|---|
| 1 | **Suppliers (`S05`/`S06`)** | `DELETE /api/v1/suppliers/{id}` | Not implemented in `SupplierController.java`. Only `GET`, `POST`, `PUT`, and supplier-product mapping (`POST`/`DELETE`) exist. | No blind Delete button added; uses supported `Status: INACTIVE` update via Edit dialog. | Backend |
| 2 | **Warehouses (`S10`/`S11`)** | `DELETE /api/v1/warehouses/{id}` | Not implemented in `WarehouseController.java`. Warehouses support create, update (`INACTIVE`), and employee assignment. | No blind Delete button added; uses supported `Status: INACTIVE` lifecycle. | Backend |
| 3 | **Purchase Orders (`S09`)** | Draft PO Edit UI (`PATCH /api/v1/purchase-orders/{id}`) | `PurchaseController.java` implements `@PatchMapping("/{id}")`, but the 35 approved Stitch screens only define `S08 Create PO` and `S09 Submit/Cancel/Approve/Reject` (no Draft Edit screen). | Draft POs expose `Submit` and `Cancel` (no unapproved or broken Edit button). | Product / Frontend (Optional) |
| 4 | **Shipments (`S21`)** | Carrier & Tracking Number fields on Dispatch | `ShipmentController.java` `POST /api/v1/shipments/{id}/dispatch` accepts `{ expectedVersion }` only; no carrier/tracking columns are persisted on dispatch. | Dispatch confirmation dialog executes the exact supported payload without inventing ignored inputs. | Backend |
| 5 | **Products (`S03`/`S04`)** | Product-level `costPrice` | `products` table stores `sale_price` and `low_stock_threshold` only; unit purchase cost is tracked per supplier/PO line (`purchase_order_items.unit_price`). | `ProductFormDialog` collects `salePrice` and `lowStockThreshold` matching `ProductController.java`. | Backend / DB |
| 6 | **Notifications (`MongoDB`)** | `GET /api/v1/notifications` & mark-read endpoints | **Documentation vs. Implementation Discrepancy:** MongoDB database `scwms` contains a `notifications` collection (`6` seeded documents), and SRS/PRD mention notifications, **but no `NotificationController` or REST route exists in Spring Boot**. | Marked `BLOCKED` (backend unsupported); frontend does not fabricate notification feeds. | Backend |
| 7 | **User Preferences (`S25`)** | `emailNotifications: true` | `PreferencesService.java` explicitly rejects `PUT /api/v1/me/preferences` with `{"emailNotifications": true}` returning `HTTP 400 VALIDATION_ERROR ("Invalid preferences")`. | Frontend removed the disabled toggle switch (replaced with a read-only `Email Delivery Policy` notice), persists supported MongoDB preferences (`theme`, `pageSize`), and labels `Table Density` as a local UI session preference. | Backend |
| 8 | **Backend Endpoints Outside 35 Approved Screens** | `POST /api/v1/products/import` & `GET /api/v1/exchange-rates` | Implemented in `IntegrationController.java` with MongoDB collections `product_import_jobs` (`1` doc) and `exchange_rate_snapshots` (`2` docs), but not part of the 35 approved Stitch design screens. | Not added as unapproved screens; documented for optional future expansion. | Product / Team |

---

## 2. MongoDB Collection Usage Audit (Live Container Inspection)

Direct inspection of Docker MongoDB 8.0 (`scwms` database) confirmed the following 5 collections:

| MongoDB Collection | Live Doc Count | Backend REST Exposure | Frontend Integration Status |
|---|---:|---|---|
| `user_preferences` | 6 | `GET /api/v1/me/preferences`, `PUT /api/v1/me/preferences` | **PASS** — `theme` (`LIGHT`/`DARK`/`SYSTEM`) and `pageSize` (`10`/`20`/`50`/`100`) verified live across browser refresh & re-login. |
| `purchase_order_messages` | 3 | `GET /api/v1/purchase-orders/{id}/correspondence` | **PASS** — Displayed in `S09` `Email Log` tab for `ADMIN` and `PO`. |
| `notifications` | 6 | **None** (no REST controller in `backend/`) | **BLOCKED** — Backend REST API required before frontend notification UI can be wired. |
| `product_import_jobs` | 1 | `POST /api/v1/products/import` | Out of scope of the 35 approved screens. |
| `exchange_rate_snapshots` | 2 | `GET /api/v1/exchange-rates` | Out of scope of the 35 approved screens. |

---

## 3. Gmail API & Email Delivery Verification Boundary

- **Verified End-to-End (PASS):** Approving a Purchase Order triggers backend `EmailQueue.java` to create a real record in MySQL `purchase_email_dispatches` (verified live on PO `#1` and PO `#4`, `recipient: audit.vendor@example.com`) and exposes it via `GET /api/v1/purchase-orders/{id}/correspondence` (`HTTP 200`), which renders in the `S09` `Email Log` tab.
- **Not Verified Locally (`BLOCKED` / External Credentials):** In the local isolated Docker environment, `GMAIL_ENABLED=false` (by design, to avoid storing OAuth credentials locally or sending emails to external recipients). Therefore `purchase_email_dispatches.status` is `DISABLED` (`mongo_synced=0`), and live external Gmail SMTP/OAuth transmission (`status: SENT` with `messageId` & `threadId`) requires the backend owner's authorized OAuth runtime environment and approved test recipient.

---

## 4. Public Deployment & Cloud Database Blockers

| Blocker | Details | Action Required | Owner |
|---|---|---|---|
| **No Public HTTPS Backend URL** | Spring Boot currently runs only on `http://localhost:8070`. Flutter Web is ready to switch cleanly via `--dart-define=API_BASE_URL=https://<backend-domain>` with zero hardcoded production URLs. | Deploy Spring Boot over HTTPS and provide the public base URL. | Backend / DevOps |
| **Production CORS & Cross-Site Cookie Policy** | Session cookie (`SCWMS_SESSION`) and CSRF cookie/header (`X-CSRF-TOKEN`) require `Access-Control-Allow-Origin` set to the exact hosted frontend origin, `Access-Control-Allow-Credentials: true`, and `SameSite=None; Secure` (if frontend and backend are on different domains) or same-site reverse proxy routing. | Configure `CORS_ALLOWED_ORIGINS` and cookie flags on the production backend host. | Backend / DevOps |
| **Cloud Database Verification (TiDB + MongoDB Atlas)** | Local verification passed against Docker MySQL 8.4 and MongoDB 8.0. Shared cloud DBs were intentionally untouched pending rotated team credentials and public deployment. | Run final smoke test once public backend connects to TiDB & MongoDB Atlas. | DB / Backend |
| **Approved Static Hosting Provider** | Frontend static bundle (`frontend/build/web`) is ready for Cloudflare Pages, Netlify, Vercel, or Firebase Hosting (requires SPA rewrite fallback to `index.html`). | Confirm team's approved free-tier hosting provider. | Team / User |
