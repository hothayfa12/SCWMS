# SCWMS — Functional Test Matrix (All 4 Roles & 35 Screens)

> **Legend**: `LIVE-PASS` = verified against real Spring Boot `:8070` + MySQL 8.4 / MongoDB 8.0 (`USE_FIXTURES=false`). `WIDGET-PASS` = verified via automated Flutter widget/unit tests. `DENIED (403 / #/forbidden)` = verified unauthorized access rejection.

| Screen | Route | ADMIN | PO | WO | SO | Verification Evidence |
|---|---|---|---|---|---|---|
| **S01** Login | `/login` | LIVE-PASS | LIVE-PASS | LIVE-PASS | LIVE-PASS | CSRF + HttpOnly Session Cookie (`e2e_phase4/5/6`, Browser QA) |
| **S02 / S02-PO / WO / SO** Dashboards | `/dashboard` | LIVE-PASS | LIVE-PASS | LIVE-PASS | LIVE-PASS | Role KPIs & financial masking verified live |
| **S25 / S25-Dialog** My Account & Password | `/account` | LIVE-PASS | LIVE-PASS | LIVE-PASS | LIVE-PASS | Profile + MongoDB Preferences + Forced Password Change verified live |
| **S03 / S03-Dialog** Products, Categories, Units | `/products` | LIVE-PASS | LIVE-PASS | LIVE-PASS (RO) | LIVE-PASS (RO) | Real CRUD (`POST /products`) + seeded Categories/Units |
| **S04** Product Details | `/products/:id` | WIDGET-PASS | WIDGET-PASS | WIDGET-PASS | WIDGET-PASS | Stock by warehouse & supplier offers (`phase3_test.dart`) |
| **S05 / S05-Dialog** Suppliers | `/suppliers` | LIVE-PASS | LIVE-PASS | DENIED | DENIED | Real `POST /suppliers` (`e2e_phase4_live.py`) |
| **S06** Supplier Details & Offers | `/suppliers/:id` | WIDGET-PASS | WIDGET-PASS | DENIED | DENIED | Offer management (`phase3_test.dart`) |
| **S07** Purchase Orders List | `/purchase-orders` | LIVE-PASS | LIVE-PASS | LIVE-PASS | DENIED | Financial masking for WO (`phase4_test.dart`, live API) |
| **S08** Create Purchase Order | `/purchase-orders/new` | DENIED | LIVE-PASS | DENIED | DENIED | `POST /purchase-orders` with `Idempotency-Key` |
| **S09 / S09-Dialog** PO Details, Reject, Cancel | `/purchase-orders/:id` | LIVE-PASS | LIVE-PASS | LIVE-PASS | DENIED | Submit, Approve, Reject, Confirm, In-Transit, Cancel, `409 VERSION_CONFLICT` |
| **S10** Warehouses List | `/warehouses` | LIVE-PASS | LIVE-PASS | LIVE-PASS | LIVE-PASS | Live `Central Hub` (`WH-001`) |
| **S11 / S11-Dialog** Warehouse Details & Assign | `/warehouses/:id` | LIVE-PASS | WIDGET-PASS | WIDGET-PASS | WIDGET-PASS | Employee warehouse scoping (`PUT /employees/{id}/warehouses`) |
| **S12** Receive Goods | `/purchase-orders/:id/receive` | DENIED | DENIED | LIVE-PASS | DENIED | Partial/Full, Accepted (`28`) + Damaged (`2`), Idempotent Replay |
| **S13** Inventory List | `/inventory` | LIVE-PASS | LIVE-PASS | LIVE-PASS | LIVE-PASS | Usable `18`, Reserved `2`, Available `16`, Damaged `2`, Incoming `0` |
| **S14** Stock Movements | `/inventory/movements` | LIVE-PASS | DENIED | LIVE-PASS | DENIED | `PURCHASE_RECEIPT`, `RESERVE`, `RELEASE`, `SALE_DISPATCH` |
| **S15 / S15-Dialog** Customers | `/customers` | LIVE-PASS (RO) | DENIED | DENIED | LIVE-PASS | Live `POST /customers` + Browser QA |
| **S16** Customer Details | `/customers/:id` | LIVE-PASS | DENIED | DENIED | LIVE-PASS | Contact, Delivery Addresses, Order History (Browser QA) |
| **S17** Sales Orders List | `/sales-orders` | LIVE-PASS | DENIED | LIVE-PASS (Masked) | LIVE-PASS | Live 3 orders (`COMPLETED`, `CANCELLED`, `RESERVED`) |
| **S18** Create Sales Order | `/sales-orders/new` | DENIED | DENIED | DENIED | LIVE-PASS | Atomic stock reservation + `409 INSUFFICIENT_STOCK` |
| **S19** Sales Order Details & Cancel | `/sales-orders/:id` | LIVE-PASS | DENIED | LIVE-PASS (Masked) | LIVE-PASS | Cancel + reservation release verified live |
| **S20** Shipments List | `/shipments` | LIVE-PASS | DENIED | LIVE-PASS | LIVE-PASS | 3 live shipments unclipped at `1440px` |
| **S21** Shipment Details | `/shipments/:id` | LIVE-PASS | DENIED | LIVE-PASS | LIVE-PASS | Prepare → Dispatch → Deliver (zero double deduction) |
| **S22** Reports & CSV Export | `/reports` | LIVE-PASS (All 3) | LIVE-PASS (Proc) | LIVE-PASS (Inv) | LIVE-PASS (Sales) | Cross-role `403` + real CSV download (`200 OK`) |
| **S23 / S23-Dialog** Employees | `/employees` | LIVE-PASS | DENIED (403) | DENIED (403 / `#/forbidden`) | DENIED (403) | Create, Edit, Disable, 12-char password policy (`400`) |
| **S24** Audit Log | `/audit-log` | LIVE-PASS | DENIED (403) | DENIED (403) | DENIED (403) | 30 real events + pagination Page 1/2 → 2/2 |
