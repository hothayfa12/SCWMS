# SCWMS — User Guide

## System Roles & Capabilities

| Role | Access Scope | Primary Workflows |
|---|---|---|
| **Administrator (`ADMIN`)** | All warehouses & system management | Approve/Reject POs, Manage Warehouses & Employees (`S23`), View All Reports (`S22`) & CSV Export, View Audit Log (`S24`) |
| **Procurement Officer (`PO`)** | Procurement & catalog | Manage Products, Categories, Units (`S03–S04`), Manage Suppliers & Offers (`S05–S06`), Create/Submit/Confirm/Mark-In-Transit Purchase Orders (`S07–S09`), Procurement Reports (`S22`) |
| **Warehouse Officer (`WO`)** | Assigned warehouses only (financials masked) | Receive Goods with Accepted/Damaged split (`S12`), View Inventory (`S13`) & Stock Movements (`S14`), Prepare → Dispatch → Deliver Shipments (`S20–S21`), Inventory Reports (`S22`) |
| **Sales Officer (`SO`)** | Sales & customers | Manage Customers & Delivery Addresses (`S15–S16`), Create & Cancel Sales Orders with Atomic Stock Reservation (`S17–S19`), Track Shipments (`S20–S21`), Sales Reports (`S22`) |

---

## Key Operational Invariants
1. **First Login Password Change**: New employees created by `ADMIN` must change their initial password (minimum 12 characters) before accessing any operational screen.
2. **Goods Receiving (`S12`)**: Accepted units increase `Usable Physical` and `Available`; damaged units are tracked separately in `Damaged` and are never sellable.
3. **Sales Reservation (`S18–S19`)**: Creating a Sales Order immediately reserves `Available` stock. Cancelling a `RESERVED` or `PREPARING` order immediately releases the reservation.
4. **Shipment Dispatch (`S21`)**: Stock is deducted from `Usable Physical` **once at Dispatch** (`SALE_DISPATCH` movement) — never at Preparation and never double-deducted at Delivery.
5. **Reports Export (`S22`)**: Click **Export CSV** on any permitted report tab to download a UTF-8 CSV directly from the backend.
