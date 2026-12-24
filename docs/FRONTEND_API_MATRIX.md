# SCWMS — Frontend to Backend API Matrix (35 Screens)

> Status Legend: `Implemented (Fixture-Ready)` = Flutter UI + typed repository/DTO built against real backend contract, awaiting live backend runtime verification; `Verified` = End-to-end verified against running Spring Boot + DB; `Planned` = Scheduled in Phase 3–6; `Blocked` = Missing backend endpoint or external dependency.

| Screen ID | UI Route | Controller / Method & Path | Payload / Query | Roles & Scope | Status |
|---|---|---|---|---|---|
| `S01` | `/login` | `AuthController`: `GET /api/v1/auth/csrf`, `POST /api/v1/auth/login` | `{ email, password }` + `X-CSRF-TOKEN` | Public | Implementing (Phase 2) |
| `S02` | `/dashboard` | `DashboardController`: `GET /api/v1/dashboard` | `?period=MONTH\|WEEK\|TODAY\|YEAR&warehouseId=` | `ADMIN` (all warehouses) | Implementing (Phase 2) |
| `S02-PO` | `/dashboard` | `DashboardController`: `GET /api/v1/dashboard` | `?period=&warehouseId=` | `PO` (scoped) | Implementing (Phase 2) |
| `S02-WO` | `/dashboard` | `DashboardController`: `GET /api/v1/dashboard` | `?period=&warehouseId=` | `WO` (scoped) | Implementing (Phase 2) |
| `S02-SO` | `/dashboard` | `DashboardController`: `GET /api/v1/dashboard` | `?period=&warehouseId=` | `SO` (scoped) | Implementing (Phase 2) |
| `S25` | `/account` | `EmployeeController`: `GET/PATCH /api/v1/me`, `POST /api/v1/auth/logout`; `PreferencesController`: `GET/PUT /api/v1/me/preferences` | `{ fullName, email }`, `{ theme, pageSize, emailNotifications: false }` | All authenticated (self) | Implementing (Phase 2) |
| `S25-Dialog` | Modal on `/account` & forced flow | `EmployeeController`: `POST /api/v1/me/change-password` | `{ currentPassword, newPassword }` → `204` (invalidates session) | All authenticated (self) | Implementing (Phase 2) |
| `S03` | `/products` | `CatalogController`: `GET /products`, `GET/POST/PATCH/DELETE /categories`, `/units`; `CsvImportController`: `POST /products/import` | `?page&size&q&categoryId&unitId&status&sort` | Read: All; Write/Import: `PO` | Planned (Phase 3) |
| `S03-Dialog` | Modal on `/products` | `CatalogController`: `POST /products`, `PATCH /products/{id}`, `DELETE /products/{id}` | `ProductWrite` (`expectedVersion` on PATCH) | `PO` | Planned (Phase 3) |
| `S04` | `/products/:id` | `CatalogController`: `GET /products/{id}`; `InventoryController`: `GET /inventory?productId=`; `SupplierController`: `GET /supplier-products?productId=` | Path `id`, query `productId` | Product/Inventory: All; Offers: `ADMIN`, `PO` | Planned (Phase 3) |
| `S05` | `/suppliers` | `SupplierController`: `GET /suppliers` | `?page&size&q&status&sort` | `ADMIN`, `PO` | Planned (Phase 3) |
| `S05-Dialog` | Modal on `/suppliers` | `SupplierController`: `POST /suppliers`, `PATCH /suppliers/{id}` | `SupplierRequests.Write` (`ACTIVE`/`INACTIVE` only) | `PO` | Planned (Phase 3) |
| `S06` | `/suppliers/:id` | `SupplierController`: `GET /suppliers/{id}`, `GET/POST/PATCH/DELETE /suppliers/{id}/products`; `PurchaseController`: `GET /purchase-orders?supplierId=` | `SupplierRequests.Offer` | Read: `ADMIN`, `PO`; Write: `PO` | Planned (Phase 3) |
| `S10` | `/warehouses` | `WarehouseController`: `GET /warehouses`, `POST /warehouses`, `PATCH /warehouses/{id}` | `?page&size&q&status` / `WarehouseService.Write` | Read: All (scoped); Write: `ADMIN` | Planned (Phase 3) |
| `S11` | `/warehouses/:id` | `WarehouseController`: `GET /warehouses/{id}`; `InventoryController`: `GET /inventory?warehouseId=`; `PurchaseController`: `GET /purchase-orders?warehouseId=&incoming=true`; `EmployeeController`: `GET /warehouses/{id}/employees` | Path `id` | Scoped by role | Planned (Phase 3) |
| `S11-Dialog` | Modal on `/warehouses/:id` | `EmployeeController`: `PUT /employees/{id}/warehouses` | `{ warehouseIds, expectedVersion }` | `ADMIN` | Planned (Phase 3) |
| `S07` | `/purchase-orders` | `PurchaseController`: `GET /purchase-orders` | `?page&size&status&supplierId&warehouseId&from&to&incoming` | `ADMIN`, `PO`, `WO` (scoped) | Planned (Phase 4) |
| `S08` | `/purchase-orders/new` | `PurchaseController`: `POST /purchase-orders`, `PATCH /purchase-orders/{id}`, `POST /{id}/submit`; `IntegrationController`: `GET /exchange-rates` | `PurchaseRequests.Write` (`currency: "USD"`) | `PO` (scoped) | Planned (Phase 4) |
| `S09` | `/purchase-orders/:id` | `PurchaseController`: `GET /{id}`, `POST /{id}/{submit,approve,revise,confirm-supplier,mark-in-transit,cancel}`, `PATCH /{id}/payment`; `IntegrationController`: `GET /{id}/correspondence` | `Idempotency-Key` + `expectedVersion` | `PO`, `ADMIN` (non-creator approve), `WO` (read) | Planned (Phase 4) |
| `S09-Dialog` | Modal on `/purchase-orders/:id` | `PurchaseController`: `POST /purchase-orders/{id}/reject` | `Idempotency-Key` + `{ expectedVersion, reason }` | `ADMIN` (non-creator) | Planned (Phase 4) |
| `S12` | `/purchase-orders/:id/receive` | `PurchaseController`: `GET /{id}/receipts`, `POST /{id}/receipts` | `Idempotency-Key` + `PurchaseRequests.Receive` | Read: `ADMIN`, `PO`, `WO*`; Create: `WO*` | Planned (Phase 4) |
| `S13` | `/inventory` | `InventoryController`: `GET /inventory` | `?page&size&warehouseId&productId&stockStatus&q` | All (scoped) | Planned (Phase 4) |
| `S14` | `/inventory/movements` | `InventoryController`: `GET /inventory/movements` | `?page&size&productId&warehouseId&type&from&to&reference` | `ADMIN`, `WO` (scoped) | Planned (Phase 4) |
| `S15` | `/customers` | `CustomerController`: `GET /customers`, `DELETE /customers/{id}` | `?page&size&q&status` | Read: `ADMIN`, `SO`; Delete: `SO` | Planned (Phase 5) |
| `S15-Dialog` | Modal on `/customers` | `CustomerController`: `POST /customers`, `PATCH /customers/{id}` | `CustomerService.Write` | `SO` | Planned (Phase 5) |
| `S16` | `/customers/:id` | `CustomerController`: `GET /customers/{id}`; `SalesController`: `GET /sales-orders?customerId=` | Path `id` | `ADMIN`, `SO` | Planned (Phase 5) |
| `S17` | `/sales-orders` | `SalesController`: `GET /sales-orders` | `?page&size&warehouseId&customerId&status&from&to` | `ADMIN`, `SO`, `WO` (scoped) | Planned (Phase 5) |
| `S18` | `/sales-orders/new` | `SalesController`: `POST /sales-orders`; `InventoryController`: `GET /inventory?warehouseId=&productId=` | `Idempotency-Key` + `SalesRequests.Write` | `SO` (scoped) | Planned (Phase 5) |
| `S19` | `/sales-orders/:id` | `SalesController`: `GET /sales-orders/{id}`, `POST /sales-orders/{id}/cancel` | `Idempotency-Key` + `{ expectedVersion, reason }` | Read: `ADMIN`, `SO*`, `WO*`; Cancel: `SO*` | Planned (Phase 5) |
| `S20` | `/shipments` | `ShipmentController`: `GET /shipments` | `?page&size&warehouseId&status&orderId&from&to` | `ADMIN`, `WO*`, `SO*` | Planned (Phase 5) |
| `S21` | `/shipments/:id` | `ShipmentController`: `GET /shipments/{id}`, `POST /{id}/{prepare,dispatch,deliver}` | `Idempotency-Key` + `{ expectedVersion }` | Read: `ADMIN`, `WO*`, `SO*`; Actions: `WO*` | Planned (Phase 5) |
| `S22` | `/reports` | `ReportController`: `GET /reports/{inventory,procurement,sales}`, `GET /reports/{type}/export` | `?from&to&warehouseId&productId` | `ADMIN` (all), `PO` (procurement), `WO` (inventory), `SO` (sales) | Planned (Phase 6) |
| `S23` | `/employees` | `EmployeeController`: `GET /employees`, `POST /employees/{id}/disable` | `?page&size&role&status&warehouseId&q` / `Disable` | `ADMIN` | Planned (Phase 6) |
| `S23-Dialog` | Modal on `/employees` | `EmployeeController`: `POST /employees`, `PATCH /employees/{id}` | `EmployeeRequests.Create` / `Update` | `ADMIN` | Planned (Phase 6) |
| `S24` | `/audit-log` | `AuditController`: `GET /audit-log` | `?page&size&actorId&action&entityType&reference&from&to` | `ADMIN` | Planned (Phase 6) |
