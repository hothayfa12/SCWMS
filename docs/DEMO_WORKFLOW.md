# SCWMS — University Presentation & Live Demonstration Workflow

## Pre-Demo Checklist (2 Minutes Before Presentation)
1. Confirm Docker containers `scwms-mysql-1` and `scwms-mongodb-1` are running (`docker ps`).
2. Confirm Spring Boot is `UP` on `http://localhost:8070/actuator/health`.
3. Confirm Flutter Web (`USE_FIXTURES=false`) is serving on `http://localhost:8072`.
4. Open Chrome at `1440×900` to `http://localhost:8072/#/login`.

---

## 8-Minute End-to-End Live Demo Script

### Scene 1 — Procurement Officer (`PO`): Create & Submit Purchase Order (1.5 min)
1. Sign in as `PO` → show **S02-PO Dashboard**.
2. Open **S03 Products** & **S05 Suppliers** (point out real MySQL data).
3. Open **S08 Create Purchase Order** → select supplier, `Central Hub`, product, qty `20` → Create Draft → **Submit for Approval**.
4. Highlight that `PO` **cannot approve** their own order (RBAC separation of duties).

### Scene 2 — Administrator (`ADMIN`): Approve PO & Manage System (1.5 min)
1. Sign in as `ADMIN` → show **S02 Admin Dashboard** (live KPIs).
2. Open **S09 Purchase Order Details** → click **Approve** (status → `Awaiting Confirmation`).
3. Briefly show **S23 Employees** (roles & warehouse scopes) and **S10 Warehouses**.

### Scene 3 — Warehouse Officer (`WO`): Receive Goods with Damaged Split (1.5 min)
1. Sign in as `WO` → highlight **financial columns are masked** (`Total` hidden) and **RBAC protection** (navigate to `#/employees` → immediate `#/forbidden`).
2. Open **S12 Receive Goods** → enter `18` accepted + `2` damaged → Confirm Receipt.
3. Open **S13 Inventory** → show `Usable +18`, `Available +18`, `Damaged +2` (damaged is NOT sellable!).
4. Open **S14 Stock Movements** → show immutable `PURCHASE_RECEIPT` record.

### Scene 4 — Sales Officer (`SO`): Atomic Stock Reservation & Overbooking Guard (1.5 min)
1. Sign in as `SO` → open **S15 Customers** → **S16 Customer Details** (multiple delivery addresses).
2. Open **S18 Create Sales Order**:
   - First enter qty `999` → show real-time overbooking guard (and backend `409 INSUFFICIENT_STOCK` protection).
   - Enter qty `5` → **Reserve & Create Order** → show `RESERVED` status and linked Shipment.
3. Check **S13 Inventory** → `Usable` unchanged, `Reserved +5`, `Available -5`.

### Scene 5 — Warehouse Officer (`WO`): Shipment Lifecycle without Double Deduction (1 min)
1. Sign in as `WO` → open **S20 Shipments** → **S21 Shipment Details**.
2. Execute **Start Preparation** (no stock change) → **Confirm Dispatch** (`Usable -5`, `Reserved -5`, `SALE_DISPATCH` movement) → **Confirm Delivery** (SO `COMPLETED`, **no second deduction**).

### Scene 6 — Administrator (`ADMIN`): Reports, CSV Export & Audit Log (1 min)
1. Sign in as `ADMIN` → open **S22 Reports** → switch across **Inventory / Sales / Procurement** tabs → click **Export CSV** (show real CSV download).
2. Open **S24 Audit Log** → show complete, immutable, chronological record of every demo action just performed.
