# 03 — Four-Role Final Verification (`ADMIN`, `PO`, `WO`, `SO`)

> **Verification Date:** `2026-12-24` | **Environment:** Real Chrome Playwright + Spring Boot `:8070` (`USE_FIXTURES=false`) + Docker MySQL 8.4 + Docker MongoDB 8.0

---

## 1. Independent Four-Role Verification Matrix

| Verification Dimension | `ADMIN` (Administrator) | `PO` (Procurement Officer) | `WO` (Warehouse Officer) | `SO` (Sales Officer) |
|---|---|---|---|---|
| **Live Chrome UI Login (`S01`)** | **PASS** (`01_admin_dashboard_1440.png`) | **PASS** (`16_s02_po_fixed_table_1440.png`) | **PASS** (`13_wo_dashboard_1440.png`) | **PASS** (`14_so_dashboard_1440.png`) |
| **Role-Specific Dashboard** | `S02`: Live Sales `$17,300`, Purchases `$33,600`, Charts, Pending Approvals (**PASS**) | `S02-PO`: Live Procurement KPIs, Chart, Unclipped Open POs Table (**PASS**) | `S02-WO`: Scoped WH-1 KPIs, Workload Chart, Zero Financials (**PASS**) | `S02-SO`: Live Sales `$17,300`, Fulfillment Chart, Open SOs (**PASS**) |
| **Sidebar Visibility (`app_shell.dart`)** | 13 main items + Account (`14` total routes) (**PASS**) | 6 main items + Account (**PASS**) | 7 main items + Account (**PASS**) | 7 main items + Account (**PASS**) |
| **Direct URL Protection (Live Chrome)** | `#/purchase-orders/9/edit` → `#/forbidden` (`02_admin_forbidden_po_edit.png`) (**PASS**) | `#/employees` → `#/forbidden` (**PASS**) | `#/suppliers` & `#/purchase-orders/9/edit` → `#/forbidden` (**PASS**) | `#/purchase-orders` → `#/forbidden` (**PASS**) |
| **Server-Side RBAC & Scope (Live API)** | `POST /products` → `403`, `PATCH /purchase-orders/14` → `403`, `GET /audit-log` → `200` (**PASS**) | `GET /employees`, `/customers`, `/audit-log` → `403`, self-approve → `403` (**PASS**) | `GET /employees`, `/suppliers`, `PATCH /purchase-orders/14` → `403`; WH #2 `/warehouses/2` & `/inventory?warehouseId=2` → `404` (**PASS**) | `GET /purchase-orders`, `/audit-log`, `/inventory/movements`, `PATCH /purchase-orders/14` → `403` (**PASS**) |
| **Authorized Write Flows Verified Live** | Approve/Reject PO, Create/Edit Warehouse, Create/Assign/Disable Employee, CSV Export (**PASS**) | Create/Edit Draft & Approved PO (`FE-01`), Submit, Revise, Confirm, In-Transit, Payment Status, Cat/Unit/Offer CRUD (**PASS**) | Partial + Damaged Receipt (idempotent), Shipment Prepare/Dispatch/Deliver (zero double deduction), Forced Password Change (`S01-Force`), Profile & Dark Mode reload persistence (**PASS**) | Create Customer, Overbooking `409`, SO Reserve & Cancel Release, Create SO #2 (**PASS**) |
| **Financial Data Masking** | Full visibility (**PASS**) | Procurement costs visible (**PASS**) | All monetary columns masked/omitted (**PASS**) | Sales totals visible; purchase costs blocked `403` (**PASS**) |
| **UI Sign Out & Session Invalidation** | Real Sign Out verified (`401` post-logout) (**PASS**) | Verified (**PASS**) | Real Chrome Sign Out → `#/login` + `401` post-logout (**PASS**) | Verified (**PASS**) |

---

## 2. Frontend vs. Backend Authorization Verdict
- **Frontend Authorization (`app_router.dart`, `user_profile.dart`, `app_shell.dart`):** **100% PASS** — every route (including newly added `/purchase-orders/:id/edit` and `/purchase-orders/new`) enforces exact backend permission tokens (`PURCHASE_MANAGE`, `USER_MANAGE`, `AUDIT_READ`, etc.) with zero role leaks.
- **Backend Authorization:** **PASS** on all tested endpoints (`403`/`404` enforced server-side independently of UI), with only one non-blocking backend validation gap documented for the backend owner (`BE-08`: active `WO` allowed with empty `warehouseIds` on API if bypassing frontend).
