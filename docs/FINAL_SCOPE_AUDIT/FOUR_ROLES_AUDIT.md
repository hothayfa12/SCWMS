# 03 — Four-Role Authorization & Functional Audit (`ADMIN`, `PO`, `WO`, `SO`)

> **Audit Date:** 2026-12-24 | **Mode:** Audit-Only (`USE_FIXTURES=false`)
> **Branch / Commits:** `feature/flutter-frontend` (`88c4c44` + local audit repairs) against `origin/main` (`989c6cb`)
> **Classifications:** `PASS` | `PARTIAL` | `FAIL` | `BLOCKED` | `NOT TESTED` | `OUT OF SCOPE`

---

## 1. Role-to-Navigation & Permission Source-of-Truth Verification

Both Flutter navigation visibility (`frontend/lib/app/shell/app_shell.dart` L26–L116, L212–L222) and route guards (`frontend/lib/app/router/app_router.dart` L49–L92; `frontend/lib/core/auth/user_profile.dart` L68–L91) are driven dynamically by the `permissions[]` list returned by `GET /api/v1/auth/me` — never hardcoded role-name bypasses.

| Nav Item (`app_shell.dart`) | Route | Required Permission | ADMIN | PO | WO | SO |
|---|---|---|:-:|:-:|:-:|:-:|
| Dashboard | `/dashboard` | *(authenticated)* | Visible (`S02`) | Visible (`S02-PO`) | Visible (`S02-WO`) | Visible (`S02-SO`) |
| Products | `/products` | `PRODUCT_READ` | Visible (RO) | Visible (CRUD) | Visible (RO) | Visible (RO) |
| Suppliers | `/suppliers` | `SUPPLIER_READ` | Visible (RO) | Visible (CRUD) | Hidden | Hidden |
| Purchase Orders | `/purchase-orders` | `PURCHASE_READ` | Visible (Approve/Reject/Cancel) | Visible (Create/Submit/Confirm/Revise/Payment) | Visible (Receive only) | Hidden |
| Warehouses | `/warehouses` | `WAREHOUSE_READ` | Visible (CRUD + Assign) | Visible (RO) | Visible (Assigned only) | Visible (RO) |
| Inventory | `/inventory` | `INVENTORY_READ` | Visible (All WH) | Visible (All WH) | Visible (Assigned WH only) | Visible (All WH) |
| Stock Movements | `/inventory/movements` | `MOVEMENT_READ` | Visible (All WH) | Hidden | Visible (Assigned WH only) | Hidden |
| Customers | `/customers` | `CUSTOMER_READ` | Visible (RO) | Hidden | Hidden | Visible (CRUD) |
| Sales Orders | `/sales-orders` | `SALE_READ` | Visible (RO) | Hidden | Visible (Assigned WH RO) | Visible (Create/Cancel) |
| Shipments | `/shipments` | `SHIPMENT_READ` | Visible (RO) | Hidden | Visible (Prepare/Dispatch/Deliver) | Visible (RO) |
| Reports | `/reports` | `REPORT_INVENTORY \|\| REPORT_PROCUREMENT \|\| REPORT_SALES` | Visible (All 3 tabs) | Visible (Inventory + Procurement) | Visible (Inventory only, scoped) | Visible (Sales only) |
| Employees | `/employees` | `USER_MANAGE` | Visible (CRUD + Status + WH) | Hidden | Hidden | Hidden |
| Audit Log | `/audit-log` | `AUDIT_READ` | Visible | Hidden | Hidden | Hidden |
| My Account / Logout | `/account` | *(authenticated)* | Visible | Visible | Visible | Visible |

> **University Navigation Requirement Check:** ADMIN accesses **14 functional routes** (13 main sidebar items + My Account), far exceeding the `>= 7` pages requirement.

---

## 2. Independent Four-Role Verification Matrix (Fresh `2026-12-24` Evidence)

| Dimension | ADMIN (Administrator) | PO (Procurement Officer) | WO (Warehouse Officer) | SO (Sales Officer) |
|---|---|---|---|---|
| **Live Login (`POST /auth/login`)** | `200 OK`, `role=ADMIN` (**PASS**) | `200 OK`, `role=PO` (**PASS**) | `200 OK`, `role=WO`, `warehouses=["1"]` (**PASS**) | `200 OK`, `role=SO` (**PASS**) |
| **Role-Specific Dashboard (`GET /dashboard`)** | `S02`: KPIs + Inventory/Procurement/Sales charts + Pending Approvals (**PASS**) | `S02-PO`: Procurement KPIs + Draft/Pending PO queues (**PASS**) | `S02-WO`: Scoped WH-1 KPIs + Inbound/Outbound queues (**PASS**) | `S02-SO`: Sales KPIs + Recent SOs + Shipment tracking (**PASS**) |
| **Sidebar & Route Guards (`app_router.dart`)** | All 13 nav items + `/account`; zero forbidden nav links (**PASS**) | 6 nav items + `/account`; `/customers`, `/sales-orders`, `/shipments`, `/inventory/movements`, `/employees`, `/audit-log` redirect to `/forbidden` (**PASS**) | 7 nav items + `/account`; `/suppliers`, `/customers`, `/employees`, `/audit-log` redirect to `/forbidden` (**PASS**) | 7 nav items + `/account`; `/suppliers`, `/purchase-orders`, `/inventory/movements`, `/employees`, `/audit-log` redirect to `/forbidden` (**PASS**) |
| **Direct URL & Server-Side Auth (`2026-12-24` Live API)** | `GET /audit-log` → `200`; `POST /products` → `403` (cannot mutate catalog directly) (**PASS**) | `GET /employees` → `403`; `GET /customers` → `403`; `GET /audit-log` → `403`; self-approve own PO → `403` (**PASS**) | `GET /employees` → `403`; `GET /suppliers` → `403`; `GET /warehouses/2` → `404`; `GET /inventory?warehouseId=2` → `404` (**PASS**) | `GET /purchase-orders` → `403`; `GET /audit-log` → `403`; `GET /inventory/movements` → `403` (**PASS**) |
| **Authorized Mutations Verified Live (`2026-12-24`)** | Approve PO #9 (`200`), Reject PO #10 (`200`), View Audit (`99` events) (**PASS**) | Create PO #9 (`201`), Submit (`200`), Confirm Supplier (`200`), Mark In Transit (`200`), Revise Rejected PO #10 (`200`), Cancel PO #10 (`200`) (**PASS**) | Partial + Damaged Receipt 1 (`201`), Complete Receipt 2 (`201`), Shipment #7 Prepare (`200`), Dispatch (`200`), Deliver (`200`) (**PASS**) | Create Customer #5 (`201`), Overbooking Rejected (`409`), SO #1 Reserve (`201`) & Cancel (`200`), SO #2 Reserve (`201`) (**PASS**) |
| **Warehouse Scope Enforcement** | Global (`All Warehouses`) (**PASS**) | Global read on warehouses/inventory (**PASS**) | Strictly scoped to WH #1 (`404` anti-enumeration on WH #2) (**PASS**) | Global read on stock availability for sales reservation (**PASS**) |
| **Financial Visibility** | Sees purchase & sales financial totals (**PASS**) | Sees purchase totals & supplier pricing (**PASS**) | **Financials masked/absent** on WO dashboard, receiving, shipments, and inventory report (**PASS**) | Sees sales totals; blocked from purchase costs (`403`) (**PASS**) |
| **Loading / Empty / Error / Retry States** | Handled via `AsyncStateView` (`async_state_view.dart`) + widget tests (**PASS**) | Handled via `AsyncStateView` + widget tests (**PASS**) | Handled via `AsyncStateView` + widget tests (**PASS**) | Handled via `AsyncStateView` + widget tests (**PASS**) |
| **Live Browser Session Verification (`2026-12-24`)** | **BLOCKED** *(Chrome `DevToolsActivePort` unavailable after host restart; see §4)* | **BLOCKED** *(same)* | **BLOCKED** *(same)* | **BLOCKED** *(same)* |

---

## 3. Frontend Permission vs. Backend Authorization Findings

| Finding ID | Owner | Severity | Description & Verification |
|---|---|---|---|
| **FE-01** | **FRONTEND** | `HIGH` | On `S09` (`purchase_order_details_screen.dart`), backend returns `"EDIT"` inside `allowedActions[]` for `PO` on `DRAFT` / `AWAITING_CONFIRMATION` / `CONFIRMED` orders (confirmed live on PO #10 after `Revise`: `["EDIT","SUBMIT","CANCEL"]`), but Flutter renders no `Edit Order` button and does not call `PATCH /api/v1/purchase-orders/{id}`. Not a security leak, but a missing authorized action. |
| **FE-RBAC-OK** | **FRONTEND** | `INFO` | Zero frontend RBAC leaks found across `app_shell.dart`, `app_router.dart`, and `user_profile.dart`. Unit tests (`test/core_test.dart`, `test/release_audit_test.dart`, `test/phase3_test.dart`, `test/phase4_test.dart` — `35/35 PASS` on `2026-12-24`) verify route redirects and action-button gating per role. |
| **BE-AUTH-OK** | **BACKEND** | `INFO` | Backend strictly enforces role permissions (`403`) and anti-enumeration warehouse scoping (`404` on unassigned warehouse IDs) independently of the UI. |
| **BE-08** | **BACKEND** | `MEDIUM` | Backend `EmployeeService` permits saving an active `WO` with empty `warehouseIds: []`, violating `database/verify.sql` rule `"warehouse staff have a warehouse scope"`. Frontend `employee_dialog.dart` already requires at least one warehouse for `WO`, but backend should enforce it server-side too. |

---

## 4. Honesty Note on `2026-12-24` Live Browser Verification

- All **server-side four-role logins, RBAC denials (`403`), warehouse scope blocks (`404`), and end-to-end mutations** were freshly executed and passed on **`2026-12-24T09:17:18Z`** (`fresh_e2e_api_20261224.json`).
- All **35 Flutter automated widget/unit tests** covering role guards, dashboards, and action visibility were freshly executed and passed on **`2026-12-24 11:10`** (`fresh_flutter_and_mvn_20261224.txt`).
- A **fresh `2026-12-24` interactive Chrome DevTools session** could **NOT** be attached because Chrome was not running with remote debugging after host restart (`DevToolsActivePort` missing) and Playwright is not installed locally. In strict compliance with audit rules, previous `2026-12-23` browser runs are **not** recycled as `2026-12-24` browser PASS evidence.
