# SCWMS — Data Dictionary v1.0

MySQL 8.4 · 36 tables. SQL definitions are authoritative. See README.md for business rules. Default FK action restricts parent deletion.

## Identity & Access

### `roles`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(100) NOT NULL` | — |
| `description` | `VARCHAR(255)` | — |

Keys (PK or UNIQUE): `(id)`, `(code)`.

### `permissions`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(80) NOT NULL UNIQUE` | — |
| `description` | `VARCHAR(255) NOT NULL` | — |

Keys (PK or UNIQUE): `(id)`, `(code)`.

### `role_permissions`

| Column | Definition | Reference |
|---|---|---|
| `role_id` | `BIGINT NOT NULL` | `roles.id` |
| `permission_id` | `BIGINT NOT NULL` | `permissions.id` |

Keys (PK or UNIQUE): `(role_id, permission_id)`.

Foreign keys:
- `(role_id)` → `roles(id)`
- `(permission_id)` → `permissions(id)`

### `users`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `role_id` | `BIGINT NOT NULL` | `roles.id` |
| `username` | `VARCHAR(80) NOT NULL UNIQUE` | — |
| `email` | `VARCHAR(254) NOT NULL UNIQUE` | — |
| `full_name` | `VARCHAR(160) NOT NULL` | — |
| `phone` | `VARCHAR(40)` | — |
| `password_hash` | `VARCHAR(255) NOT NULL` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(username)`, `(email)`.

Foreign keys:
- `(role_id)` → `roles(id)`

Explicit indexes:
- `INDEX ix_users_role_active (role_id, active)`

### `user_warehouses`

| Column | Definition | Reference |
|---|---|---|
| `user_id` | `BIGINT NOT NULL` | `users.id` |
| `warehouse_id` | `BIGINT NOT NULL` | `warehouses.id` |

Keys (PK or UNIQUE): `(user_id, warehouse_id)`.

Foreign keys:
- `(user_id)` → `users(id)`
- `(warehouse_id)` → `warehouses(id)`

## Catalog & Suppliers

### `categories`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `name` | `VARCHAR(100) NOT NULL UNIQUE` | — |
| `description` | `VARCHAR(500)` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(name)`.

### `units`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `name` | `VARCHAR(80) NOT NULL UNIQUE` | — |
| `symbol` | `VARCHAR(20) NOT NULL UNIQUE` | — |
| `quantity_scale` | `TINYINT NOT NULL DEFAULT 0` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |

Keys (PK or UNIQUE): `(id)`, `(name)`, `(symbol)`.

Checks:
- `CHECK (quantity_scale BETWEEN 0 AND 3)`

### `products`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `sku` | `VARCHAR(64) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(180) NOT NULL` | — |
| `category_id` | `BIGINT NOT NULL` | `categories.id` |
| `unit_id` | `BIGINT NOT NULL` | `units.id` |
| `selling_price` | `DECIMAL(19,4) NOT NULL` | — |
| `selling_currency` | `CHAR(3) NOT NULL` | — |
| `description` | `VARCHAR(1000)` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(sku)`.

Foreign keys:
- `(category_id)` → `categories(id)`
- `(unit_id)` → `units(id)`

Checks:
- `CHECK (selling_price >= 0)`

Explicit indexes:
- `INDEX ix_products_category_active (category_id, active)`
- `INDEX ix_products_name (name)`

### `suppliers`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(180) NOT NULL` | — |
| `email` | `VARCHAR(254) NOT NULL` | — |
| `phone` | `VARCHAR(40)` | — |
| `address` | `VARCHAR(500)` | — |
| `contact_name` | `VARCHAR(160)` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(code)`.

Explicit indexes:
- `INDEX ix_suppliers_name (name)`

### `supplier_products`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `supplier_id` | `BIGINT NOT NULL` | `suppliers.id` |
| `product_id` | `BIGINT NOT NULL` | `products.id` |
| `unit_price` | `DECIMAL(19,4) NOT NULL` | — |
| `currency` | `CHAR(3) NOT NULL` | — |
| `lead_time_days` | `INT NOT NULL` | — |
| `minimum_order_quantity` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(supplier_id, product_id)`.

Foreign keys:
- `(supplier_id)` → `suppliers(id)`
- `(product_id)` → `products(id)`

Checks:
- `CHECK (unit_price >= 0 AND lead_time_days >= 0 AND minimum_order_quantity >= 0)`

Explicit indexes:
- `INDEX ix_supplier_products_product (product_id, active)`

## Warehouses & Procurement

### `warehouses`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(160) NOT NULL` | — |
| `address` | `VARCHAR(500) NOT NULL` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(code)`.

### `purchase_orders`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `order_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `supplier_id` | `BIGINT NOT NULL` | `suppliers.id` |
| `warehouse_id` | `BIGINT NOT NULL` | `warehouses.id` |
| `created_by` | `BIGINT NOT NULL` | `users.id` |
| `status` | `VARCHAR(30) NOT NULL DEFAULT 'DRAFT'` | — |
| `revision` | `INT NOT NULL DEFAULT 1` | — |
| `currency` | `CHAR(3) NOT NULL` | — |
| `comparison_currency` | `CHAR(3)` | — |
| `exchange_rate` | `DECIMAL(20,10)` | — |
| `exchange_rate_at` | `DATETIME(6)` | — |
| `exchange_rate_source` | `VARCHAR(100)` | — |
| `supplier_email_snapshot` | `VARCHAR(254) NOT NULL` | — |
| `approved_by` | `BIGINT` | `users.id` |
| `approved_at` | `DATETIME(6)` | — |
| `rejection_reason` | `VARCHAR(500)` | — |
| `supplier_confirmed_at` | `DATETIME(6)` | — |
| `expected_delivery_at` | `DATETIME(6)` | — |
| `arrival_reported_at` | `DATETIME(6)` | — |
| `closed_at` | `DATETIME(6)` | — |
| `close_reason` | `VARCHAR(500)` | — |
| `payment_status` | `VARCHAR(20) NOT NULL DEFAULT 'UNPAID'` | — |
| `payment_updated_by` | `BIGINT` | `users.id` |
| `payment_updated_at` | `DATETIME(6)` | — |
| `notes` | `VARCHAR(1000)` | — |
| `version` | `BIGINT NOT NULL DEFAULT 0` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(order_number)`.

Foreign keys:
- `(supplier_id)` → `suppliers(id)`
- `(warehouse_id)` → `warehouses(id)`
- `(created_by)` → `users(id)`
- `(approved_by)` → `users(id)`
- `(payment_updated_by)` → `users(id)`

Checks:
- `CHECK (status IN ('DRAFT','PENDING_APPROVAL','REJECTED','APPROVED','AWAITING_CONFIRMATION','CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED','RECEIVED','CLOSED','CANCELLED'))`
- `CHECK (revision > 0 AND version >= 0)`
- `CHECK (approved_by IS NULL OR approved_by <> created_by)`
- `CHECK ((approved_by IS NULL AND approved_at IS NULL) OR (approved_by IS NOT NULL AND approved_at IS NOT NULL))`
- `CHECK (payment_status IN ('UNPAID','PARTIAL','PAID'))`
- `CHECK ((comparison_currency IS NULL AND exchange_rate IS NULL AND exchange_rate_at IS NULL AND exchange_rate_source IS NULL) OR (comparison_currency IS NOT NULL AND exchange_rate IS NOT NULL AND exchange_rate > 0 AND exchange_rate_at IS NOT NULL AND exchange_rate_source IS NOT NULL))`

Explicit indexes:
- `INDEX ix_po_warehouse_status (warehouse_id, status, expected_delivery_at)`
- `INDEX ix_po_supplier_created (supplier_id, created_at)`
- `INDEX ix_po_status_due (status, expected_delivery_at)`

### `purchase_order_items`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `purchase_order_id` | `BIGINT NOT NULL` | `purchase_orders.id` |
| `product_id` | `BIGINT NOT NULL` | `products.id` |
| `quantity` | `DECIMAL(15,3) NOT NULL` | — |
| `unit_price` | `DECIMAL(19,4) NOT NULL` | — |

Keys (PK or UNIQUE): `(id)`, `(purchase_order_id, product_id)`, `(purchase_order_id, id)`.

Foreign keys:
- `(purchase_order_id)` → `purchase_orders(id)`
- `(product_id)` → `products(id)`

Checks:
- `CHECK (quantity > 0 AND unit_price >= 0)`

### `purchase_order_dispatches`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `purchase_order_id` | `BIGINT NOT NULL` | `purchase_orders.id` |
| `revision` | `INT NOT NULL` | — |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'PENDING'` | — |
| `recipient_email` | `VARCHAR(254) NOT NULL` | — |
| `document_snapshot` | `JSON NOT NULL` | — |
| `provider_message_id` | `VARCHAR(255) COLLATE utf8mb4_bin UNIQUE` | — |
| `provider_thread_id` | `VARCHAR(255) COLLATE utf8mb4_bin` | — |
| `attempt_count` | `INT NOT NULL DEFAULT 0` | — |
| `last_attempt_at` | `DATETIME(6)` | — |
| `sent_at` | `DATETIME(6)` | — |
| `last_error` | `VARCHAR(1000)` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(provider_message_id)`, `(purchase_order_id, revision)`.

Foreign keys:
- `(purchase_order_id)` → `purchase_orders(id)`

Checks:
- `CHECK (revision > 0 AND attempt_count >= 0)`
- `CHECK (status IN ('PENDING','SENDING','SENT','FAILED','UNKNOWN'))`
- `CHECK (status <> 'SENT' OR (sent_at IS NOT NULL AND provider_message_id IS NOT NULL AND provider_thread_id IS NOT NULL))`

Explicit indexes:
- `INDEX ix_dispatch_thread (provider_thread_id)`
- `INDEX ix_dispatch_status (status, last_attempt_at)`

### `goods_receipts`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `receipt_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `purchase_order_id` | `BIGINT NOT NULL` | `purchase_orders.id` |
| `received_by` | `BIGINT NOT NULL` | `users.id` |
| `request_key` | `VARCHAR(64) NOT NULL UNIQUE` | — |
| `received_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `notes` | `VARCHAR(1000)` | — |

Keys (PK or UNIQUE): `(id)`, `(receipt_number)`, `(request_key)`, `(purchase_order_id, id)`.

Foreign keys:
- `(purchase_order_id)` → `purchase_orders(id)`
- `(received_by)` → `users(id)`

Explicit indexes:
- `INDEX ix_receipts_po_date (purchase_order_id, received_at)`

### `goods_receipt_items`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `purchase_order_id` | `BIGINT NOT NULL` | `goods_receipts.purchase_order_id`, `purchase_order_items.purchase_order_id` |
| `goods_receipt_id` | `BIGINT NOT NULL` | `goods_receipts.id` |
| `purchase_order_item_id` | `BIGINT NOT NULL` | `purchase_order_items.id` |
| `accepted_quantity` | `DECIMAL(15,3) NOT NULL` | — |
| `damaged_quantity` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `damage_notes` | `VARCHAR(500)` | — |

Keys (PK or UNIQUE): `(id)`, `(goods_receipt_id, purchase_order_item_id)`, `(purchase_order_id, id)`.

Foreign keys:
- `(purchase_order_id, goods_receipt_id)` → `goods_receipts(purchase_order_id, id)`
- `(purchase_order_id, purchase_order_item_id)` → `purchase_order_items(purchase_order_id, id)`

Checks:
- `CHECK (accepted_quantity >= 0 AND damaged_quantity >= 0 AND accepted_quantity + damaged_quantity > 0)`

### `purchase_returns`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `return_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `purchase_order_id` | `BIGINT NOT NULL` | `purchase_orders.id` |
| `created_by` | `BIGINT NOT NULL` | `users.id` |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'DRAFT'` | — |
| `reason` | `VARCHAR(500) NOT NULL` | — |
| `dispatched_by` | `BIGINT` | `users.id` |
| `dispatched_at` | `DATETIME(6)` | — |
| `request_key` | `VARCHAR(64) NOT NULL UNIQUE` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(return_number)`, `(request_key)`, `(purchase_order_id, id)`.

Foreign keys:
- `(purchase_order_id)` → `purchase_orders(id)`
- `(created_by)` → `users(id)`
- `(dispatched_by)` → `users(id)`

Checks:
- `CHECK (status IN ('DRAFT','REQUESTED','DISPATCHED','CANCELLED'))`
- `CHECK (status <> 'DISPATCHED' OR (dispatched_by IS NOT NULL AND dispatched_at IS NOT NULL))`

### `purchase_return_items`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `purchase_order_id` | `BIGINT NOT NULL` | `purchase_returns.purchase_order_id`, `goods_receipt_items.purchase_order_id` |
| `purchase_return_id` | `BIGINT NOT NULL` | `purchase_returns.id` |
| `goods_receipt_item_id` | `BIGINT NOT NULL` | `goods_receipt_items.id` |
| `usable_quantity` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `damaged_quantity` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |

Keys (PK or UNIQUE): `(id)`, `(purchase_return_id, goods_receipt_item_id)`.

Foreign keys:
- `(purchase_order_id, purchase_return_id)` → `purchase_returns(purchase_order_id, id)`
- `(purchase_order_id, goods_receipt_item_id)` → `goods_receipt_items(purchase_order_id, id)`

Checks:
- `CHECK (usable_quantity >= 0 AND damaged_quantity >= 0 AND usable_quantity + damaged_quantity > 0)`

## Inventory

### `inventory_balances`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `warehouse_id` | `BIGINT NOT NULL` | `warehouses.id` |
| `product_id` | `BIGINT NOT NULL` | `products.id` |
| `on_hand_quantity` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `reserved_quantity` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `damaged_quantity` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `safety_stock` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `version` | `BIGINT NOT NULL DEFAULT 0` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(warehouse_id, product_id)`.

Foreign keys:
- `(warehouse_id)` → `warehouses(id)`
- `(product_id)` → `products(id)`

Checks:
- `CHECK (on_hand_quantity >= 0 AND reserved_quantity >= 0 AND reserved_quantity <= on_hand_quantity AND damaged_quantity >= 0 AND safety_stock >= 0 AND version >= 0)`

Explicit indexes:
- `INDEX ix_balances_product (product_id)`

### `inventory_movements`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `balance_id` | `BIGINT NOT NULL` | `inventory_balances.id` |
| `movement_type` | `VARCHAR(30) NOT NULL` | — |
| `on_hand_delta` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `reserved_delta` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `damaged_delta` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `source_type` | `VARCHAR(40) NOT NULL` | — |
| `source_id` | `BIGINT NOT NULL` | — |
| `event_key` | `VARCHAR(120) NOT NULL UNIQUE` | — |
| `reversal_of_id` | `BIGINT UNIQUE` | `inventory_movements.id` |
| `performed_by` | `BIGINT NOT NULL` | `users.id` |
| `reason` | `VARCHAR(500)` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(event_key)`, `(reversal_of_id)`.

Foreign keys:
- `(balance_id)` → `inventory_balances(id)`
- `(performed_by)` → `users(id)`
- `(reversal_of_id)` → `inventory_movements(id)`

Checks:
- `CHECK (movement_type IN ('PURCHASE_RECEIPT','PURCHASE_RETURN','RESERVE','RELEASE','SALE_DISPATCH','SALE_RETURN','TRANSFER_OUT','TRANSFER_IN','ADJUSTMENT','REVERSAL'))`
- `CHECK (on_hand_delta <> 0 OR reserved_delta <> 0 OR damaged_delta <> 0)`
- `CHECK ((movement_type = 'REVERSAL' AND reversal_of_id IS NOT NULL) OR (movement_type <> 'REVERSAL' AND reversal_of_id IS NULL))`

Explicit indexes:
- `INDEX ix_movements_balance_date (balance_id, created_at)`
- `INDEX ix_movements_source (source_type, source_id)`

### `stock_transfers`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `transfer_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `source_warehouse_id` | `BIGINT NOT NULL` | `warehouses.id` |
| `destination_warehouse_id` | `BIGINT NOT NULL` | `warehouses.id` |
| `created_by` | `BIGINT NOT NULL` | `users.id` |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'DRAFT'` | — |
| `approved_by` | `BIGINT` | `users.id` |
| `approved_at` | `DATETIME(6)` | — |
| `dispatched_by` | `BIGINT` | `users.id` |
| `dispatched_at` | `DATETIME(6)` | — |
| `received_by` | `BIGINT` | `users.id` |
| `received_at` | `DATETIME(6)` | — |
| `notes` | `VARCHAR(1000)` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(transfer_number)`.

Foreign keys:
- `(source_warehouse_id)` → `warehouses(id)`
- `(destination_warehouse_id)` → `warehouses(id)`
- `(created_by)` → `users(id)`
- `(approved_by)` → `users(id)`
- `(dispatched_by)` → `users(id)`
- `(received_by)` → `users(id)`

Checks:
- `CHECK (source_warehouse_id <> destination_warehouse_id)`
- `CHECK (status IN ('DRAFT','PENDING_APPROVAL','APPROVED','IN_TRANSIT','RECEIVED','REJECTED','CANCELLED'))`
- `CHECK (status NOT IN ('APPROVED','IN_TRANSIT','RECEIVED') OR (approved_by IS NOT NULL AND approved_at IS NOT NULL))`
- `CHECK (status NOT IN ('IN_TRANSIT','RECEIVED') OR (dispatched_by IS NOT NULL AND dispatched_at IS NOT NULL))`
- `CHECK (status <> 'RECEIVED' OR (received_by IS NOT NULL AND received_at IS NOT NULL))`

Explicit indexes:
- `INDEX ix_transfers_source_status (source_warehouse_id, status)`
- `INDEX ix_transfers_destination_status (destination_warehouse_id, status)`

### `stock_transfer_items`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `stock_transfer_id` | `BIGINT NOT NULL` | `stock_transfers.id` |
| `product_id` | `BIGINT NOT NULL` | `products.id` |
| `quantity` | `DECIMAL(15,3) NOT NULL` | — |
| `received_usable_quantity` | `DECIMAL(15,3)` | — |
| `received_damaged_quantity` | `DECIMAL(15,3)` | — |

Keys (PK or UNIQUE): `(id)`, `(stock_transfer_id, product_id)`.

Foreign keys:
- `(stock_transfer_id)` → `stock_transfers(id)`
- `(product_id)` → `products(id)`

Checks:
- `CHECK (quantity > 0)`
- `CHECK ((received_usable_quantity IS NULL AND received_damaged_quantity IS NULL) OR (received_usable_quantity IS NOT NULL AND received_damaged_quantity IS NOT NULL AND received_usable_quantity >= 0 AND received_damaged_quantity >= 0 AND received_usable_quantity + received_damaged_quantity = quantity))`

### `stocktakes`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `stocktake_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `warehouse_id` | `BIGINT NOT NULL` | `warehouses.id` |
| `created_by` | `BIGINT NOT NULL` | `users.id` |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'DRAFT'` | — |
| `submitted_at` | `DATETIME(6)` | — |
| `notes` | `VARCHAR(1000)` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(stocktake_number)`, `(warehouse_id, id)`.

Foreign keys:
- `(warehouse_id)` → `warehouses(id)`
- `(created_by)` → `users(id)`

Checks:
- `CHECK (status IN ('DRAFT','SUBMITTED','COMPLETED','CANCELLED'))`

Explicit indexes:
- `INDEX ix_stocktakes_warehouse_status (warehouse_id, status)`

### `stocktake_items`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `stocktake_id` | `BIGINT NOT NULL` | `stocktakes.id` |
| `product_id` | `BIGINT NOT NULL` | `products.id` |
| `snapshot_usable` | `DECIMAL(15,3) NOT NULL` | — |
| `snapshot_damaged` | `DECIMAL(15,3) NOT NULL` | — |
| `snapshot_version` | `BIGINT NOT NULL` | — |
| `counted_usable` | `DECIMAL(15,3)` | — |
| `counted_damaged` | `DECIMAL(15,3)` | — |
| `counted_at` | `DATETIME(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(stocktake_id, product_id)`.

Foreign keys:
- `(stocktake_id)` → `stocktakes(id)`
- `(product_id)` → `products(id)`

Checks:
- `CHECK (snapshot_usable >= 0 AND snapshot_damaged >= 0 AND snapshot_version >= 0)`
- `CHECK ((counted_usable IS NULL AND counted_damaged IS NULL AND counted_at IS NULL) OR (counted_usable IS NOT NULL AND counted_damaged IS NOT NULL AND counted_usable >= 0 AND counted_damaged >= 0 AND counted_at IS NOT NULL))`

### `stock_adjustments`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `adjustment_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `warehouse_id` | `BIGINT NOT NULL` | `warehouses.id`, `stocktakes.warehouse_id` |
| `stocktake_id` | `BIGINT` | `stocktakes.id` |
| `created_by` | `BIGINT NOT NULL` | `users.id` |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'PENDING_APPROVAL'` | — |
| `reason` | `VARCHAR(500) NOT NULL` | — |
| `approved_by` | `BIGINT` | `users.id` |
| `approved_at` | `DATETIME(6)` | — |
| `rejection_reason` | `VARCHAR(500)` | — |
| `applied_at` | `DATETIME(6)` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(adjustment_number)`.

Foreign keys:
- `(warehouse_id)` → `warehouses(id)`
- `(warehouse_id, stocktake_id)` → `stocktakes(warehouse_id, id)`
- `(created_by)` → `users(id)`
- `(approved_by)` → `users(id)`

Checks:
- `CHECK (status IN ('PENDING_APPROVAL','REJECTED','APPLIED','CANCELLED'))`
- `CHECK (approved_by IS NULL OR approved_by <> created_by)`
- `CHECK (status <> 'APPLIED' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL AND applied_at IS NOT NULL))`

Explicit indexes:
- `INDEX ix_adjustments_status (status, created_at)`

### `stock_adjustment_items`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `stock_adjustment_id` | `BIGINT NOT NULL` | `stock_adjustments.id` |
| `product_id` | `BIGINT NOT NULL` | `products.id` |
| `expected_balance_version` | `BIGINT NOT NULL` | — |
| `usable_delta` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |
| `damaged_delta` | `DECIMAL(15,3) NOT NULL DEFAULT 0` | — |

Keys (PK or UNIQUE): `(id)`, `(stock_adjustment_id, product_id)`.

Foreign keys:
- `(stock_adjustment_id)` → `stock_adjustments(id)`
- `(product_id)` → `products(id)`

Checks:
- `CHECK (expected_balance_version >= 0 AND (usable_delta <> 0 OR damaged_delta <> 0))`

### `replenishment_suggestions`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `balance_id` | `BIGINT NOT NULL` | `inventory_balances.id` |
| `supplier_id` | `BIGINT` | `suppliers.id` |
| `daily_demand` | `DECIMAL(15,3) NOT NULL` | — |
| `lead_time_days` | `INT NOT NULL` | — |
| `safety_stock` | `DECIMAL(15,3) NOT NULL` | — |
| `reorder_point` | `DECIMAL(19,3) NOT NULL` | — |
| `inventory_position` | `DECIMAL(19,3) NOT NULL` | — |
| `suggested_quantity` | `DECIMAL(15,3) NOT NULL` | — |
| `demand_window_days` | `INT NOT NULL` | — |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'NEW'` | — |
| `resulting_purchase_order_id` | `BIGINT` | `purchase_orders.id` |
| `reviewed_by` | `BIGINT` | `users.id` |
| `reviewed_at` | `DATETIME(6)` | — |
| `calculated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`.

Foreign keys:
- `(balance_id)` → `inventory_balances(id)`
- `(supplier_id)` → `suppliers(id)`
- `(resulting_purchase_order_id)` → `purchase_orders(id)`
- `(reviewed_by)` → `users(id)`

Checks:
- `CHECK (daily_demand >= 0 AND lead_time_days >= 0 AND safety_stock >= 0 AND reorder_point >= 0 AND suggested_quantity > 0 AND demand_window_days > 0)`
- `CHECK (status IN ('NEW','DISMISSED','CONVERTED','SUPERSEDED'))`
- `CHECK (status <> 'CONVERTED' OR resulting_purchase_order_id IS NOT NULL)`

Explicit indexes:
- `INDEX ix_replenishment_balance_status (balance_id, status, calculated_at)`

## Customers & Sales

### `customers`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(180) NOT NULL` | — |
| `email` | `VARCHAR(254)` | — |
| `phone` | `VARCHAR(40)` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(code)`.

Explicit indexes:
- `INDEX ix_customers_name (name)`

### `customer_addresses`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `customer_id` | `BIGINT NOT NULL` | `customers.id` |
| `label` | `VARCHAR(80) NOT NULL` | — |
| `city` | `VARCHAR(100) NOT NULL` | — |
| `address` | `VARCHAR(500) NOT NULL` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |

Keys (PK or UNIQUE): `(id)`, `(customer_id, id)`.

Foreign keys:
- `(customer_id)` → `customers(id)`

### `sales_orders`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `order_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `customer_id` | `BIGINT NOT NULL` | `customers.id`, `customer_addresses.customer_id` |
| `customer_address_id` | `BIGINT` | `customer_addresses.id` |
| `warehouse_id` | `BIGINT NOT NULL` | `warehouses.id` |
| `created_by` | `BIGINT NOT NULL` | `users.id` |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'DRAFT'` | — |
| `currency` | `CHAR(3) NOT NULL` | — |
| `delivery_name` | `VARCHAR(160) NOT NULL` | — |
| `delivery_phone` | `VARCHAR(40)` | — |
| `delivery_address_snapshot` | `VARCHAR(650) NOT NULL` | — |
| `cancelled_at` | `DATETIME(6)` | — |
| `cancellation_reason` | `VARCHAR(500)` | — |
| `notes` | `VARCHAR(1000)` | — |
| `version` | `BIGINT NOT NULL DEFAULT 0` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `updated_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(order_number)`.

Foreign keys:
- `(customer_id)` → `customers(id)`
- `(customer_id, customer_address_id)` → `customer_addresses(customer_id, id)`
- `(warehouse_id)` → `warehouses(id)`
- `(created_by)` → `users(id)`

Checks:
- `CHECK (status IN ('DRAFT','RESERVED','PREPARING','DISPATCHED','DELIVERED','CANCELLED'))`
- `CHECK (version >= 0)`

Explicit indexes:
- `INDEX ix_sales_warehouse_status (warehouse_id, status)`
- `INDEX ix_sales_customer_created (customer_id, created_at)`

### `sales_order_items`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `sales_order_id` | `BIGINT NOT NULL` | `sales_orders.id` |
| `product_id` | `BIGINT NOT NULL` | `products.id` |
| `quantity` | `DECIMAL(15,3) NOT NULL` | — |
| `unit_price` | `DECIMAL(19,4) NOT NULL` | — |

Keys (PK or UNIQUE): `(id)`, `(sales_order_id, product_id)`, `(sales_order_id, id)`.

Foreign keys:
- `(sales_order_id)` → `sales_orders(id)`
- `(product_id)` → `products(id)`

Checks:
- `CHECK (quantity > 0 AND unit_price >= 0)`

### `stock_reservations`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `sales_order_item_id` | `BIGINT NOT NULL UNIQUE` | `sales_order_items.id` |
| `balance_id` | `BIGINT NOT NULL` | `inventory_balances.id` |
| `quantity` | `DECIMAL(15,3) NOT NULL` | — |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'` | — |
| `reserved_by` | `BIGINT NOT NULL` | `users.id` |
| `reserved_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `resolved_at` | `DATETIME(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(sales_order_item_id)`.

Foreign keys:
- `(sales_order_item_id)` → `sales_order_items(id)`
- `(balance_id)` → `inventory_balances(id)`
- `(reserved_by)` → `users(id)`

Checks:
- `CHECK (quantity > 0)`
- `CHECK (status IN ('ACTIVE','RELEASED','CONSUMED'))`
- `CHECK ((status = 'ACTIVE' AND resolved_at IS NULL) OR (status <> 'ACTIVE' AND resolved_at IS NOT NULL))`

Explicit indexes:
- `INDEX ix_reservations_balance_status (balance_id, status)`

### `shipments`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `shipment_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `sales_order_id` | `BIGINT NOT NULL UNIQUE` | `sales_orders.id` |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'PREPARING'` | — |
| `prepared_by` | `BIGINT NOT NULL` | `users.id` |
| `prepared_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |
| `dispatched_by` | `BIGINT` | `users.id` |
| `dispatched_at` | `DATETIME(6)` | — |
| `delivered_by` | `BIGINT` | `users.id` |
| `delivered_at` | `DATETIME(6)` | — |
| `tracking_reference` | `VARCHAR(120)` | — |
| `notes` | `VARCHAR(1000)` | — |

Keys (PK or UNIQUE): `(id)`, `(shipment_number)`, `(sales_order_id)`.

Foreign keys:
- `(sales_order_id)` → `sales_orders(id)`
- `(prepared_by)` → `users(id)`
- `(dispatched_by)` → `users(id)`
- `(delivered_by)` → `users(id)`

Checks:
- `CHECK (status IN ('PREPARING','READY','DISPATCHED','DELIVERED','CANCELLED'))`
- `CHECK (status NOT IN ('DISPATCHED','DELIVERED') OR (dispatched_by IS NOT NULL AND dispatched_at IS NOT NULL))`
- `CHECK (status <> 'DELIVERED' OR (delivered_by IS NOT NULL AND delivered_at IS NOT NULL))`

Explicit indexes:
- `INDEX ix_shipments_status_date (status, dispatched_at)`

### `sales_returns`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `return_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `sales_order_id` | `BIGINT NOT NULL` | `sales_orders.id` |
| `created_by` | `BIGINT NOT NULL` | `users.id` |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'REQUESTED'` | — |
| `reason` | `VARCHAR(500) NOT NULL` | — |
| `received_by` | `BIGINT` | `users.id` |
| `received_at` | `DATETIME(6)` | — |
| `request_key` | `VARCHAR(64) NOT NULL UNIQUE` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`, `(return_number)`, `(request_key)`, `(sales_order_id, id)`.

Foreign keys:
- `(sales_order_id)` → `sales_orders(id)`
- `(created_by)` → `users(id)`
- `(received_by)` → `users(id)`

Checks:
- `CHECK (status IN ('REQUESTED','RECEIVED','REJECTED','CANCELLED'))`
- `CHECK (status <> 'RECEIVED' OR (received_by IS NOT NULL AND received_at IS NOT NULL))`

Explicit indexes:
- `INDEX ix_sales_returns_order_status (sales_order_id, status)`

### `sales_return_items`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `sales_order_id` | `BIGINT NOT NULL` | `sales_returns.sales_order_id`, `sales_order_items.sales_order_id` |
| `sales_return_id` | `BIGINT NOT NULL` | `sales_returns.id` |
| `sales_order_item_id` | `BIGINT NOT NULL` | `sales_order_items.id` |
| `requested_quantity` | `DECIMAL(15,3) NOT NULL` | — |
| `accepted_quantity` | `DECIMAL(15,3)` | — |
| `damaged_quantity` | `DECIMAL(15,3)` | — |

Keys (PK or UNIQUE): `(id)`, `(sales_return_id, sales_order_item_id)`.

Foreign keys:
- `(sales_order_id, sales_return_id)` → `sales_returns(sales_order_id, id)`
- `(sales_order_id, sales_order_item_id)` → `sales_order_items(sales_order_id, id)`

Checks:
- `CHECK (requested_quantity > 0)`
- `CHECK ((accepted_quantity IS NULL AND damaged_quantity IS NULL) OR (accepted_quantity IS NOT NULL AND damaged_quantity IS NOT NULL AND accepted_quantity >= 0 AND damaged_quantity >= 0 AND accepted_quantity + damaged_quantity > 0 AND accepted_quantity + damaged_quantity <= requested_quantity))`

## Audit

### `audit_logs`

| Column | Definition | Reference |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `actor_user_id` | `BIGINT` | `users.id` |
| `action` | `VARCHAR(80) NOT NULL` | — |
| `entity_type` | `VARCHAR(80) NOT NULL` | — |
| `entity_id` | `BIGINT` | — |
| `before_data` | `JSON` | — |
| `after_data` | `JSON` | — |
| `reason` | `VARCHAR(500)` | — |
| `request_id` | `VARCHAR(64)` | — |
| `created_at` | `DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)` | — |

Keys (PK or UNIQUE): `(id)`.

Foreign keys:
- `(actor_user_id)` → `users(id)`

Explicit indexes:
- `INDEX ix_audit_entity_date (entity_type, entity_id, created_at)`
- `INDEX ix_audit_actor_date (actor_user_id, created_at)`

