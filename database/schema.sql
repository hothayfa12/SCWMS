-- SCWMS | MySQL 8.4 | baseline for an EMPTY scwms database.
-- Docker creates the database; no DROP or credentials in this file.
USE scwms;
SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- 01 Identity and access
CREATE TABLE roles (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(40) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE permissions (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(80) NOT NULL UNIQUE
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
 password_hash VARCHAR(255) NOT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (role_id) REFERENCES roles(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 02 Catalog (all prices are in USD)
CREATE TABLE categories (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 name VARCHAR(100) NOT NULL UNIQUE,
 active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE units (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 name VARCHAR(80) NOT NULL UNIQUE,
 symbol VARCHAR(20) NOT NULL UNIQUE,
 quantity_scale TINYINT NOT NULL DEFAULT 0,
 CHECK (quantity_scale BETWEEN 0 AND 3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE products (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 sku VARCHAR(64) NOT NULL UNIQUE,
 name VARCHAR(180) NOT NULL,
 category_id BIGINT NOT NULL,
 unit_id BIGINT NOT NULL,
 selling_price DECIMAL(12,2) NOT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 FOREIGN KEY (category_id) REFERENCES categories(id),
 FOREIGN KEY (unit_id) REFERENCES units(id),
 CHECK (selling_price >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 03 Suppliers
CREATE TABLE suppliers (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(40) NOT NULL UNIQUE,
 name VARCHAR(180) NOT NULL,
 email VARCHAR(254) NOT NULL,
 phone VARCHAR(40),
 active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 04 Warehouses
CREATE TABLE warehouses (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(40) NOT NULL UNIQUE,
 name VARCHAR(160) NOT NULL,
 address VARCHAR(500) NOT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE user_warehouses (
 user_id BIGINT NOT NULL,
 warehouse_id BIGINT NOT NULL,
 PRIMARY KEY (user_id, warehouse_id),
 FOREIGN KEY (user_id) REFERENCES users(id),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 05 Procurement: one full receipt; email delivery status is independent.
CREATE TABLE purchase_orders (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 order_number VARCHAR(40) NOT NULL UNIQUE,
 supplier_id BIGINT NOT NULL,
 warehouse_id BIGINT NOT NULL,
 created_by BIGINT NOT NULL,
 status VARCHAR(25) NOT NULL DEFAULT 'DRAFT',
 approved_by BIGINT,
 approved_at DATETIME,
 received_by BIGINT,
 received_at DATETIME,
 email_status VARCHAR(15) NOT NULL DEFAULT 'NOT_SENT',
 email_sent_at DATETIME,
 notes VARCHAR(500),
 rejection_reason VARCHAR(500),
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (supplier_id) REFERENCES suppliers(id),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 FOREIGN KEY (approved_by) REFERENCES users(id),
 FOREIGN KEY (received_by) REFERENCES users(id),
 CHECK (status IN ('DRAFT','PENDING_APPROVAL','APPROVED','REJECTED','RECEIVED','CANCELLED')),
 CHECK (email_status IN ('NOT_SENT','SENT','FAILED','UNKNOWN')),
 CHECK (approved_by IS NULL OR approved_by <> created_by),
 CHECK ((approved_by IS NULL) = (approved_at IS NULL)),
 CHECK ((received_by IS NULL) = (received_at IS NULL)),
 CHECK (status NOT IN ('APPROVED','RECEIVED') OR approved_by IS NOT NULL),
 CHECK (status <> 'RECEIVED' OR received_by IS NOT NULL),
 CHECK ((email_status = 'SENT') = (email_sent_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE purchase_order_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 purchase_order_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 quantity DECIMAL(12,3) NOT NULL,
 unit_price DECIMAL(12,2) NOT NULL,
 FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 UNIQUE (purchase_order_id, product_id),
 CHECK (quantity > 0 AND unit_price >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 06 Inventory (usable stock only)
CREATE TABLE inventory_balances (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 warehouse_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 on_hand_quantity DECIMAL(12,3) NOT NULL DEFAULT 0,
 safety_stock DECIMAL(12,3) NOT NULL DEFAULT 0,
 updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 UNIQUE (warehouse_id, product_id),
 CHECK (on_hand_quantity >= 0 AND safety_stock >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 07 Customers (single address)
CREATE TABLE customers (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 code VARCHAR(40) NOT NULL UNIQUE,
 name VARCHAR(180) NOT NULL,
 email VARCHAR(254),
 phone VARCHAR(40),
 address VARCHAR(500) NOT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 08 Sales (no advance reservation)
CREATE TABLE sales_orders (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 order_number VARCHAR(40) NOT NULL UNIQUE,
 customer_id BIGINT NOT NULL,
 warehouse_id BIGINT NOT NULL,
 created_by BIGINT NOT NULL,
 delivery_address VARCHAR(500) NOT NULL,
 status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
 notes VARCHAR(500),
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (customer_id) REFERENCES customers(id),
 FOREIGN KEY (warehouse_id) REFERENCES warehouses(id),
 FOREIGN KEY (created_by) REFERENCES users(id),
 CHECK (status IN ('DRAFT','DISPATCHED','DELIVERED','CANCELLED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE sales_order_items (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 sales_order_id BIGINT NOT NULL,
 product_id BIGINT NOT NULL,
 quantity DECIMAL(12,3) NOT NULL,
 unit_price DECIMAL(12,2) NOT NULL,
 FOREIGN KEY (sales_order_id) REFERENCES sales_orders(id),
 FOREIGN KEY (product_id) REFERENCES products(id),
 UNIQUE (sales_order_id, product_id),
 CHECK (quantity > 0 AND unit_price >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 09 Shipments (one per sale)
CREATE TABLE shipments (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 sales_order_id BIGINT NOT NULL UNIQUE,
 dispatched_by BIGINT NOT NULL,
 dispatched_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 delivered_by BIGINT,
 delivered_at DATETIME,
 tracking_reference VARCHAR(120),
 FOREIGN KEY (sales_order_id) REFERENCES sales_orders(id),
 FOREIGN KEY (dispatched_by) REFERENCES users(id),
 FOREIGN KEY (delivered_by) REFERENCES users(id),
 CHECK ((delivered_by IS NULL) = (delivered_at IS NULL)),
 CHECK (delivered_at IS NULL OR delivered_at >= dispatched_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 10 Append-only stock movements; one per order and balance.
CREATE TABLE inventory_movements (
 id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 balance_id BIGINT NOT NULL,
 movement_type VARCHAR(25) NOT NULL,
 quantity_delta DECIMAL(12,3) NOT NULL,
 purchase_order_id BIGINT,
 sales_order_id BIGINT,
 performed_by BIGINT NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (balance_id) REFERENCES inventory_balances(id),
 FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders(id),
 FOREIGN KEY (sales_order_id) REFERENCES sales_orders(id),
 FOREIGN KEY (performed_by) REFERENCES users(id),
 UNIQUE (balance_id, purchase_order_id),
 UNIQUE (balance_id, sales_order_id),
 CHECK ((movement_type = 'PURCHASE_RECEIPT' AND quantity_delta > 0 AND purchase_order_id IS NOT NULL AND sales_order_id IS NULL)
     OR (movement_type = 'SALE_DISPATCH' AND quantity_delta < 0 AND sales_order_id IS NOT NULL AND purchase_order_id IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
