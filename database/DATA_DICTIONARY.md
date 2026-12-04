# SCWMS Data Dictionary

18 tables · 103 columns. SQL definitions below are extracted from the current schema. All identifiers are BIGINT. Prices are USD. See README for cross-table rules.

## `roles` — 2 columns
Fixed employee roles

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(40) NOT NULL UNIQUE` | — |

## `permissions` — 2 columns
Operation authority codes

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(80) NOT NULL UNIQUE` | — |

## `role_permissions` — 2 columns
Role-to-permission assignments

| Column | SQL definition | References |
|---|---|---|
| `role_id` | `BIGINT NOT NULL` | roles.id |
| `permission_id` | `BIGINT NOT NULL` | permissions.id |

## `users` — 8 columns
Employee accounts

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `role_id` | `BIGINT NOT NULL` | roles.id |
| `username` | `VARCHAR(80) NOT NULL UNIQUE` | — |
| `email` | `VARCHAR(254) NOT NULL UNIQUE` | — |
| `full_name` | `VARCHAR(160) NOT NULL` | — |
| `password_hash` | `VARCHAR(255) NOT NULL` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |
| `created_at` | `DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP` | — |

## `categories` — 3 columns
Product categories

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `name` | `VARCHAR(100) NOT NULL UNIQUE` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |

## `units` — 4 columns
Seeded measurement units

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `name` | `VARCHAR(80) NOT NULL UNIQUE` | — |
| `symbol` | `VARCHAR(20) NOT NULL UNIQUE` | — |
| `quantity_scale` | `TINYINT NOT NULL DEFAULT 0` | — |

## `products` — 7 columns
Product catalog, USD selling price

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `sku` | `VARCHAR(64) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(180) NOT NULL` | — |
| `category_id` | `BIGINT NOT NULL` | categories.id |
| `unit_id` | `BIGINT NOT NULL` | units.id |
| `selling_price` | `DECIMAL(12,2) NOT NULL` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |

## `suppliers` — 6 columns
Suppliers and email recipients

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(180) NOT NULL` | — |
| `email` | `VARCHAR(254) NOT NULL` | — |
| `phone` | `VARCHAR(40)` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |

## `warehouses` — 5 columns
Storage locations

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(160) NOT NULL` | — |
| `address` | `VARCHAR(500) NOT NULL` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |

## `user_warehouses` — 2 columns
Employee warehouse access

| Column | SQL definition | References |
|---|---|---|
| `user_id` | `BIGINT NOT NULL` | users.id |
| `warehouse_id` | `BIGINT NOT NULL` | warehouses.id |

## `purchase_orders` — 15 columns
Purchase workflow and email/receipt status

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `order_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `supplier_id` | `BIGINT NOT NULL` | suppliers.id |
| `warehouse_id` | `BIGINT NOT NULL` | warehouses.id |
| `created_by` | `BIGINT NOT NULL` | users.id |
| `status` | `VARCHAR(25) NOT NULL DEFAULT 'DRAFT'` | — |
| `approved_by` | `BIGINT` | users.id |
| `approved_at` | `DATETIME` | — |
| `received_by` | `BIGINT` | users.id |
| `received_at` | `DATETIME` | — |
| `email_status` | `VARCHAR(15) NOT NULL DEFAULT 'NOT_SENT'` | — |
| `email_sent_at` | `DATETIME` | — |
| `notes` | `VARCHAR(500)` | — |
| `rejection_reason` | `VARCHAR(500)` | — |
| `created_at` | `DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP` | — |

## `purchase_order_items` — 5 columns
Purchase lines and agreed USD prices

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `purchase_order_id` | `BIGINT NOT NULL` | purchase_orders.id |
| `product_id` | `BIGINT NOT NULL` | products.id |
| `quantity` | `DECIMAL(12,3) NOT NULL` | — |
| `unit_price` | `DECIMAL(12,2) NOT NULL` | — |

## `inventory_balances` — 6 columns
Current usable stock per warehouse/product

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `warehouse_id` | `BIGINT NOT NULL` | warehouses.id |
| `product_id` | `BIGINT NOT NULL` | products.id |
| `on_hand_quantity` | `DECIMAL(12,3) NOT NULL DEFAULT 0` | — |
| `safety_stock` | `DECIMAL(12,3) NOT NULL DEFAULT 0` | — |
| `updated_at` | `DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP` | — |

## `customers` — 7 columns
Customers and single address

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `code` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `name` | `VARCHAR(180) NOT NULL` | — |
| `email` | `VARCHAR(254)` | — |
| `phone` | `VARCHAR(40)` | — |
| `address` | `VARCHAR(500) NOT NULL` | — |
| `active` | `BOOLEAN NOT NULL DEFAULT TRUE` | — |

## `sales_orders` — 9 columns
Sales workflow and address snapshot

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `order_number` | `VARCHAR(40) NOT NULL UNIQUE` | — |
| `customer_id` | `BIGINT NOT NULL` | customers.id |
| `warehouse_id` | `BIGINT NOT NULL` | warehouses.id |
| `created_by` | `BIGINT NOT NULL` | users.id |
| `delivery_address` | `VARCHAR(500) NOT NULL` | — |
| `status` | `VARCHAR(20) NOT NULL DEFAULT 'DRAFT'` | — |
| `notes` | `VARCHAR(500)` | — |
| `created_at` | `DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP` | — |

## `sales_order_items` — 5 columns
Sales lines and USD prices

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `sales_order_id` | `BIGINT NOT NULL` | sales_orders.id |
| `product_id` | `BIGINT NOT NULL` | products.id |
| `quantity` | `DECIMAL(12,3) NOT NULL` | — |
| `unit_price` | `DECIMAL(12,2) NOT NULL` | — |

## `shipments` — 7 columns
Dispatch and delivery details

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `sales_order_id` | `BIGINT NOT NULL UNIQUE` | sales_orders.id |
| `dispatched_by` | `BIGINT NOT NULL` | users.id |
| `dispatched_at` | `DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP` | — |
| `delivered_by` | `BIGINT` | users.id |
| `delivered_at` | `DATETIME` | — |
| `tracking_reference` | `VARCHAR(120)` | — |

## `inventory_movements` — 8 columns
Append-only stock ledger

| Column | SQL definition | References |
|---|---|---|
| `id` | `BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY` | — |
| `balance_id` | `BIGINT NOT NULL` | inventory_balances.id |
| `movement_type` | `VARCHAR(25) NOT NULL` | — |
| `quantity_delta` | `DECIMAL(12,3) NOT NULL` | — |
| `purchase_order_id` | `BIGINT` | purchase_orders.id |
| `sales_order_id` | `BIGINT` | sales_orders.id |
| `performed_by` | `BIGINT NOT NULL` | users.id |
| `created_at` | `DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP` | — |

## MongoDB
Original three collections and indexes remain unchanged; see README and mongo-init.js.
