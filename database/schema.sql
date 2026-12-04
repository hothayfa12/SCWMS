-- SCWMS v1.0 | MySQL 8.4 LTS | initial schema for an EMPTY scwms database
-- No DROP, no disabling FK checks, no accounts or passwords.
USE scwms;
SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- 01 Identity & access
CREATE TABLE roles (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(40) NOT NULL UNIQUE,
 name VARCHAR(100) NOT NULL,
 description VARCHAR(255)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE permissions (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(80) NOT NULL UNIQUE,
 description VARCHAR(255) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE role_permissions (
 role_id BIGINT NOT NULL,
 permission_id BIGINT NOT NULL,
 PRIMARY KEY (role_id, permission_id),
 FOREIGN KEY (role_id) REFERENCES roles(id),
 FOREIGN KEY (permission_id) REFERENCES permissions(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE users (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 role_id BIGINT NOT NULL,
 username VARCHAR(80) NOT NULL UNIQUE,
 email VARCHAR(254) NOT NULL UNIQUE,
 full_name VARCHAR(160) NOT NULL,
 phone VARCHAR(40),
 password_hash VARCHAR(255) NOT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
 FOREIGN KEY (role_id) REFERENCES roles(id),
 INDEX ix_users_role_active (role_id, active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 02 Product catalog
CREATE TABLE categories (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 name VARCHAR(100) NOT NULL UNIQUE,
 description VARCHAR(500),
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE units (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 name VARCHAR(80) NOT NULL UNIQUE,
 symbol VARCHAR(20) NOT NULL UNIQUE,
 quantity_scale TINYINT NOT NULL DEFAULT 0,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 CHECK (quantity_scale BETWEEN 0 AND 3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE products (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 sku VARCHAR(64) NOT NULL UNIQUE,
 name VARCHAR(180) NOT NULL,
 category_id BIGINT NOT NULL,
 unit_id BIGINT NOT NULL,
 selling_price DECIMAL(19,4) NOT NULL,
 selling_currency CHAR(3) NOT NULL,
 description VARCHAR(1000),
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
 FOREIGN KEY (category_id) REFERENCES categories(id),
 FOREIGN KEY (unit_id) REFERENCES units(id),
 CHECK (selling_price >= 0),
 INDEX ix_products_category_active (category_id, active),
 INDEX ix_products_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 03 Suppliers
CREATE TABLE suppliers (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(40) NOT NULL UNIQUE,
 name VARCHAR(180) NOT NULL,
 email VARCHAR(254) NOT NULL,
 phone VARCHAR(40),
 address VARCHAR(500),
 contact_name VARCHAR(160),
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
 INDEX ix_suppliers_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE supplier_products (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 supplier_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 unit_price DECIMAL(19,4) NOT NULL,
 currency CHAR(3) NOT NULL,
 lead_time_days INT NOT NULL,
 minimum_order_quantity DECIMAL(15,3) NOT NULL DEFAULT 0,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
 UNIQUE (supplier_id, product_id),
 FOREIGN KEY (supplier_id) REFERENCES suppliers(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 CHECK (unit_price >= 0 AND lead_time_days >= 0 AND minimum_order_quantity >= 0),
 INDEX ix_supplier_products_product (product_id, active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 04 Warehouses
CREATE TABLE warehouses (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(40) NOT NULL UNIQUE,
 name VARCHAR(160) NOT NULL,
 address VARCHAR(500) NOT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE user_warehouses (
 user_id BIGINT NOT NULL,
 warehouse_id BIGINT NOT NULL,
 PRIMARY KEY (user_id, warehouse_id),
 FOREIGN KEY (user_id) REFERENCES users(id),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 05 Procurement: header/detail, revisions, mail delivery, physical receipts/returns
CREATE TABLE purchase_orders (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 order_number VARCHAR(40) NOT NULL UNIQUE,
 supplier_id BIGINT NOT NULL,
 warehouse_id BIGINT NOT NULL,
 created_by BIGINT NOT NULL,
 status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
 revision INT NOT NULL DEFAULT 1,
 currency CHAR(3) NOT NULL,
 comparison_currency CHAR(3),
 exchange_rate DECIMAL(20,10),
 exchange_rate_at DATETIME(6),
 exchange_rate_source VARCHAR(100),
 supplier_email_snapshot VARCHAR(254) NOT NULL,
 approved_by BIGINT,
 approved_at DATETIME(6),
 rejection_reason VARCHAR(500),
 supplier_confirmed_at DATETIME(6),
 expected_delivery_at DATETIME(6),
 arrival_reported_at DATETIME(6),
 closed_at DATETIME(6),
 close_reason VARCHAR(500),
 payment_status VARCHAR(20) NOT NULL DEFAULT 'UNPAID',
 payment_updated_by BIGINT,
 payment_updated_at DATETIME(6),
 notes VARCHAR(1000),
 version BIGINT NOT NULL DEFAULT 0,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
 FOREIGN KEY (supplier_id) REFERENCES suppliers(id),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 FOREIGN KEY (approved_by) REFERENCES users(id),
 FOREIGN KEY (payment_updated_by) REFERENCES users(id),
 CHECK (status IN ('DRAFT','PENDING_APPROVAL','REJECTED','APPROVED','AWAITING_CONFIRMATION','CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED','RECEIVED','CLOSED','CANCELLED')),
 CHECK (revision > 0 AND version >= 0),
 CHECK (approved_by IS NULL OR approved_by <> created_by),
 CHECK ((approved_by IS NULL AND approved_at IS NULL) OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
 CHECK (payment_status IN ('UNPAID','PARTIAL','PAID')),
 CHECK ((comparison_currency IS NULL AND exchange_rate IS NULL AND exchange_rate_at IS NULL AND exchange_rate_source IS NULL) OR (comparison_currency IS NOT NULL AND exchange_rate IS NOT NULL AND exchange_rate > 0 AND exchange_rate_at IS NOT NULL AND exchange_rate_source IS NOT NULL)),
 INDEX ix_po_warehouse_status (warehouse_id, status, expected_delivery_at),
 INDEX ix_po_supplier_created (supplier_id, created_at),
 INDEX ix_po_status_due (status, expected_delivery_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE purchase_order_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 purchase_order_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 quantity DECIMAL(15,3) NOT NULL,
 unit_price DECIMAL(19,4) NOT NULL,
 UNIQUE (purchase_order_id, product_id),
 UNIQUE (purchase_order_id, id),
 FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 CHECK (quantity > 0 AND unit_price >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE purchase_order_dispatches (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 purchase_order_id BIGINT NOT NULL,
 revision INT NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
 recipient_email VARCHAR(254) NOT NULL,
 document_snapshot JSON NOT NULL,
 provider_message_id VARCHAR(255) COLLATE utf8mb4_bin UNIQUE,
 provider_thread_id VARCHAR(255) COLLATE utf8mb4_bin,
 attempt_count INT NOT NULL DEFAULT 0,
 last_attempt_at DATETIME(6),
 sent_at DATETIME(6),
 last_error VARCHAR(1000),
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 UNIQUE (purchase_order_id, revision),
 FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders(id),
 CHECK (revision > 0 AND attempt_count >= 0),
 CHECK (status IN ('PENDING','SENDING','SENT','FAILED','UNKNOWN')),
 CHECK (status <> 'SENT' OR (sent_at IS NOT NULL AND provider_message_id IS NOT NULL AND provider_thread_id IS NOT NULL)),
 INDEX ix_dispatch_thread (provider_thread_id),
 INDEX ix_dispatch_status (status, last_attempt_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE goods_receipts (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 receipt_number VARCHAR(40) NOT NULL UNIQUE,
 purchase_order_id BIGINT NOT NULL,
 received_by BIGINT NOT NULL,
 request_key VARCHAR(64) NOT NULL UNIQUE,
 received_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 notes VARCHAR(1000),
 UNIQUE (purchase_order_id, id),
 FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders(id),
 FOREIGN KEY (received_by) REFERENCES users(id),
 INDEX ix_receipts_po_date (purchase_order_id, received_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE goods_receipt_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 purchase_order_id BIGINT NOT NULL,
 goods_receipt_id BIGINT NOT NULL,
 purchase_order_item_id BIGINT NOT NULL,
 accepted_quantity DECIMAL(15,3) NOT NULL,
 damaged_quantity DECIMAL(15,3) NOT NULL DEFAULT 0,
 damage_notes VARCHAR(500),
 UNIQUE (goods_receipt_id, purchase_order_item_id),
 UNIQUE (purchase_order_id, id),
 FOREIGN KEY (purchase_order_id, goods_receipt_id) REFERENCES goods_receipts(purchase_order_id, id),
 FOREIGN KEY (purchase_order_id, purchase_order_item_id) REFERENCES purchase_order_items(purchase_order_id, id),
 CHECK (accepted_quantity >= 0 AND damaged_quantity >= 0 AND accepted_quantity + damaged_quantity > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE purchase_returns (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 return_number VARCHAR(40) NOT NULL UNIQUE,
 purchase_order_id BIGINT NOT NULL,
 created_by BIGINT NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
 reason VARCHAR(500) NOT NULL,
 dispatched_by BIGINT,
 dispatched_at DATETIME(6),
 request_key VARCHAR(64) NOT NULL UNIQUE,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 UNIQUE (purchase_order_id, id),
 FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders(id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 FOREIGN KEY (dispatched_by) REFERENCES users(id),
 CHECK (status IN ('DRAFT','REQUESTED','DISPATCHED','CANCELLED')),
 CHECK (status <> 'DISPATCHED' OR (dispatched_by IS NOT NULL AND dispatched_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE purchase_return_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 purchase_order_id BIGINT NOT NULL,
 purchase_return_id BIGINT NOT NULL,
 goods_receipt_item_id BIGINT NOT NULL,
 usable_quantity DECIMAL(15,3) NOT NULL DEFAULT 0,
 damaged_quantity DECIMAL(15,3) NOT NULL DEFAULT 0,
 UNIQUE (purchase_return_id, goods_receipt_item_id),
 FOREIGN KEY (purchase_order_id, purchase_return_id) REFERENCES purchase_returns(purchase_order_id, id),
 FOREIGN KEY (purchase_order_id, goods_receipt_item_id) REFERENCES goods_receipt_items(purchase_order_id, id),
 CHECK (usable_quantity >= 0 AND damaged_quantity >= 0 AND usable_quantity + damaged_quantity > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 06 Inventory: usable and quarantined stock, no stored available or incoming quantity
CREATE TABLE inventory_balances (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 warehouse_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 on_hand_quantity DECIMAL(15,3) NOT NULL DEFAULT 0,
 reserved_quantity DECIMAL(15,3) NOT NULL DEFAULT 0,
 damaged_quantity DECIMAL(15,3) NOT NULL DEFAULT 0,
 safety_stock DECIMAL(15,3) NOT NULL DEFAULT 0,
 version BIGINT NOT NULL DEFAULT 0,
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
 UNIQUE (warehouse_id, product_id),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 CHECK (on_hand_quantity >= 0 AND reserved_quantity >= 0 AND reserved_quantity <= on_hand_quantity AND damaged_quantity >= 0 AND safety_stock >= 0 AND version >= 0),
 INDEX ix_balances_product (product_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE inventory_movements (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 balance_id BIGINT NOT NULL,
 movement_type VARCHAR(30) NOT NULL,
 on_hand_delta DECIMAL(15,3) NOT NULL DEFAULT 0,
 reserved_delta DECIMAL(15,3) NOT NULL DEFAULT 0,
 damaged_delta DECIMAL(15,3) NOT NULL DEFAULT 0,
 source_type VARCHAR(40) NOT NULL,
 source_id BIGINT NOT NULL,
 event_key VARCHAR(120) NOT NULL UNIQUE,
 reversal_of_id BIGINT UNIQUE,
 performed_by BIGINT NOT NULL,
 reason VARCHAR(500),
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY (balance_id) REFERENCES inventory_balances(id),
 FOREIGN KEY (performed_by) REFERENCES users(id),
 FOREIGN KEY (reversal_of_id) REFERENCES inventory_movements(id),
 CHECK (movement_type IN ('PURCHASE_RECEIPT','PURCHASE_RETURN','RESERVE','RELEASE','SALE_DISPATCH','SALE_RETURN','TRANSFER_OUT','TRANSFER_IN','ADJUSTMENT','REVERSAL')),
 CHECK (on_hand_delta <> 0 OR reserved_delta <> 0 OR damaged_delta <> 0),
 CHECK ((movement_type = 'REVERSAL' AND reversal_of_id IS NOT NULL) OR (movement_type <> 'REVERSAL' AND reversal_of_id IS NULL)),
 INDEX ix_movements_balance_date (balance_id, created_at),
 INDEX ix_movements_source (source_type, source_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE stock_transfers (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 transfer_number VARCHAR(40) NOT NULL UNIQUE,
 source_warehouse_id BIGINT NOT NULL,
 destination_warehouse_id BIGINT NOT NULL,
 created_by BIGINT NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
 approved_by BIGINT,
 approved_at DATETIME(6),
 dispatched_by BIGINT,
 dispatched_at DATETIME(6),
 received_by BIGINT,
 received_at DATETIME(6),
 notes VARCHAR(1000),
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY (source_warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (destination_warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 FOREIGN KEY (approved_by) REFERENCES users(id),
 FOREIGN KEY (dispatched_by) REFERENCES users(id),
 FOREIGN KEY (received_by) REFERENCES users(id),
 CHECK (source_warehouse_id <> destination_warehouse_id),
 CHECK (status IN ('DRAFT','PENDING_APPROVAL','APPROVED','IN_TRANSIT','RECEIVED','REJECTED','CANCELLED')),
 CHECK (status NOT IN ('APPROVED','IN_TRANSIT','RECEIVED') OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
 CHECK (status NOT IN ('IN_TRANSIT','RECEIVED') OR (dispatched_by IS NOT NULL AND dispatched_at IS NOT NULL)),
 CHECK (status <> 'RECEIVED' OR (received_by IS NOT NULL AND received_at IS NOT NULL)),
 INDEX ix_transfers_source_status (source_warehouse_id, status),
 INDEX ix_transfers_destination_status (destination_warehouse_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE stock_transfer_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 stock_transfer_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 quantity DECIMAL(15,3) NOT NULL,
 received_usable_quantity DECIMAL(15,3),
 received_damaged_quantity DECIMAL(15,3),
 UNIQUE (stock_transfer_id, product_id),
 FOREIGN KEY (stock_transfer_id) REFERENCES stock_transfers(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 CHECK (quantity > 0),
 CHECK ((received_usable_quantity IS NULL AND received_damaged_quantity IS NULL) OR (received_usable_quantity IS NOT NULL AND received_damaged_quantity IS NOT NULL AND received_usable_quantity >= 0 AND received_damaged_quantity >= 0 AND received_usable_quantity + received_damaged_quantity = quantity))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE stocktakes (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 stocktake_number VARCHAR(40) NOT NULL UNIQUE,
 warehouse_id BIGINT NOT NULL,
 created_by BIGINT NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
 submitted_at DATETIME(6),
 notes VARCHAR(1000),
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 UNIQUE (warehouse_id, id),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 CHECK (status IN ('DRAFT','SUBMITTED','COMPLETED','CANCELLED')),
 INDEX ix_stocktakes_warehouse_status (warehouse_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE stocktake_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 stocktake_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 snapshot_usable DECIMAL(15,3) NOT NULL,
 snapshot_damaged DECIMAL(15,3) NOT NULL,
 snapshot_version BIGINT NOT NULL,
 counted_usable DECIMAL(15,3),
 counted_damaged DECIMAL(15,3),
 counted_at DATETIME(6),
 UNIQUE (stocktake_id, product_id),
 FOREIGN KEY (stocktake_id) REFERENCES stocktakes(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 CHECK (snapshot_usable >= 0 AND snapshot_damaged >= 0 AND snapshot_version >= 0),
 CHECK ((counted_usable IS NULL AND counted_damaged IS NULL AND counted_at IS NULL) OR (counted_usable IS NOT NULL AND counted_damaged IS NOT NULL AND counted_usable >= 0 AND counted_damaged >= 0 AND counted_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE stock_adjustments (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 adjustment_number VARCHAR(40) NOT NULL UNIQUE,
 warehouse_id BIGINT NOT NULL,
 stocktake_id BIGINT,
 created_by BIGINT NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'PENDING_APPROVAL',
 reason VARCHAR(500) NOT NULL,
 approved_by BIGINT,
 approved_at DATETIME(6),
 rejection_reason VARCHAR(500),
 applied_at DATETIME(6),
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (warehouse_id, stocktake_id) REFERENCES stocktakes(warehouse_id, id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 FOREIGN KEY (approved_by) REFERENCES users(id),
 CHECK (status IN ('PENDING_APPROVAL','REJECTED','APPLIED','CANCELLED')),
 CHECK (approved_by IS NULL OR approved_by <> created_by),
 CHECK (status <> 'APPLIED' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL AND applied_at IS NOT NULL)),
 INDEX ix_adjustments_status (status, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE stock_adjustment_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 stock_adjustment_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 expected_balance_version BIGINT NOT NULL,
 usable_delta DECIMAL(15,3) NOT NULL DEFAULT 0,
 damaged_delta DECIMAL(15,3) NOT NULL DEFAULT 0,
 UNIQUE (stock_adjustment_id, product_id),
 FOREIGN KEY (stock_adjustment_id) REFERENCES stock_adjustments(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 CHECK (expected_balance_version >= 0 AND (usable_delta <> 0 OR damaged_delta <> 0))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE replenishment_suggestions (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 balance_id BIGINT NOT NULL,
 supplier_id BIGINT,
 daily_demand DECIMAL(15,3) NOT NULL,
 lead_time_days INT NOT NULL,
 safety_stock DECIMAL(15,3) NOT NULL,
 reorder_point DECIMAL(19,3) NOT NULL,
 inventory_position DECIMAL(19,3) NOT NULL,
 suggested_quantity DECIMAL(15,3) NOT NULL,
 demand_window_days INT NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'NEW',
 resulting_purchase_order_id BIGINT,
 reviewed_by BIGINT,
 reviewed_at DATETIME(6),
 calculated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY (balance_id) REFERENCES inventory_balances(id),
 FOREIGN KEY (supplier_id) REFERENCES suppliers(id),
 FOREIGN KEY (resulting_purchase_order_id) REFERENCES purchase_orders(id),
 FOREIGN KEY (reviewed_by) REFERENCES users(id),
 CHECK (daily_demand >= 0 AND lead_time_days >= 0 AND safety_stock >= 0 AND reorder_point >= 0 AND suggested_quantity > 0 AND demand_window_days > 0),
 CHECK (status IN ('NEW','DISMISSED','CONVERTED','SUPERSEDED')),
 CHECK (status <> 'CONVERTED' OR resulting_purchase_order_id IS NOT NULL),
 INDEX ix_replenishment_balance_status (balance_id, status, calculated_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 07 Customers
CREATE TABLE customers (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(40) NOT NULL UNIQUE,
 name VARCHAR(180) NOT NULL,
 email VARCHAR(254),
 phone VARCHAR(40),
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
 INDEX ix_customers_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE customer_addresses (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 customer_id BIGINT NOT NULL,
 label VARCHAR(80) NOT NULL,
 city VARCHAR(100) NOT NULL,
 address VARCHAR(500) NOT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 UNIQUE (customer_id, id),
 FOREIGN KEY (customer_id) REFERENCES customers(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 08 Sales, reservations and shipments
CREATE TABLE sales_orders (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 order_number VARCHAR(40) NOT NULL UNIQUE,
 customer_id BIGINT NOT NULL,
 customer_address_id BIGINT,
 warehouse_id BIGINT NOT NULL,
 created_by BIGINT NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
 currency CHAR(3) NOT NULL,
 delivery_name VARCHAR(160) NOT NULL,
 delivery_phone VARCHAR(40),
 delivery_address_snapshot VARCHAR(650) NOT NULL,
 cancelled_at DATETIME(6),
 cancellation_reason VARCHAR(500),
 notes VARCHAR(1000),
 version BIGINT NOT NULL DEFAULT 0,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
 FOREIGN KEY (customer_id) REFERENCES customers(id),
 FOREIGN KEY (customer_id, customer_address_id) REFERENCES customer_addresses(customer_id, id),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 CHECK (status IN ('DRAFT','RESERVED','PREPARING','DISPATCHED','DELIVERED','CANCELLED')),
 CHECK (version >= 0),
 INDEX ix_sales_warehouse_status (warehouse_id, status),
 INDEX ix_sales_customer_created (customer_id, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE sales_order_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 sales_order_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 quantity DECIMAL(15,3) NOT NULL,
 unit_price DECIMAL(19,4) NOT NULL,
 UNIQUE (sales_order_id, product_id),
 UNIQUE (sales_order_id, id),
 FOREIGN KEY (sales_order_id) REFERENCES sales_orders(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 CHECK (quantity > 0 AND unit_price >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE stock_reservations (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 sales_order_item_id BIGINT NOT NULL UNIQUE,
 balance_id BIGINT NOT NULL,
 quantity DECIMAL(15,3) NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
 reserved_by BIGINT NOT NULL,
 reserved_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 resolved_at DATETIME(6),
 FOREIGN KEY (sales_order_item_id) REFERENCES sales_order_items(id),
 FOREIGN KEY (balance_id) REFERENCES inventory_balances(id),
 FOREIGN KEY (reserved_by) REFERENCES users(id),
 CHECK (quantity > 0),
 CHECK (status IN ('ACTIVE','RELEASED','CONSUMED')),
 CHECK ((status = 'ACTIVE' AND resolved_at IS NULL) OR (status <> 'ACTIVE' AND resolved_at IS NOT NULL)),
 INDEX ix_reservations_balance_status (balance_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE shipments (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 shipment_number VARCHAR(40) NOT NULL UNIQUE,
 sales_order_id BIGINT NOT NULL UNIQUE,
 status VARCHAR(20) NOT NULL DEFAULT 'PREPARING',
 prepared_by BIGINT NOT NULL,
 prepared_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 dispatched_by BIGINT,
 dispatched_at DATETIME(6),
 delivered_by BIGINT,
 delivered_at DATETIME(6),
 tracking_reference VARCHAR(120),
 notes VARCHAR(1000),
 FOREIGN KEY (sales_order_id) REFERENCES sales_orders(id),
 FOREIGN KEY (prepared_by) REFERENCES users(id),
 FOREIGN KEY (dispatched_by) REFERENCES users(id),
 FOREIGN KEY (delivered_by) REFERENCES users(id),
 CHECK (status IN ('PREPARING','READY','DISPATCHED','DELIVERED','CANCELLED')),
 CHECK (status NOT IN ('DISPATCHED','DELIVERED') OR (dispatched_by IS NOT NULL AND dispatched_at IS NOT NULL)),
 CHECK (status <> 'DELIVERED' OR (delivered_by IS NOT NULL AND delivered_at IS NOT NULL)),
 INDEX ix_shipments_status_date (status, dispatched_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE sales_returns (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 return_number VARCHAR(40) NOT NULL UNIQUE,
 sales_order_id BIGINT NOT NULL,
 created_by BIGINT NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'REQUESTED',
 reason VARCHAR(500) NOT NULL,
 received_by BIGINT,
 received_at DATETIME(6),
 request_key VARCHAR(64) NOT NULL UNIQUE,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 UNIQUE (sales_order_id, id),
 FOREIGN KEY (sales_order_id) REFERENCES sales_orders(id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 FOREIGN KEY (received_by) REFERENCES users(id),
 CHECK (status IN ('REQUESTED','RECEIVED','REJECTED','CANCELLED')),
 CHECK (status <> 'RECEIVED' OR (received_by IS NOT NULL AND received_at IS NOT NULL)),
 INDEX ix_sales_returns_order_status (sales_order_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE sales_return_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 sales_order_id BIGINT NOT NULL,
 sales_return_id BIGINT NOT NULL,
 sales_order_item_id BIGINT NOT NULL,
 requested_quantity DECIMAL(15,3) NOT NULL,
 accepted_quantity DECIMAL(15,3),
 damaged_quantity DECIMAL(15,3),
 UNIQUE (sales_return_id, sales_order_item_id),
 FOREIGN KEY (sales_order_id, sales_return_id) REFERENCES sales_returns(sales_order_id, id),
 FOREIGN KEY (sales_order_id, sales_order_item_id) REFERENCES sales_order_items(sales_order_id, id),
 CHECK (requested_quantity > 0),
 CHECK ((accepted_quantity IS NULL AND damaged_quantity IS NULL) OR (accepted_quantity IS NOT NULL AND damaged_quantity IS NOT NULL AND accepted_quantity >= 0 AND damaged_quantity >= 0 AND accepted_quantity + damaged_quantity > 0 AND accepted_quantity + damaged_quantity <= requested_quantity))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 09 Audit: append only from application; polymorphic target intentionally not an FK
CREATE TABLE audit_logs (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 actor_user_id BIGINT,
 action VARCHAR(80) NOT NULL,
 entity_type VARCHAR(80) NOT NULL,
 entity_id BIGINT,
 before_data JSON,
 after_data JSON,
 reason VARCHAR(500),
 request_id VARCHAR(64),
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY (actor_user_id) REFERENCES users(id),
 INDEX ix_audit_entity_date (entity_type, entity_id, created_at),
 INDEX ix_audit_actor_date (actor_user_id, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
