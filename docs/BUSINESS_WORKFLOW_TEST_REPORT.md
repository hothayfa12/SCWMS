# SCWMS Real Business Workflow Test Report

> **Test Mode:** `USE_FIXTURES=false` (Zero production fixtures — all repository providers bound strictly to live Spring Boot REST APIs).
> **Stack:** Flutter Web (`http://localhost:8072`) → Spring Boot 4.0.10 (`origin/main` `989c6cb`, `http://localhost:8070`) → Docker MySQL 8.4 + MongoDB 8.0.
> **Execution Method:** Full workflows executed **through the live Flutter browser interface**, cross-checked against direct MySQL/MongoDB queries and independent mathematical calculations.

---

## 1. End-to-End Purchase & Receiving Workflow (Browser UI)

| Step | Role | Screen | UI Action Executed | Observed HTTP | Persisted MySQL Evidence | Status |
|---|---|---|---|---|---|---|
| 1 | `PO` | `S05` Suppliers | Add Supplier: `Audit UI Supplier 2026` (`audit.vendor@example.com`, `+971500001111`, `Dubai Logistics Park`) | `POST /api/v1/suppliers` → `201` | `suppliers.id = 2` | **PASS** |
| 2 | `PO` | `S03` Products | Add Product: `SKU-UI-AUDIT-01` (`Audit Barcode Scanner`, `Pack`, Sale `$500.00`), updated threshold to `5.000` | `POST /api/v1/products` → `201`; `PUT /api/v1/products/2` → `200` | `products.id = 2`, `sale_price = 500.0000`, `low_stock_threshold = 5.000` | **PASS** |
| 3 | `PO` | `S08` Create PO | Supplier `Audit UI Supplier 2026`, Warehouse `Central Hub`, Item `SKU-UI-AUDIT-01`, Qty `10` @ `$300.00` | `POST /api/v1/purchase-orders` → `201` | `purchase_orders.id = 4` (`PO-2026-389DAF1AE02F4CB0`), `total_usd = 3000.0000`, `DRAFT` | **PASS** |
| 4 | `PO` | `S09` PO Details | Click `Submit` | `POST /api/v1/purchase-orders/4/submit` → `200` | `status = PENDING_APPROVAL` | **PASS** |
| 5 | `ADMIN` | `S09` PO Details | Click `Approve` | `POST /api/v1/purchase-orders/4/approve` → `200` | `status = AWAITING_CONFIRMATION`; `purchase_email_dispatches.id = 2` (`recipient = audit.vendor@example.com`, `status = DISABLED`) | **PASS** |
| 6 | `ADMIN` | `S09` Email Log | Inspect `Email Log` tab | `GET /api/v1/purchase-orders/4/correspondence` → `200` | Displays correspondence entry for `audit.vendor@example.com` *(Fixed stale immediate refresh bug `AUDIT-04`)* | **PASS** |
| 7 | `PO` | `S09` PO Details | `Confirm Supplier` + `Mark In Transit` | `POST .../confirm-supplier` → `200`; `POST .../mark-in-transit` → `200` | `CONFIRMED` → `IN_TRANSIT` | **PASS** |
| 8 | `WO` | `S12` Receive Goods | **Batch 1 (Partial + Damaged):** Accepted `4`, Damaged `1` | `POST /api/v1/purchase-orders/4/receipts` → `201` | `receipts.id = 2`; PO `PARTIALLY_RECEIVED` | **PASS** |
| 9 | `WO` | `S12` Receive Goods | **Batch 2 (Complete):** Accepted `5`, Damaged `0` | `POST /api/v1/purchase-orders/4/receipts` → `201` | `receipts.id = 3`; PO `RECEIVED` (`version = 7`) | **PASS** |
| 10 | `WO` | `S13` Inventory & `S14` Movements | Inspect `SKU-UI-AUDIT-01` & movement ledger | `GET /api/v1/inventory` → `200`; `GET /api/v1/inventory/movements` → `200` | `usable = 9.000`, `reserved = 0.000`, `available = 9.000`, `damaged = 1.000`; both Goods Receipt movements logged | **PASS** |

---

## 2. End-to-End Sales, Insufficient Stock Guard, Cancellation & Shipment Workflow (Browser UI)

| Step | Role | Screen | UI Action Executed | Observed HTTP | Persisted MySQL Evidence | Status |
|---|---|---|---|---|---|---|
| 1 | `SO` | `S15` Customers | Add Customer: `Audit UI Customer 2026` (`buyer@example.com`, `Abu Dhabi Mall`) | `POST /api/v1/customers` → `201` | `customers.id = 3` | **PASS** |
| 2 | `SO` | `S18` Create SO | Attempt `Qty = 50` of `SKU-UI-AUDIT-01` (exceeds available `9`) | Blocked cleanly by client validation (`"Max 9"`, `"Requested quantity exceeds currently available stock."`, button disabled); Backend independently verified via API returning `409 INSUFFICIENT_STOCK` | Zero phantom order created | **PASS** |
| 3 | `SO` | `S18` Create SO #A | Order `Qty = 3` of `SKU-UI-AUDIT-01` (`$1,500.00`) | `POST /api/v1/sales-orders` → `201` | `sales_orders.id = 10` (`SO-2026-8C0B72CDDEB445ED`), `RESERVED`, `total = 1500.0000` | **PASS** |
| 4 | `SO` | `S19` SO Details | Cancel SO #A (`reason: "Audit cancel reservation test"`) | `POST /api/v1/sales-orders/10/cancel` → `200` | `sales_orders.id = 10` → `CANCELLED`; `shipments.id = 4` → `CANCELLED`; reserved `3` fully released back to `available = 9` | **PASS** |
| 5 | `SO` | `S18` Create SO #B | Order `Qty = 4` of `SKU-UI-AUDIT-01` (`$2,000.00`) | `POST /api/v1/sales-orders` → `201` | `sales_orders.id = 11` (`SO-2026-79F8FD560F074C4C`), `RESERVED`, `shipments.id = 5` (`SH-2026-0229AFBF559D44BA`) | **PASS** |
| 6 | `WO` | `S20`/`S21` Shipments | `Start Preparation` → `Dispatch` → `Confirm Delivery` | `200` → `200` → `200` | `shipments.id = 5` → `DELIVERED`; `sales_orders.id = 11` → `COMPLETED` (`version = 4`) | **PASS** |
| 7 | `WO` | `S13` Inventory (after reload) | Full browser reload (`page.reload()`) | `GET /api/v1/inventory` → `200` | `inventory_balances.id = 2`: `usable_physical = 5.000`, `reserved = 0.000`, `damaged = 1.000`, `available = 5.000` | **PASS** |
| 8 | `ADMIN` | `S22` Reports & `S24` Audit Log | Open Inventory/Sales/Procurement tabs, click `Export CSV`, inspect Audit Log | `GET /api/v1/reports/*` → `200`; `GET /api/v1/audit-log` → `200` | Procurement `$30,600.00` (`2` orders), Sales `$15,800.00` (`3` orders), `scwms_procurement_report.csv` exported, `62` audit events persisted (`audit_events.id = 53..62` match exact session actions) | **PASS** |

---

## 3. Independent Inventory & Financial Math Reconciliation

### Inventory Math (`SKU-UI-AUDIT-01`, Warehouse `1` `Central Hub`)

| Event | Usable Δ | Reserved Δ | Damaged Δ | Expected Usable | Expected Reserved | Expected Available (`U - R`) | Expected Damaged | Actual MySQL | Match |
|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| Initial | 0 | 0 | 0 | 0.000 | 0.000 | 0.000 | 0.000 | — | — |
| PO #4 Receipt 1 (`4` acc, `1` dmg) | +4 | 0 | +1 | 4.000 | 0.000 | 4.000 | 1.000 | Verified via S12/S13 | **EXACT** |
| PO #4 Receipt 2 (`5` acc, `0` dmg) | +5 | 0 | 0 | 9.000 | 0.000 | 9.000 | 1.000 | UI `9 / 0 / 9 / 1` | **EXACT** |
| SO #10 Reserve (`Qty = 3`) | 0 | +3 | 0 | 9.000 | 3.000 | 6.000 | 1.000 | UI `RESERVED` | **EXACT** |
| SO #10 Cancel | 0 | -3 | 0 | 9.000 | 0.000 | 9.000 | 1.000 | UI `CANCELLED`, res `0` | **EXACT** |
| SO #11 Reserve (`Qty = 4`) | 0 | +4 | 0 | 9.000 | 4.000 | 5.000 | 1.000 | UI `RESERVED` | **EXACT** |
| Shipment #5 Deliver (`Qty = 4`) | -4 | -4 | 0 | **5.000** | **0.000** | **5.000** | **1.000** | **`5.000 / 0.000 / 5.000 / 1.000`** | **EXACT (Zero double deduction)** |

### Financial Math Reconciliation

- **PO #4 Total:** `10 × $300.00 = $3,000.00` (MySQL `purchase_orders.total_usd = 3000.0000`) → **EXACT**
- **Monthly Purchases (Approved/Received):** PO #1 (`$27,600.00`) + PO #4 (`$3,000.00`) = **`$30,600.00`** (PO #2 `REJECTED` `$200` and PO #3 `CANCELLED` excluded) → Dashboard & Reports both display **`$30,600`** → **EXACT**
- **Monthly Sales (Active/Completed):** SO #1 (`$11,500.00`) + SO #4 (`$2,300.00`) + SO #11 (`$2,000.00`) = **`$15,800.00`** (SO #3 & SO #10 `CANCELLED` excluded) → Dashboard & Reports both display **`$15,800`** → **EXACT**

---

## 4. Concurrency, Idempotency, Rejection, CSRF & RBAC Live Verification

Executed live against `http://localhost:8070` (`audit_concurrency_live.py` + live browser checks):

| Test Case | Request / Scenario | Expected | Actual Observed | Status |
|---|---|---|---|---|
| **Missing CSRF Header** | `POST /api/v1/categories` without `X-CSRF-TOKEN` | `403 ACCESS_DENIED` | `403 ACCESS_DENIED` | **PASS** |
| **RBAC (`SO` → Audit Log)** | `SO` calls `GET /api/v1/audit-log` | `403 ACCESS_DENIED` | `403 ACCESS_DENIED` | **PASS** |
| **RBAC (`SO` → Purchase Orders)** | `SO` calls `GET /api/v1/purchase-orders` | `403 ACCESS_DENIED` | `403 ACCESS_DENIED` | **PASS** |
| **RBAC (`PO` → Create Customer)** | `PO` calls `POST /api/v1/customers` | `403 ACCESS_DENIED` | `403 ACCESS_DENIED` | **PASS** |
| **RBAC (`WO` → Employees)** | `WO` calls `GET /api/v1/employees` | `403 ACCESS_DENIED` | `403 ACCESS_DENIED` | **PASS** |
| **Idempotency-Key Replay** | Repeat `POST /api/v1/purchase-orders/2/submit` with identical `Idempotency-Key` | Same result (`ver=2`), no double transition | `200 (ver=2)` on both calls (`idempotent_match: true`) | **PASS** |
| **Optimistic Locking Conflict** | `POST /api/v1/purchase-orders/2/cancel` with stale `expectedVersion: 0` | `409 VERSION_CONFLICT` | `409 VERSION_CONFLICT ("Reload the resource and retry")` | **PASS** |
| **PO Rejection** | `ADMIN` rejects PO #2 (`expectedVersion: 2`) | `200 REJECTED` | `200 REJECTED` (MySQL `purchase_orders.id = 2` `REJECTED`) | **PASS** |
| **Invalid State Transition** | `ADMIN` tries approving already-`REJECTED` PO #2 | `409 INVALID_TRANSITION` | `409 INVALID_TRANSITION ("Action is not allowed in current state")` | **PASS** |
| **Insufficient Stock Enforcement** | `SO` orders `999999` units of Product `1` at authoritative price `$1150.0000` | `409 INSUFFICIENT_STOCK` | `409 INSUFFICIENT_STOCK ("Insufficient stock for product SKU-E2E-6AFA61")` | **PASS** |
| **Authoritative Price Guard** | `SO` submits manipulated unit price `$100.00` instead of `$1150.00` | `409 PRICE_CHANGED` | `409 PRICE_CHANGED ("Use the current product price")` | **PASS** |
| **Negative Quantity Guard** | `SO` submits quantity `-5` | `400 VALIDATION_ERROR` | `400 VALIDATION_ERROR ("Invalid decimal value")` | **PASS** |
| **Post-Logout Session Revocation** | `POST /api/v1/auth/logout` (`204`) followed by `GET /api/v1/products` + browser direct `/#/employees` | `401 INVALID_SESSION` + redirect to `/#/login` | API `401 INVALID_SESSION`; Browser auto-redirected to `#/login` | **PASS** |

---

## 5. Rapid Double-Click Duplicate Submission Protection (Live Browser Buttons)

All five critical mutating Flutter buttons were tested via back-to-back double clicks in the live browser while counting outgoing HTTP requests:

| Button & Screen | Role | Outgoing HTTP Request Count | Observed Result | Status |
|---|---|---:|---|---|
| **Save Customer** (`S15-Dialog`) | `SO` | **1** `POST /api/v1/customers` (`201`) | Exactly 1 `"DblClick Audit Co"` created (`3` total, no duplicate) | **PASS** |
| **Delete Customer** (`S15` Confirm Dialog) | `SO` | **1** `DELETE /api/v1/customers/4` (`204`) | Cleanly removed (`2` remaining) | **PASS** |
| **Submit for Approval** (`S09`, PO `#7`) | `PO` | **1** `POST /api/v1/purchase-orders/7/submit` (`200`) | Transitioned once to `PENDING_APPROVAL` | **PASS** |
| **Approve Order** (`S09`, PO `#6`) | `ADMIN` | **1** `POST /api/v1/purchase-orders/6/approve` (`200`) | Transitioned once to `AWAITING_CONFIRMATION`; `Email Log (1)` refreshed immediately | **PASS** |
| **Confirm Actual Receipt** (`S12`, PO `#6`, Qty `2`) | `WO` | **1** `POST /api/v1/purchase-orders/6/receipts` (`201`) | `SKU-UI-AUDIT-01` usable stock rose `5 -> 7` (NOT `9`, zero double receipt) | **PASS** |

---

## 6. Two-Tab Concurrency & Stale Version `HTTP 409 VERSION_CONFLICT` (Live Browser)

1. Created Draft PO `#8` (`PO-2026-4CE06882960C4F4E`, Qty `1` @ `$300.00`) as `PO` and opened `http://localhost:8072/#/purchase-orders/8` simultaneously in **Tab 1** and **Tab 2** (both holding `DRAFT`, `version = 1`).
2. **Tab 1** clicked `Submit for Approval` → `HTTP 200` (`Pending Approval`, `version = 2`).
3. Stale **Tab 2** clicked `Submit for Approval` → backend returned **`HTTP 409 VERSION_CONFLICT`** (`"Reload the resource and retry"`).
4. **Tab 2 UI Handling Verified (`PASS`):** Kept order visible, rendered inline red `ErrorStateBanner` (`"Reload the resource and retry"`, `Error code: VERSION_CONFLICT`, `Retry` button) + SnackBar (`"Conflict (VERSION_CONFLICT): Reload the resource and retry"`, `Reload` action).
5. Clicking **`Retry`** in Tab 2 reloaded PO `#8` cleanly to authoritative `Pending Approval` (PO `#8` then cancelled to keep test state clean).

---

## 7. Backend Unavailability, Form Preservation, Slow/Timeout/500 & Recovery

| Scenario | Execution Method | Observed Behavior | Status |
|---|---|---|---|
| **Backend Stopped (`ERR_CONNECTION_REFUSED`) during Form Save** | Live Browser (`:8070` stopped, `SO` clicks `Save Customer` on `"Offline Form Keep"`) | Modal stayed open (no false success, no crash, no infinite spinner), displayed `"Unable to reach the SCWMS server. Verify that the backend is running and accessible."`, and **preserved all 5 typed form fields intact**. | **PASS** |
| **Backend Stopped during Route Load** | Live Browser (`:8070` stopped, navigate to `#/sales-orders`) | Rendered `ErrorStateBanner` (`Error code: NETWORK_ERROR`) with `Retry` button; zero infinite loading or blank screen. | **PASS** |
| **Recovery + Mid-Session `401` Session Expiration** | Live Browser (`:8070` restarted, click `Retry` on `#/sales-orders`) | `GET /api/v1/sales-orders` returned `HTTP 401` (invalidated session) → **`AUDIT-02` auto-redirected to `#/login`** with `"Your session expired. Please sign in again."` → Re-login recovered `#/sales-orders` to `HTTP 200` (`5` rows). | **PASS** |
| **Slow Response, Request Timeout (`receiveTimeout`), HTTP `500` & `Retry` Recovery** | Automated Widget Test (`test/release_audit_test.dart` on `CustomersScreen`) | Slow `Completer` displayed `CircularProgressIndicator`; `receiveTimeout` cleared spinner & rendered `NETWORK_ERROR` + `Retry`; `HTTP 500` rendered `Simulated server error 500` + `Retry`; final `Retry` recovered cleanly to `DataTable`. *(Note: browser sandbox omits `page.route()`, so slow/500/timeout fault injection is verified via Flutter widget integration test rather than browser proxy.)* | **PASS (Automated Widget Test)** |
