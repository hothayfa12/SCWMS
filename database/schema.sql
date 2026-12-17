-- SCWMS | MySQL 8.4 | schema for an empty scwms database.
-- Names and statuses follow docs/DATA_MODEL.md and SRS section 4.
-- No DROP, triggers or procedures. Later changes go in updates/.
-- State transitions, locking and warehouse scope are enforced in the services;
-- the constraints below catch anything that slips through.
SET NAMES utf8mb4;

-- 01 Identity and access
CREATE TABLE employees (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(190) NOT NULL,
  password_hash VARCHAR(100) NOT NULL,
  role VARCHAR(20) NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'ACTIVE',
  phone VARCHAR(40),
  job_title VARCHAR(80),
  last_login_at DATETIME(3),
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_employees_email (email),
  KEY ix_employees_role_status (role, status),
  CONSTRAINT ck_employees_role CHECK (role IN ('ADMIN','PROCUREMENT','WAREHOUSE','SALES')),
  CONSTRAINT ck_employees_status CHECK (status IN ('ACTIVE','INACTIVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE warehouses (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(20) NOT NULL,
  name VARCHAR(120) NOT NULL,
  city VARCHAR(80) NOT NULL,
  address VARCHAR(255) NOT NULL,
  latitude DECIMAL(9,6),
  longitude DECIMAL(9,6),
  status VARCHAR(10) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_warehouses_code (code),
  CONSTRAINT ck_warehouses_status CHECK (status IN ('ACTIVE','INACTIVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- Which warehouses an employee can work in.
CREATE TABLE employee_warehouses (
  employee_id BIGINT UNSIGNED NOT NULL,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  assigned_by BIGINT UNSIGNED,
  assigned_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (employee_id, warehouse_id),
  KEY ix_employee_warehouses_warehouse (warehouse_id),
  CONSTRAINT fk_employee_warehouses_employee FOREIGN KEY (employee_id) REFERENCES employees (id),
  CONSTRAINT fk_employee_warehouses_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id),
  CONSTRAINT fk_employee_warehouses_assigned_by FOREIGN KEY (assigned_by) REFERENCES employees (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 02 Catalog
CREATE TABLE categories (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(80) NOT NULL,
  description VARCHAR(255),
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_categories_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE units (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(10) NOT NULL,
  name VARCHAR(40) NOT NULL,
  allows_decimal BOOLEAN NOT NULL DEFAULT FALSE,
  UNIQUE KEY uq_units_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- sale_price stays in the product currency; exchange rates never rewrite it.
CREATE TABLE products (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  sku VARCHAR(40) NOT NULL,
  name VARCHAR(150) NOT NULL,
  description VARCHAR(500),
  category_id BIGINT UNSIGNED NOT NULL,
  unit_id BIGINT UNSIGNED NOT NULL,
  sale_price DECIMAL(14,2) NOT NULL,
  currency CHAR(3) NOT NULL DEFAULT 'USD',
  low_stock_threshold DECIMAL(14,3) NOT NULL DEFAULT 0,
  status VARCHAR(10) NOT NULL DEFAULT 'ACTIVE',
  created_by BIGINT UNSIGNED,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_products_sku (sku),
  KEY ix_products_category (category_id),
  KEY ix_products_unit (unit_id),
  KEY ix_products_status_name (status, name),
  CONSTRAINT fk_products_category FOREIGN KEY (category_id) REFERENCES categories (id),
  CONSTRAINT fk_products_unit FOREIGN KEY (unit_id) REFERENCES units (id),
  CONSTRAINT fk_products_created_by FOREIGN KEY (created_by) REFERENCES employees (id),
  CONSTRAINT ck_products_price CHECK (sale_price >= 0),
  CONSTRAINT ck_products_threshold CHECK (low_stock_threshold >= 0),
  CONSTRAINT ck_products_status CHECK (status IN ('ACTIVE','INACTIVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 03 Suppliers
CREATE TABLE suppliers (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(20) NOT NULL,
  name VARCHAR(150) NOT NULL,
  contact_person VARCHAR(120),
  email VARCHAR(190) NOT NULL,
  phone VARCHAR(40),
  address VARCHAR(255),
  country VARCHAR(60),
  default_currency CHAR(3) NOT NULL DEFAULT 'USD',
  notes VARCHAR(500),
  status VARCHAR(10) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_suppliers_code (code),
  KEY ix_suppliers_status_name (status, name),
  CONSTRAINT ck_suppliers_status CHECK (status IN ('ACTIVE','INACTIVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- One offer per supplier and product.
CREATE TABLE supplier_products (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  supplier_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  unit_price DECIMAL(14,2) NOT NULL,
  currency CHAR(3) NOT NULL,
  lead_time_days SMALLINT UNSIGNED NOT NULL DEFAULT 7,
  min_order_qty DECIMAL(14,3) NOT NULL DEFAULT 1,
  is_preferred BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_supplier_products (supplier_id, product_id),
  KEY ix_supplier_products_product (product_id),
  CONSTRAINT fk_supplier_products_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers (id),
  CONSTRAINT fk_supplier_products_product FOREIGN KEY (product_id) REFERENCES products (id),
  CONSTRAINT ck_supplier_products_price CHECK (unit_price >= 0),
  CONSTRAINT ck_supplier_products_min_qty CHECK (min_order_qty > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 04 Procurement
-- DRAFT -> PENDING_APPROVAL -> AWAITING_CONFIRMATION -> CONFIRMED -> IN_TRANSIT
--   -> PARTIALLY_RECEIVED -> RECEIVED. REJECTED goes back to DRAFT on revise. CANCELLED.
-- email_send_status UNKNOWN: a send was started but its result is not known. Don't resend blindly.
CREATE TABLE purchase_orders (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_number VARCHAR(30) NOT NULL,
  supplier_id BIGINT UNSIGNED NOT NULL,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
  currency CHAR(3) NOT NULL,
  subtotal DECIMAL(14,2) NOT NULL DEFAULT 0,
  total DECIMAL(14,2) NOT NULL DEFAULT 0,
  exchange_rate_to_usd DECIMAL(18,8),
  exchange_rate_at DATETIME(3),
  total_usd DECIMAL(14,2),
  expected_arrival DATE,
  payment_status VARCHAR(10) NOT NULL DEFAULT 'UNPAID',
  email_send_status VARCHAR(10) NOT NULL DEFAULT 'NOT_SENT',
  email_sent_at DATETIME(3),
  notes VARCHAR(500),
  created_by BIGINT UNSIGNED NOT NULL,
  submitted_at DATETIME(3),
  approved_by BIGINT UNSIGNED,
  approved_at DATETIME(3),
  rejection_reason VARCHAR(500),
  supplier_confirmed_at DATETIME(3),
  received_at DATETIME(3),
  cancelled_at DATETIME(3),
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_purchase_orders_number (order_number),
  KEY ix_purchase_orders_status_created (status, created_at),
  KEY ix_purchase_orders_supplier_created (supplier_id, created_at),
  KEY ix_purchase_orders_warehouse_status (warehouse_id, status),
  KEY ix_purchase_orders_expected_arrival (expected_arrival),
  CONSTRAINT fk_purchase_orders_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers (id),
  CONSTRAINT fk_purchase_orders_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id),
  CONSTRAINT fk_purchase_orders_created_by FOREIGN KEY (created_by) REFERENCES employees (id),
  CONSTRAINT fk_purchase_orders_approved_by FOREIGN KEY (approved_by) REFERENCES employees (id),
  CONSTRAINT ck_purchase_orders_status CHECK (status IN ('DRAFT','PENDING_APPROVAL','AWAITING_CONFIRMATION',
    'CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED','RECEIVED','REJECTED','CANCELLED')),
  CONSTRAINT ck_purchase_orders_payment CHECK (payment_status IN ('UNPAID','PARTIAL','PAID')),
  CONSTRAINT ck_purchase_orders_email CHECK (email_send_status IN ('NOT_SENT','UNKNOWN','SENT','FAILED')),
  CONSTRAINT ck_purchase_orders_amounts CHECK (subtotal >= 0 AND total >= 0),
  CONSTRAINT ck_purchase_orders_rate CHECK (exchange_rate_to_usd IS NULL OR exchange_rate_to_usd > 0),
  CONSTRAINT ck_purchase_orders_no_self_approval CHECK (approved_by IS NULL OR approved_by <> created_by)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- received_qty is the usable quantity received so far.
CREATE TABLE purchase_order_items (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  purchase_order_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  quantity DECIMAL(14,3) NOT NULL,
  unit_price DECIMAL(14,2) NOT NULL,
  line_total DECIMAL(14,2) AS (ROUND(quantity * unit_price, 2)) STORED,
  received_qty DECIMAL(14,3) NOT NULL DEFAULT 0,
  damaged_qty DECIMAL(14,3) NOT NULL DEFAULT 0,
  UNIQUE KEY uq_purchase_order_items_product (purchase_order_id, product_id),
  KEY ix_purchase_order_items_product (product_id),
  CONSTRAINT fk_purchase_order_items_order FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders (id) ON DELETE CASCADE,
  CONSTRAINT fk_purchase_order_items_product FOREIGN KEY (product_id) REFERENCES products (id),
  CONSTRAINT ck_purchase_order_items_qty CHECK (quantity > 0),
  CONSTRAINT ck_purchase_order_items_price CHECK (unit_price >= 0),
  CONSTRAINT ck_purchase_order_items_received CHECK (received_qty >= 0 AND damaged_qty >= 0
    AND received_qty + damaged_qty <= quantity)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- Approval decisions and status history (PO timeline). Insert only.
CREATE TABLE purchase_order_events (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  purchase_order_id BIGINT UNSIGNED NOT NULL,
  actor_id BIGINT UNSIGNED NOT NULL,
  event_type VARCHAR(30) NOT NULL,
  from_status VARCHAR(30),
  to_status VARCHAR(30) NOT NULL,
  reason VARCHAR(500),
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY ix_purchase_order_events_order (purchase_order_id, created_at),
  CONSTRAINT fk_purchase_order_events_order FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders (id) ON DELETE CASCADE,
  CONSTRAINT fk_purchase_order_events_actor FOREIGN KEY (actor_id) REFERENCES employees (id),
  CONSTRAINT ck_purchase_order_events_type CHECK (event_type IN ('CREATED','SUBMITTED','APPROVED','REJECTED',
    'REVISED','SUPPLIER_CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED','RECEIVED','CANCELLED','PAYMENT_UPDATED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE receipts (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  receipt_number VARCHAR(30) NOT NULL,
  purchase_order_id BIGINT UNSIGNED NOT NULL,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  received_by BIGINT UNSIGNED NOT NULL,
  received_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  notes VARCHAR(500),
  UNIQUE KEY uq_receipts_number (receipt_number),
  KEY ix_receipts_order (purchase_order_id),
  KEY ix_receipts_warehouse_date (warehouse_id, received_at),
  CONSTRAINT fk_receipts_order FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders (id),
  CONSTRAINT fk_receipts_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id),
  CONSTRAINT fk_receipts_received_by FOREIGN KEY (received_by) REFERENCES employees (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE receipt_items (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  receipt_id BIGINT UNSIGNED NOT NULL,
  purchase_order_item_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  accepted_qty DECIMAL(14,3) NOT NULL DEFAULT 0,
  damaged_qty DECIMAL(14,3) NOT NULL DEFAULT 0,
  notes VARCHAR(255),
  UNIQUE KEY uq_receipt_items_line (receipt_id, purchase_order_item_id),
  KEY ix_receipt_items_order_item (purchase_order_item_id),
  CONSTRAINT fk_receipt_items_receipt FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE,
  CONSTRAINT fk_receipt_items_order_item FOREIGN KEY (purchase_order_item_id) REFERENCES purchase_order_items (id),
  CONSTRAINT fk_receipt_items_product FOREIGN KEY (product_id) REFERENCES products (id),
  CONSTRAINT ck_receipt_items_qty CHECK (accepted_qty >= 0 AND damaged_qty >= 0 AND accepted_qty + damaged_qty > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 05 Inventory
-- available = usable_physical - reserved. Damaged stock is kept apart and never sold.
-- Updated only in the same transaction as a stock movement or reservation.
CREATE TABLE inventory_balances (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  product_id BIGINT UNSIGNED NOT NULL,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  usable_physical DECIMAL(14,3) NOT NULL DEFAULT 0,
  reserved DECIMAL(14,3) NOT NULL DEFAULT 0,
  damaged DECIMAL(14,3) NOT NULL DEFAULT 0,
  available DECIMAL(14,3) AS (usable_physical - reserved) STORED,
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_inventory_balances (product_id, warehouse_id),
  KEY ix_inventory_balances_warehouse (warehouse_id),
  CONSTRAINT fk_inventory_balances_product FOREIGN KEY (product_id) REFERENCES products (id),
  CONSTRAINT fk_inventory_balances_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id),
  CONSTRAINT ck_inventory_balances_usable CHECK (usable_physical >= 0),
  CONSTRAINT ck_inventory_balances_reserved CHECK (reserved >= 0 AND reserved <= usable_physical),
  CONSTRAINT ck_inventory_balances_damaged CHECK (damaged >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- Stock ledger, insert only. quantity is signed (+ in, - out); DAMAGED rows go to the damaged bucket.
-- Fix mistakes with a new ADJUSTMENT row. The unique key stops a line being posted twice.
CREATE TABLE stock_movements (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  product_id BIGINT UNSIGNED NOT NULL,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  movement_type VARCHAR(20) NOT NULL,
  quantity DECIMAL(14,3) NOT NULL,
  usable_after DECIMAL(14,3),
  source_type VARCHAR(20) NOT NULL,
  source_id BIGINT UNSIGNED,
  source_line_id BIGINT UNSIGNED,
  actor_id BIGINT UNSIGNED NOT NULL,
  note VARCHAR(255),
  occurred_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_stock_movements_source_line (source_type, source_line_id, movement_type),
  KEY ix_stock_movements_product_date (product_id, occurred_at),
  KEY ix_stock_movements_warehouse_date (warehouse_id, occurred_at),
  KEY ix_stock_movements_type_date (movement_type, occurred_at),
  CONSTRAINT fk_stock_movements_product FOREIGN KEY (product_id) REFERENCES products (id),
  CONSTRAINT fk_stock_movements_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id),
  CONSTRAINT fk_stock_movements_actor FOREIGN KEY (actor_id) REFERENCES employees (id),
  CONSTRAINT ck_stock_movements_type CHECK (movement_type IN ('OPENING','RECEIPT','DAMAGED','DISPATCH','ADJUSTMENT')),
  CONSTRAINT ck_stock_movements_source CHECK (source_type IN ('OPENING','RECEIPT','SHIPMENT','ADJUSTMENT')),
  CONSTRAINT ck_stock_movements_qty CHECK (quantity <> 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 06 Customers and sales
CREATE TABLE customers (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(20) NOT NULL,
  name VARCHAR(150) NOT NULL,
  contact_person VARCHAR(120),
  email VARCHAR(190),
  phone VARCHAR(40),
  status VARCHAR(10) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_customers_code (code),
  KEY ix_customers_status_name (status, name),
  CONSTRAINT ck_customers_status CHECK (status IN ('ACTIVE','INACTIVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE customer_addresses (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  customer_id BIGINT UNSIGNED NOT NULL,
  label VARCHAR(40) NOT NULL DEFAULT 'Main',
  line1 VARCHAR(200) NOT NULL,
  city VARCHAR(80) NOT NULL,
  country VARCHAR(60) NOT NULL,
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  KEY ix_customer_addresses_customer (customer_id),
  CONSTRAINT fk_customer_addresses_customer FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- RESERVED -> PREPARING -> IN_TRANSIT -> COMPLETED, or CANCELLED before dispatch.
-- The address is copied onto the order so editing the customer later doesn't change it.
CREATE TABLE sales_orders (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_number VARCHAR(30) NOT NULL,
  customer_id BIGINT UNSIGNED NOT NULL,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'RESERVED',
  currency CHAR(3) NOT NULL DEFAULT 'USD',
  subtotal DECIMAL(14,2) NOT NULL DEFAULT 0,
  discount DECIMAL(14,2) NOT NULL DEFAULT 0,
  total DECIMAL(14,2) NOT NULL DEFAULT 0,
  delivery_address_snapshot JSON NOT NULL,
  notes VARCHAR(500),
  created_by BIGINT UNSIGNED NOT NULL,
  cancelled_by BIGINT UNSIGNED,
  cancelled_at DATETIME(3),
  cancel_reason VARCHAR(500),
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_sales_orders_number (order_number),
  KEY ix_sales_orders_status_created (status, created_at),
  KEY ix_sales_orders_customer_created (customer_id, created_at),
  KEY ix_sales_orders_warehouse_status (warehouse_id, status),
  CONSTRAINT fk_sales_orders_customer FOREIGN KEY (customer_id) REFERENCES customers (id),
  CONSTRAINT fk_sales_orders_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id),
  CONSTRAINT fk_sales_orders_created_by FOREIGN KEY (created_by) REFERENCES employees (id),
  CONSTRAINT fk_sales_orders_cancelled_by FOREIGN KEY (cancelled_by) REFERENCES employees (id),
  CONSTRAINT ck_sales_orders_status CHECK (status IN ('RESERVED','PREPARING','IN_TRANSIT','COMPLETED','CANCELLED')),
  CONSTRAINT ck_sales_orders_amounts CHECK (subtotal >= 0 AND discount >= 0 AND discount <= subtotal
    AND total = subtotal - discount)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- unit_price is the price when the order was placed.
CREATE TABLE sales_order_items (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  sales_order_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  quantity DECIMAL(14,3) NOT NULL,
  unit_price DECIMAL(14,2) NOT NULL,
  line_total DECIMAL(14,2) AS (ROUND(quantity * unit_price, 2)) STORED,
  UNIQUE KEY uq_sales_order_items_product (sales_order_id, product_id),
  KEY ix_sales_order_items_product (product_id),
  CONSTRAINT fk_sales_order_items_order FOREIGN KEY (sales_order_id) REFERENCES sales_orders (id) ON DELETE CASCADE,
  CONSTRAINT fk_sales_order_items_product FOREIGN KEY (product_id) REFERENCES products (id),
  CONSTRAINT ck_sales_order_items_qty CHECK (quantity > 0),
  CONSTRAINT ck_sales_order_items_price CHECK (unit_price >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- One per order line. ACTIVE -> CONSUMED on dispatch, or RELEASED on cancel.
CREATE TABLE stock_reservations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  sales_order_item_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  quantity DECIMAL(14,3) NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  closed_at DATETIME(3),
  UNIQUE KEY uq_stock_reservations_line (sales_order_item_id),
  KEY ix_stock_reservations_balance (product_id, warehouse_id, status),
  CONSTRAINT fk_stock_reservations_item FOREIGN KEY (sales_order_item_id) REFERENCES sales_order_items (id) ON DELETE CASCADE,
  CONSTRAINT fk_stock_reservations_product FOREIGN KEY (product_id) REFERENCES products (id),
  CONSTRAINT fk_stock_reservations_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id),
  CONSTRAINT ck_stock_reservations_qty CHECK (quantity > 0),
  CONSTRAINT ck_stock_reservations_status CHECK (status IN ('ACTIVE','CONSUMED','RELEASED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- One shipment per order, created together with the order.
-- PENDING_PREPARATION -> PREPARING -> IN_TRANSIT -> DELIVERED, or CANCELLED.
CREATE TABLE shipments (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  shipment_number VARCHAR(30) NOT NULL,
  sales_order_id BIGINT UNSIGNED NOT NULL,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'PENDING_PREPARATION',
  carrier VARCHAR(80),
  prepared_by BIGINT UNSIGNED,
  prepared_at DATETIME(3),
  dispatched_by BIGINT UNSIGNED,
  dispatched_at DATETIME(3),
  delivered_at DATETIME(3),
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  version INT UNSIGNED NOT NULL DEFAULT 0,
  UNIQUE KEY uq_shipments_number (shipment_number),
  UNIQUE KEY uq_shipments_order (sales_order_id),
  KEY ix_shipments_warehouse_status (warehouse_id, status),
  CONSTRAINT fk_shipments_order FOREIGN KEY (sales_order_id) REFERENCES sales_orders (id),
  CONSTRAINT fk_shipments_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id),
  CONSTRAINT fk_shipments_prepared_by FOREIGN KEY (prepared_by) REFERENCES employees (id),
  CONSTRAINT fk_shipments_dispatched_by FOREIGN KEY (dispatched_by) REFERENCES employees (id),
  CONSTRAINT ck_shipments_status CHECK (status IN ('PENDING_PREPARATION','PREPARING','IN_TRANSIT','DELIVERED','CANCELLED')),
  CONSTRAINT ck_shipments_dates CHECK ((dispatched_at IS NULL OR status IN ('IN_TRANSIT','DELIVERED'))
    AND (delivered_at IS NULL OR status = 'DELIVERED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 07 Audit
-- Insert only, written in the same transaction as the change. details never holds passwords or tokens.
CREATE TABLE audit_events (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  actor_id BIGINT UNSIGNED,
  action VARCHAR(60) NOT NULL,
  entity_type VARCHAR(40) NOT NULL,
  entity_id BIGINT UNSIGNED,
  reference VARCHAR(40),
  warehouse_id BIGINT UNSIGNED,
  details JSON,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY ix_audit_events_created (created_at),
  KEY ix_audit_events_actor (actor_id, created_at),
  KEY ix_audit_events_entity (entity_type, entity_id),
  KEY ix_audit_events_action (action, created_at),
  CONSTRAINT fk_audit_events_actor FOREIGN KEY (actor_id) REFERENCES employees (id),
  CONSTRAINT fk_audit_events_warehouse FOREIGN KEY (warehouse_id) REFERENCES warehouses (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 08 Views for lists, dashboard and reports

-- Ordered but not yet received, on approved orders.
CREATE VIEW v_incoming_stock AS
SELECT po.warehouse_id, i.product_id,
       SUM(i.quantity - i.received_qty - i.damaged_qty) AS incoming
FROM purchase_orders po
JOIN purchase_order_items i ON i.purchase_order_id = po.id
WHERE po.status IN ('AWAITING_CONFIRMATION','CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED')
GROUP BY po.warehouse_id, i.product_id;

-- Inventory list (S13), same fields as InventoryRow in the API contract.
CREATE VIEW v_inventory_status AS
SELECT b.id AS balance_id, b.product_id, p.sku, p.name AS product_name, c.name AS category_name,
       u.code AS unit_code, b.warehouse_id, w.code AS warehouse_code, w.name AS warehouse_name,
       b.usable_physical, b.reserved, b.available, b.damaged,
       COALESCE(i.incoming, 0) AS incoming, p.low_stock_threshold,
       CASE WHEN b.available <= 0 THEN 'OUT_OF_STOCK'
            WHEN b.available <= p.low_stock_threshold THEN 'LOW_STOCK'
            ELSE 'IN_STOCK' END AS stock_status,
       ROUND(b.usable_physical * p.sale_price, 2) AS stock_value,
       b.updated_at
FROM inventory_balances b
JOIN products p ON p.id = b.product_id
JOIN categories c ON c.id = p.category_id
JOIN units u ON u.id = p.unit_id
JOIN warehouses w ON w.id = b.warehouse_id
LEFT JOIN v_incoming_stock i ON i.product_id = b.product_id AND i.warehouse_id = b.warehouse_id;

-- Dashboard cards (S02) for all warehouses. Scoped roles filter by warehouse in the service.
CREATE VIEW v_dashboard_kpis AS
SELECT
  (SELECT COUNT(*) FROM products WHERE status = 'ACTIVE') AS active_products,
  (SELECT COUNT(*) FROM warehouses WHERE status = 'ACTIVE') AS active_warehouses,
  (SELECT COUNT(*) FROM v_inventory_status WHERE stock_status = 'LOW_STOCK') AS low_stock_items,
  (SELECT COUNT(*) FROM v_inventory_status WHERE stock_status = 'OUT_OF_STOCK') AS out_of_stock_items,
  (SELECT COUNT(*) FROM purchase_orders WHERE status = 'PENDING_APPROVAL') AS pending_approvals,
  (SELECT COUNT(*) FROM purchase_orders
    WHERE status IN ('AWAITING_CONFIRMATION','CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED')) AS open_purchase_orders,
  (SELECT COUNT(*) FROM purchase_orders
    WHERE status IN ('CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED') AND expected_arrival < UTC_DATE()) AS overdue_deliveries,
  (SELECT COUNT(*) FROM sales_orders WHERE status IN ('RESERVED','PREPARING')) AS open_sales_orders,
  (SELECT COUNT(*) FROM shipments WHERE status = 'IN_TRANSIT') AS shipments_in_transit,
  (SELECT COALESCE(SUM(stock_value), 0) FROM v_inventory_status) AS stock_value_usd;

-- Orders count as sales once dispatched.
CREATE VIEW v_sales_monthly AS
SELECT DATE_FORMAT(created_at, '%Y-%m') AS period, warehouse_id, COUNT(*) AS orders, SUM(total) AS revenue
FROM sales_orders
WHERE status IN ('IN_TRANSIT','COMPLETED')
GROUP BY DATE_FORMAT(created_at, '%Y-%m'), warehouse_id;

-- In USD, using the rate saved on each order.
CREATE VIEW v_purchases_monthly AS
SELECT DATE_FORMAT(created_at, '%Y-%m') AS period, warehouse_id, COUNT(*) AS orders,
       SUM(COALESCE(total_usd, total)) AS spend_usd
FROM purchase_orders
WHERE status IN ('AWAITING_CONFIRMATION','CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED','RECEIVED')
GROUP BY DATE_FORMAT(created_at, '%Y-%m'), warehouse_id;

CREATE VIEW v_top_products AS
SELECT i.product_id, p.sku, p.name AS product_name, SUM(i.quantity) AS sold_qty, SUM(i.line_total) AS revenue
FROM sales_order_items i
JOIN sales_orders so ON so.id = i.sales_order_id
JOIN products p ON p.id = i.product_id
WHERE so.status IN ('IN_TRANSIT','COMPLETED')
GROUP BY i.product_id, p.sku, p.name;

CREATE VIEW v_overdue_purchase_orders AS
SELECT po.id, po.order_number, po.supplier_id, s.name AS supplier_name, po.warehouse_id, po.status,
       po.expected_arrival, DATEDIFF(UTC_DATE(), po.expected_arrival) AS days_late
FROM purchase_orders po
JOIN suppliers s ON s.id = po.supplier_id
WHERE po.status IN ('CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED') AND po.expected_arrival < UTC_DATE();
