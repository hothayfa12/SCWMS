# 05 — Live API Integration & End-to-End Business Workflow Audit

> **Audit Date:** `2026-12-24T09:17:18Z` (`2026-12-24 11:17 +02:00`)
> **Environment:** Spring Boot `4.0.10` (`origin/main` `989c6cb`, `http://localhost:8070`) + Docker MySQL `8.4` (`127.0.0.1:3306`) + Docker MongoDB `8.0` (`127.0.0.1:27017`) + Flutter Web Production Build (`USE_FIXTURES=false`, `http://localhost:8072`)
> **Raw Evidence Files:** `fresh_e2e_api_20261224.json`, `fresh_verify_sql_20261224.txt`

---

## 1. Backend Health, CORS & Static Web Asset Verification (`2026-12-24`)

| Check | Endpoint / Target | Actual Result | Status |
|---|---|---|---|
| Spring Boot Actuator Health | `GET http://localhost:8070/actuator/health` | `200 OK` — `{"groups":["liveness","readiness"],"status":"UP"}` | **PASS** |
| CORS Preflight (Session Cookies) | `OPTIONS http://localhost:8070/api/v1/auth/me` (`Origin: http://localhost:8072`) | `200 OK` — `Access-Control-Allow-Origin: http://localhost:8072`, `Access-Control-Allow-Credentials: true`, `Access-Control-Allow-Methods: GET,POST,PATCH,PUT,DELETE,OPTIONS` | **PASS** |
| Production Flutter Web Assets | `GET /`, `GET /favicon.ico`, `GET /main.dart.js` on `:8072` | All `200 OK` (`favicon.ico` 404 permanently fixed) | **PASS** |

---

## 2. Live Database Balance Progression (`SKU-UI-AUDIT-01`, Warehouse #1)

All numbers below were queried live from `GET /api/v1/inventory` and cross-checked with `database/verify.sql` right after the E2E workflow:

| Workflow Stage | Operation Executed | Usable | Reserved | Available | Damaged | Incoming | Expected vs Actual |
|---|---|---:|---:|---:|---:|---:|---|
| **0. Baseline (Before)** | Initial isolated local DB state | `7.000` | `0.000` | `7.000` | `1.000` | `0.000` | Baseline recorded |
| **1. Procurement Receive (PO #9)** | Qty `6` ordered (`$300` each): Receipt #1 (`4` accepted + `1` damaged) + Receipt #2 (`1` accepted) → `RECEIVED` | `12.000` | `0.000` | `12.000` | `2.000` | `0.000` | `+5` usable (`7→12`), `+1` damaged (`1→2`) — **EXACT MATCH** |
| **2. Sales Order #1 Reserve** | Create SO #1 for qty `2` | `12.000` | `2.000` | `10.000` | `2.000` | `0.000` | `+2` reserved, `-2` available (`12→10`) — **EXACT MATCH** |
| **3. Sales Order #1 Cancel** | Cancel SO #1 prior to dispatch | `12.000` | `0.000` | `12.000` | `2.000` | `0.000` | `-2` reserved, `+2` available (`10→12`) — **SINGLE RELEASE PASS** |
| **4. Sales Order #2 Dispatch** | Create SO #2 for qty `3` → Shipment #7 Prepare → Dispatch | `9.000` | `0.000` | `9.000` | `2.000` | `0.000` | `-3` usable (`12→9`), `-3` reserved (`3→0`) — **EXACT MATCH** |
| **5. Sales Order #2 Deliver** | Shipment #7 Deliver | `9.000` | `0.000` | `9.000` | `2.000` | `0.000` | `0` extra deduction (`zero_double_deduction: true`) — **PASS** |

---

## 3. Complete End-to-End Business Workflow Results (`2026-12-24`)

### A. Procurement Lifecycle (PO #9 + Reject/Revise PO #10)

| Step | Actor | HTTP Call | Actual Status | Verification Outcome |
|---|---|---|---|---|
| Create Draft PO #9 (qty `6`) | PO | `POST /api/v1/purchase-orders` | `201` | **PASS** (`poId: "9"`) |
| Submit PO #9 | PO | `POST /api/v1/purchase-orders/9/submit` | `200` | **PASS** |
| Self-Approval Block | PO | `POST /api/v1/purchase-orders/9/approve` | `403` | **PASS** (non-creator ADMIN enforced) |
| Approve PO #9 | ADMIN | `POST /api/v1/purchase-orders/9/approve` | `200` | **PASS** |
| Confirm Supplier | PO | `POST /api/v1/purchase-orders/9/confirm-supplier` | `200` | **PASS** |
| Mark In Transit | PO | `POST /api/v1/purchase-orders/9/mark-in-transit` | `200` | **PASS** (zero premature stock increment) |
| Partial + Damaged Receipt #1 (`4` acc, `1` dmg) | WO | `POST /api/v1/purchase-orders/9/receipts` | `201` | **PASS** |
| Duplicate Receipt Replay (same `Idempotency-Key`) | WO | `POST /api/v1/purchase-orders/9/receipts` | `201` | **PASS** (`receipt1_same_receipt_id: true`, zero duplicate stock) |
| Complete Receipt #2 (`1` acc) | WO | `POST /api/v1/purchase-orders/9/receipts` | `201` | **PASS** (`final_po_status: "RECEIVED"`) |
| Over-Receipt Attempt | WO | `POST /api/v1/purchase-orders/9/receipts` | `409` | **PASS** (over-receiving blocked) |
| Reject PO #10 + Revise Back to Draft + Cleanup Cancel | ADMIN / PO | `/reject` → `/revise` → `/cancel` | `200` / `200` / `200` | **PASS** (Revised PO returned `status: "DRAFT"`, `allowedActions: ["EDIT","SUBMIT","CANCEL"]`) |

### B. Sales & Shipment Lifecycle (Customer #5, SO #1, SO #2, Shipment #7)

| Step | Actor | HTTP Call | Actual Status | Verification Outcome |
|---|---|---|---|---|
| Create Isolated Test Customer #5 | SO | `POST /api/v1/customers` | `201` | **PASS** (`customerId: "5"`) |
| Insufficient Stock Rejection (qty `9999`) | SO | `POST /api/v1/sales-orders` | `409` | **PASS** (`code: "INSUFFICIENT_STOCK"`) |
| Create SO #1 (qty `2`, atomic reservation) | SO | `POST /api/v1/sales-orders` | `201` | **PASS** (`available: 10.000`, `reserved: 2.000`) |
| Cancel SO #1 (single reservation release) | SO | `POST /api/v1/sales-orders/{id}/cancel` | `200` | **PASS** (`available: 12.000`, `reserved: 0.000`) |
| Create SO #2 (qty `3`, generates Shipment #7) | SO | `POST /api/v1/sales-orders` | `201` | **PASS** (`shipmentId: "7"`) |
| Prepare Shipment #7 | WO | `POST /api/v1/shipments/7/prepare` | `200` | **PASS** |
| Dispatch Shipment #7 | WO | `POST /api/v1/shipments/7/dispatch` | `200` | **PASS** (`usable: 9.000`, `reserved: 0.000`) |
| Duplicate Dispatch (same `Idempotency-Key`) | WO | `POST /api/v1/shipments/7/dispatch` | `200` | **PASS** (idempotent replay, zero double deduction) |
| Second Dispatch Attempt (new key) | WO | `POST /api/v1/shipments/7/dispatch` | `409` | **PASS** (invalid transition blocked) |
| Deliver Shipment #7 | WO | `POST /api/v1/shipments/7/deliver` | `200` | **PASS** (`usable: 9.000`, `zero_double_deduction: true`) |

### C. Movements, Audit Logs, Reports & MySQL Integrity (`verify.sql`)

| Verification Item | Actual Fresh `2026-12-24` Output | Status |
|---|---|---|
| Stock Movements (`GET /api/v1/inventory/movements`) | `200 OK` — `13` immutable ledger records | **PASS** |
| Audit Log (`GET /api/v1/audit-log`) | `200 OK` — `99` audit events | **PASS** |
| Inventory Report (`GET /api/v1/reports/inventory`) | `200 OK` — Separate by-unit totals: `Pack` (`usable: 9.000, reserved: 0.000, available: 9.000, damaged: 2.000`) & `Piece` (`usable: 18.000, reserved: 2.000, available: 16.000, damaged: 2.000`) | **PASS** |
| Sales Report (`GET /api/v1/reports/sales`) | `200 OK` — `orderCount: 4`, `currency: USD`, `total: 17300.0000` | **PASS** |
| Procurement Report (`GET /api/v1/reports/procurement`) | `200 OK` — `orderCount: 4`, `currency: USD`, `total: 33000.0000` | **PASS** |
| **MySQL `database/verify.sql`** | **22 / 22 invariant checks returned `0` problems** (stock sum, reservations, PO totals, receipt links, no self-approval, sales totals, single dispatch, WO warehouse scope, unit scale) | **PASS** |

---

## 4. API Endpoint Coverage Accounting (`origin/main` `989c6cb`)

- **Total Backend REST Endpoints Implemented:** `61`
- **Wired in Flutter Frontend:** `57 / 61` (**93%**)
- **Mandatory Core Endpoints Wired:** `56 / 57` (**98%**)
  - **Only Unwired Mandatory Endpoint (`FE-01`):** `PATCH /api/v1/purchase-orders/{id}` (Edit PO in `DRAFT` / `AWAITING_CONFIRMATION` / `CONFIRMED`).
- **Unwired Conditional / Deferred Endpoints (`3`):**
  1. `POST /api/v1/products/import` (Bulk Product CSV Import — deferred in `agent.md:72`)
  2. `GET /api/v1/exchange-rates` (FX Conversion — deferred in `agent.md:71`)
  3. `GET /api/v1/integrations/status` (Diagnostics — admin/backend check)
