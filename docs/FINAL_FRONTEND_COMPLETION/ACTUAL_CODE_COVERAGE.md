# 07 — Actual Measured Code Coverage (`coverage/lcov.info`)

> **Measurement Date:** `2026-12-24` (`11:56 +02:00`)
> **Command:** `flutter test --no-pub --coverage -r expanded` (`44 / 44` tests passed)
> **Important Distinction:** This report presents **actual measured line coverage** parsed directly from `frontend/coverage/lcov.info` — kept strictly separate from **requirements coverage** (`REQUIREMENTS_FINAL_MATRIX.md`).

---

## 1. Headline Measured Coverage

| Metric | Measured Value |
|---|---:|
| **Total Dart Files Instrumented** | **`67`** |
| **Total Executable Lines (`LF`)** | **`9,287`** |
| **Total Lines Executed (`LH`)** | **`5,729`** |
| **Actual Measured Line Coverage** | **`61.69%`** *(improved from `55.68%` prior to `account_and_dialogs_test.dart`)* |

---

## 2. Coverage by Module Group

| Layer / Feature Module | Key Files Measured | Notable Line Coverage Highlights |
|---|---|---|
| **App Shell, Router & Theme** | `app_router.dart` (`84.13%`), `app_shell.dart` (`91.40%`), `scwms_theme.dart` (`96.08%`), `main.dart` (`81.25%`) | Core navigation, RBAC redirects & responsive breakpoints heavily exercised (`> 84%`) |
| **Shared Enterprise Widgets** | `analytics_bar_chart.dart` (`100%`), `async_state_view.dart` (`100%`), `kpi_card.dart` (`100%`), `section_card.dart` (`100%`), `status_badge.dart` (`100%`) | 5 of 6 shared widgets at **`100.0%`** line coverage (`confirm_and_pagination.dart`: `44.0%`) |
| **Core Auth, Formatters & Config** | `scwms_formatters.dart` (`96.88%`), `ui_preferences.dart` (`100%`), `auth_controller.dart` (`75.93%`), `user_profile.dart` (`73.86%`), `auth_repository.dart` (`48.44%`), `dio_client.dart` (`40.23%`), `api_exception.dart` (`41.38%`) | Auth state & RBAC route guards strongly covered; live HTTP transport verified additionally via Playwright + Live API E2E |
| **Account & Auth UI (`S01`, `S25`)** | `account_screen.dart` (`90.95%`), `login_screen.dart` (`84.15%`), `change_password_dialog.dart` (`60.90%`) | `account_screen.dart` rose from `0.41%` to **`90.95%`** |
| **Dashboards (`S02`–`S02-SO`)** | `dashboard_screen.dart` (`73.51%`), `dashboard_models.dart` (`55.28%`) | All 4 role dashboards exercised |
| **Procurement & Receiving (`S07`–`S09`, `S12`)** | `purchase_orders_screen.dart` (`78.79%`), `create_purchase_order_screen.dart` (`77.35%`), `purchase_models.dart` (`70.00%`), `receive_goods_screen.dart` (`66.48%`), `purchase_order_details_screen.dart` (`52.42%`), `purchase_repository.dart` (`38.84%`) | Newly implemented **`FE-01` Edit Mode** (`create_purchase_order_screen.dart`) measured at **`77.35%`** |
| **Catalog, Suppliers & Warehouses (`S03`–`S06`, `S10`–`S11`)** | `product_details_screen.dart` (`77.15%`), `suppliers_screen.dart` (`76.07%`), `warehouses_screen.dart` (`75.86%`), `supplier_details_screen.dart` (`74.52%`), `warehouse_details_screen.dart` (`69.78%`), `supplier_dialogs.dart` (`55.26%`), `products_screen.dart` (`51.54%`) | `supplier_dialogs.dart` rose from `0.0%` to **`55.26%`** |
| **Inventory & Movements (`S13`, `S14`)** | `inventory_screen.dart` (`81.03%`), `stock_movements_screen.dart` (`79.23%`) | High UI coverage (`~80%`) |
| **Customers, Sales & Shipments (`S15`–`S21`)** | `customer_dialogs.dart` (`88.64%`), `customer_details_screen.dart` (`85.48%`), `customers_screen.dart` (`78.57%`), `shipments_screen.dart` (`77.48%`), `sales_orders_screen.dart` (`75.19%`), `sales_order_details_screen.dart` (`65.29%`), `create_sales_order_screen.dart` (`64.37%`), `shipment_details_screen.dart` (`61.93%`) | `customer_dialogs.dart` rose from `0.0%` to **`88.64%`** |
| **Reports, Employees & Audit (`S22`–`S24`)** | `audit_log_screen.dart` (`77.52%`), `reports_screen.dart` (`69.30%`), `employee_dialog.dart` (`58.77%`), `employees_screen.dart` (`52.49%`) | All admin screens > `52%` |

---

## 3. Why Remaining ~38% of Lines Are Uncovered in Unit/Widget Runs (Honest Explanation)

- Most uncovered lines reside inside `Remote*Repository` classes (`catalog_repository.dart` `12.29%`, `shipment_repository.dart` `9.42%`, `report_repository.dart` `11.36%`, `employee_repository.dart` `12.82%`, `warehouse_repository.dart` `16.67%`) because Flutter widget tests inject isolated `Fixture*Repository` doubles rather than executing live network calls inside `flutter test`.
- Those exact `Remote*Repository` endpoints were independently verified end-to-end against live Spring Boot `:8070` via `phase2_playwright_live_qa.py`, `phase2_playwright_deep_verify.py`, `fresh_scope_audit_live_20261224.py`, and `phase3_live_api_full_e2e.py` (`USE_FIXTURES=false`).
- Full per-file raw JSON is preserved inside `evidence/final_lcov_summary_20261224.json`.
