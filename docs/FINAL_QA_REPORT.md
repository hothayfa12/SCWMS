# SCWMS — Final QA Report

- **Date**: 2026-12-22
- **Branch**: `feature/flutter-frontend`
- **Build Mode**: Production Flutter Web (`USE_FIXTURES=false`, `API_BASE_URL=http://localhost:8070`, `--pwa-strategy=none`)
- **Runtime Environment**: Windows 11, Java 21, Spring Boot 4.0.10 (`:8070`), Docker MySQL 8.4 (`:3306`), Docker MongoDB 8.0 (`:27017`), Flutter Web (`:8072`)

---

## 1. Automated Verification Results

| Check | Command | Result |
|---|---|---|
| Dart Formatting | `dart format lib test` | **PASS** (73 files formatted) |
| Static Analysis | `dart analyze lib test` | **PASS** (0 errors, 0 warnings, 0 infos) |
| Flutter Unit & Widget Tests | `flutter test --no-pub -r compact` | **PASS — 22 / 22** (isolated fixture repositories) |
| Production Web Build | `flutter build web --no-pub --pwa-strategy=none --dart-define=API_BASE_URL=http://localhost:8070` | **PASS** (`build/web` compiled cleanly) |
| Backend Maven Suite | `.\mvnw.cmd test` | **PASS — 9 / 9** (`BackendApplicationTests`, `ApiTest`, `StockRulesTest`, Hibernate `ddl-auto=validate`) |

---

## 2. Live End-to-End Business Lifecycle Verification (`USE_FIXTURES=false`)

Executed against real Spring Boot `:8070` + MySQL 8.4 + MongoDB 8.0:

1. **Procurement & Receiving (`e2e_phase4_live.py`) — PASS**:
   - Supplier → Product (`SKU-E2E-6AFA61`) → PO (`PO-2026-9A12E80D677B449E`, qty `30` @ `$920.00`) → Submit → RBAC `403` on PO self-approve → `409 VERSION_CONFLICT` on stale version → ADMIN Approve → PO Confirm Supplier → Mark In Transit → WO Receive (`28` accepted + `2` damaged) + Idempotent Replay (`201`, no double-counting) → Inventory (`usable=28, damaged=2, available=28`) + `PURCHASE_RECEIPT` movement.
2. **Sales & Shipments (`e2e_phase5_live.py`) — PASS**:
   - Customer (`Al-Noor Live Retail D75B07`) → SO #1 (`SO-2026-3161BE192A094F3D`, qty `10`) → `RESERVED` (`usable=28, reserved=10, available=18`) → Qty `100` rejected with `409 INSUFFICIENT_STOCK` → SO #2 (`qty=5`) cancelled (`200 CANCELLED`, reservation released) → WO financial masking (`total=null`) → Shipment `prepare` (no stock change) → `dispatch` (`usable=18, reserved=0`, `SALE_DISPATCH` movement) → `deliver` (`DELIVERED`, SO `COMPLETED`, idempotent replay `200`, **zero double deduction**).
3. **Reports, Employees, Audit & Security (`e2e_phase6_live.py`) — PASS**:
   - Inventory/Procurement/Sales Reports (`200`), Report RBAC (`403` cross-role), Real CSV Export (`200`, `text/csv`), Employees CRUD + 12-char password policy (`400`) + Disable (`200`) + ADMIN-only RBAC (`403`), Audit Log (`30` persisted events, ADMIN-only `403`), Unauthenticated (`401`), Missing CSRF (`403`).

---

## 3. Live Browser Visual & Functional QA (`http://localhost:8072` → `http://localhost:8070`)

- **Console Errors**: **0**
- **CORS Errors**: **0**
- **Failed API Requests**: **0 / 49**
- **Responsive Breakpoints Tested**: `1440x1000`, `1280x900`, `1024x900`, `768x900` (collapsed 72px rail), `390x844` (mobile hamburger drawer) — **ALL PASS**
- **RBAC Direct URL Protection**: `WO` navigating directly to `#/employees` immediately redirected to `#/forbidden` — **PASS**

---

## 4. Database Persistence Verification

- **MySQL 8.4 (`scwms`)**: `employees=5`, `audit_events=30`, `customers=1`, `sales_orders=3`, `shipments=3`, `purchase_orders=1`, `stock_movements=6`, `inventory_balances` (`usable_physical=18.000, reserved=2.000, damaged=2.000, available=16.000, version=6`).
- **MongoDB 8.0 (`scwms`)**: `user_preferences=6`, `notifications=6`, `product_import_jobs=1`, `exchange_rate_snapshots=2`, `purchase_order_messages=3`.

---

## 5. Honest Scope & Caveats

- Local isolated Docker integration is **100% verified**.
- Shared cloud databases (`TiDB scwms_v2` / `MongoDB Atlas scwms`) are **NOT yet verified** because rotated cloud credentials and cloud test accounts are pending from the DB/Backend team.
