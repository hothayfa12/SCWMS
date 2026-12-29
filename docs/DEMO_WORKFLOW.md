# SCWMS — University Presentation & Live Demonstration Workflow (5–7 Minutes)

## Pre-Demo Checklist (2 Minutes Before Defense)
1. Confirm Docker containers `scwms-mysql-1` and `scwms-mongodb-1` are running (`docker ps`).
2. Confirm Spring Boot is `UP` on `http://localhost:8070/actuator/health`.
3. Confirm Flutter Web production build (`USE_FIXTURES=false`) is serving on `http://localhost:8072`.
4. Open Chrome at `1440×900` to `http://localhost:8072/#/login`.

---

## 6-Minute End-to-End Live Demo Script

### Scene 1 — Procurement Officer (`PO`): Create, Edit (`FE-01`) & Submit Purchase Order (1.5 min)
1. Sign in as `PO` → show **S02-PO Dashboard** (live KPIs, chart, Open POs table).
2. Briefly show **S03 Products** (with Categories & Units tabs) and **S05 Suppliers**.
3. Open **S08 Create Purchase Order** → create a draft PO → land on **S09 Purchase Order Details**.
4. Click **`Edit Order`** (`FE-01`) → demonstrate prefilled **S08 Edit Mode**, update quantity/price, and click **`Save & Submit for Approval`**.
5. Point out separation of duties: `PO` cannot approve their own order.

### Scene 2 — Administrator (`ADMIN`): Reject → Revise → Approve & Post-Approval Reset Rule (1 min)
1. Sign in as `ADMIN` → show **S02 Admin Dashboard** (live Monthly Sales/Purchases chart + Pending Approvals).
2. Open **S09** → approve the PO (status → `Awaiting Confirmation`; outbound supplier email queued in Email Log tab).
3. Briefly show **S23 Employees** (roles & warehouse scope) and **S10 Warehouses**.
4. *(Optional highlight)* As `PO`, click **`Edit Order`** on an approved PO to show the amber warning banner explaining that saving edits resets the PO to `DRAFT` for mandatory Admin re-approval.

### Scene 3 — Warehouse Officer (`WO`): Receive Goods with Accepted/Damaged Split (1 min)
1. Sign in as `WO` → highlight **financial masking** (prices/totals hidden) and **RBAC direct-URL protection** (`#/employees` → `#/forbidden`).
2. Open **S12 Receive Goods** → enter partial accepted + damaged quantities → confirm receipt.
3. Open **S13 Inventory** (`Usable`, `Reserved`, `Available`, `Damaged`) and **S14 Stock Movements** (append-only `PURCHASE_RECEIPT` ledger).

### Scene 4 — Sales Officer (`SO`): Atomic Stock Reservation & Overbooking Guard (1 min)
1. Sign in as `SO` → show **S15 Customers** / **S16 Customer Details** (multiple delivery addresses).
2. Open **S18 Create Sales Order**:
   - Enter excessive quantity → show real-time overbooking block (`409 INSUFFICIENT_STOCK`).
   - Enter valid quantity → **Reserve & Create Order** → show `RESERVED` status and linked Shipment.
3. Show **S13 Inventory**: `Reserved` increased and `Available` decreased immediately while `Usable` stays unchanged until dispatch.

### Scene 5 — Warehouse Officer (`WO`): Shipment Dispatch & Delivery (No Double Deduction) (0.75 min)
1. Sign in as `WO` → open **S20 Shipments** → **S21 Shipment Details**.
2. Execute **Start Preparation** → **Confirm Dispatch** (`Usable` deducted once, `SALE_DISPATCH` recorded) → **Confirm Delivery** (SO `COMPLETED`, zero second deduction).

### Scene 6 — Administrator (`ADMIN`): Reports (By-Unit), CSV Export, Settings & Audit Log (0.75 min)
1. Open **S22 Reports** → highlight separate **Totals by Unit of Measure** (`Pack` vs `Piece` never summed across units) → click **Export CSV**.
2. Open **S24 Audit Log** → show immutable chronological trace of every demo action.
3. Open **S25 My Account** → switch to **Security** tab → toggle **Dark Mode** & **Page Size**, save, and reload browser to demonstrate real MongoDB persistence.
