-- SCWMS update 001: move a database built with the first scripts (22 tables) to the
-- schema the backend expects (24 tables, see SCWMS_Database_Integration_Requirements.md).
--
-- The old database is not changed. The data is copied into a new database that was created
-- with the current schema.sql, so the old one stays as the backup:
--
--   CREATE DATABASE scwms_v2 CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
--   mysql ... scwms_v2 < database/schema.sql
--   mysql ... scwms_v2 < database/updates/001_backend_integration.sql
--   mysql ... scwms_v2 < database/verify.sql          -- every count must be 0
--
-- Then point the backend at scwms_v2 (MYSQL_URL). This script reads from the database named
-- scwms; change that name below if yours is different. Don't run seed.sql or demo-data.sql on
-- scwms_v2: the rows come from the old database. On TiDB, run
-- SET GLOBAL tidb_enable_check_constraint = ON first, as for the first load.
--
-- What changes on the way:
--   * Roles PROCUREMENT/WAREHOUSE/SALES become PO/WO/SO. Every account must change its password
--     at the next sign-in.
--   * units.quantity_scale is 3 where allows_decimal was true, otherwise 0.
--   * Purchase orders in EUR or ILS are converted to USD with the rate saved on each order
--     (exchange_rate_to_usd, 1 USD = x). Each line keeps its original price and currency in
--     offer_unit_price/offer_currency and the rate used in exchange_rate; the header totals are
--     the sum of the converted lines. Amounts are not relabelled. An order with no saved rate
--     stops the script (unit_price would be NULL) so it can be reviewed by hand.
--   * Sales discounts and totals are kept as they were. Contact snapshots stay empty, because
--     the old orders didn't record them.
--   * Stock ledger: old rows keep their id and type, get event_key legacy:<id>, their balance_id,
--     and their deltas (OPENING/RECEIPT/ADJUSTMENT -> usable, DAMAGED -> damaged,
--     DISPATCH -> usable and reserved). Dispatch rows now point at the sales order
--     (source_type SALES_ORDER) instead of the shipment. The reserved side of each dispatch is
--     the quantity of the line's CONSUMED reservation.
--   * Reservations were tracked in stock_reservations and not in the ledger. One RESERVE row per
--     reservation (at its created_at) and one RELEASE row per released reservation (at its
--     closed_at) are added from those rows, so the ledger adds up to the balances. Nothing is
--     added that stock_reservations doesn't already record.
--   * The email outbox (purchase_email_dispatches) and idempotency_records start empty.

SET NAMES utf8mb4;

INSERT INTO warehouses (id, code, name, city, address, latitude, longitude, status, created_at, updated_at, version)
SELECT id, code, name, city, address, latitude, longitude, status, created_at, updated_at, version
FROM scwms.warehouses;

INSERT INTO employees (id, full_name, email, password_hash, role, status, phone, job_title,
                       must_change_password, last_password_changed_at, last_login_at, created_at, updated_at, version)
SELECT id, full_name, email, password_hash,
       CASE role WHEN 'PROCUREMENT' THEN 'PO' WHEN 'WAREHOUSE' THEN 'WO' WHEN 'SALES' THEN 'SO' ELSE role END,
       status, phone, job_title, TRUE, created_at, last_login_at, created_at, updated_at, version
FROM scwms.employees;

INSERT INTO employee_warehouses (employee_id, warehouse_id, assigned_by, assigned_at)
SELECT employee_id, warehouse_id, assigned_by, assigned_at
FROM scwms.employee_warehouses ORDER BY employee_id, warehouse_id;

INSERT INTO categories (id, code, name, description, created_at)
SELECT id,
       CASE name WHEN 'Electronics' THEN 'ELC' WHEN 'Office Supplies' THEN 'OFF' WHEN 'Cleaning' THEN 'CLN'
                 WHEN 'Food & Beverages' THEN 'FOD' WHEN 'Hardware' THEN 'HRD' WHEN 'Medical Supplies' THEN 'MED' END,
       name, description, created_at
FROM scwms.categories;

INSERT INTO units (id, code, name, quantity_scale, allows_decimal)
SELECT id, code, name, IF(allows_decimal, 3, 0), allows_decimal
FROM scwms.units;

-- Product prices were already in USD; any other currency stops here (ck_products_currency).
INSERT INTO products (id, sku, name, description, category_id, unit_id, sale_price, currency, low_stock_threshold,
                      status, created_by, created_at, updated_at, version)
SELECT id, sku, name, description, category_id, unit_id, sale_price, currency, low_stock_threshold,
       status, created_by, created_at, updated_at, version
FROM scwms.products;

INSERT INTO suppliers (id, code, name, contact_person, email, phone, address, country, default_currency, notes,
                       status, created_at, updated_at, version)
SELECT id, code, name, contact_person, email, phone, address, country, default_currency, notes,
       status, created_at, updated_at, version
FROM scwms.suppliers;

INSERT INTO supplier_products (id, supplier_id, product_id, unit_price, currency, lead_time_days, min_order_qty,
                               is_preferred, updated_at)
SELECT id, supplier_id, product_id, unit_price, currency, lead_time_days, min_order_qty, is_preferred, updated_at
FROM scwms.supplier_products;

INSERT INTO customers (id, code, name, contact_person, email, phone, notes, status, created_at, updated_at, version)
SELECT id, code, name, contact_person, email, phone, NULL, status, created_at, updated_at, version
FROM scwms.customers;

INSERT INTO customer_addresses (id, customer_id, label, line1, city, country, is_default)
SELECT id, customer_id, label, line1, city, country, is_default
FROM scwms.customer_addresses;

-- Purchase orders: header first with zero totals, then the converted lines, then the totals.
INSERT INTO purchase_orders (id, order_number, supplier_id, warehouse_id, order_date, status, currency,
                             subtotal, total, exchange_rate_to_usd, exchange_rate_at, total_usd, expected_arrival,
                             supplier_reference, payment_status, email_send_status, email_sent_at, notes, created_by,
                             submitted_at, approved_by, approved_at, rejection_reason, supplier_confirmed_at,
                             received_at, cancelled_at, created_at, updated_at, version)
SELECT id, order_number, supplier_id, warehouse_id, DATE(created_at), status, 'USD',
       0, 0, exchange_rate_to_usd, exchange_rate_at, 0, expected_arrival,
       NULL, payment_status, email_send_status, email_sent_at, notes, created_by,
       submitted_at, approved_by, approved_at, rejection_reason, supplier_confirmed_at,
       received_at, cancelled_at, created_at, updated_at, version
FROM scwms.purchase_orders;

INSERT INTO purchase_order_items (id, purchase_order_id, product_id, quantity, unit_price, received_qty, damaged_qty,
                                  offer_currency, offer_unit_price, exchange_rate, exchange_rate_at, exchange_rate_source)
SELECT i.id, i.purchase_order_id, i.product_id, i.quantity,
       CASE WHEN po.currency = 'USD' THEN i.unit_price
            ELSE ROUND(i.unit_price * ROUND(1.0000000000000 / po.exchange_rate_to_usd, 10), 4) END,
       i.received_qty, i.damaged_qty,
       IF(po.currency = 'USD', NULL, po.currency),
       IF(po.currency = 'USD', NULL, i.unit_price),
       IF(po.currency = 'USD', NULL, ROUND(1.0000000000000 / po.exchange_rate_to_usd, 10)),
       IF(po.currency = 'USD', NULL, po.exchange_rate_at),
       IF(po.currency = 'USD', NULL, 'ORDER_RATE_BEFORE_MIGRATION')
FROM scwms.purchase_order_items i
JOIN scwms.purchase_orders po ON po.id = i.purchase_order_id;

UPDATE purchase_orders po
JOIN (SELECT purchase_order_id, SUM(line_total) s FROM purchase_order_items GROUP BY purchase_order_id) l
  ON l.purchase_order_id = po.id
SET po.subtotal = l.s, po.total = l.s, po.total_usd = l.s;

INSERT INTO purchase_order_events (id, purchase_order_id, actor_id, event_type, from_status, to_status, reason, created_at)
SELECT id, purchase_order_id, actor_id, event_type, from_status, to_status, reason, created_at
FROM scwms.purchase_order_events;

INSERT INTO receipts (id, receipt_number, purchase_order_id, warehouse_id, received_by, received_at, notes)
SELECT id, receipt_number, purchase_order_id, warehouse_id, received_by, received_at, notes
FROM scwms.receipts;

INSERT INTO receipt_items (id, receipt_id, purchase_order_item_id, product_id, accepted_qty, damaged_qty, notes)
SELECT id, receipt_id, purchase_order_item_id, product_id, accepted_qty, damaged_qty, notes
FROM scwms.receipt_items;

INSERT INTO inventory_balances (id, product_id, warehouse_id, usable_physical, reserved, damaged, updated_at, version)
SELECT id, product_id, warehouse_id, usable_physical, reserved, damaged, updated_at, version
FROM scwms.inventory_balances;

INSERT INTO sales_orders (id, order_number, customer_id, warehouse_id, status, currency, subtotal, discount, total,
                          delivery_address_snapshot, contact_name_snapshot, contact_phone_snapshot, notes, created_by,
                          cancelled_by, cancelled_at, cancel_reason, created_at, updated_at, version)
SELECT id, order_number, customer_id, warehouse_id, status, currency, subtotal, discount, total,
       delivery_address_snapshot, NULL, NULL, notes, created_by,
       cancelled_by, cancelled_at, cancel_reason, created_at, updated_at, version
FROM scwms.sales_orders;

INSERT INTO sales_order_items (id, sales_order_id, product_id, quantity, unit_price)
SELECT id, sales_order_id, product_id, quantity, unit_price
FROM scwms.sales_order_items;

INSERT INTO stock_reservations (id, sales_order_item_id, product_id, warehouse_id, quantity, status, created_at, closed_at)
SELECT id, sales_order_item_id, product_id, warehouse_id, quantity, status, created_at, closed_at
FROM scwms.stock_reservations;

INSERT INTO shipments (id, shipment_number, sales_order_id, warehouse_id, status, carrier, prepared_by, prepared_at,
                       dispatched_by, dispatched_at, delivered_by, delivered_at, created_at, updated_at, version)
SELECT id, shipment_number, sales_order_id, warehouse_id, status, carrier, prepared_by, prepared_at,
       dispatched_by, dispatched_at, NULL, delivered_at, created_at, updated_at, version
FROM scwms.shipments;

-- Stock ledger: the old rows with their deltas.
INSERT INTO stock_movements (id, balance_id, product_id, warehouse_id, movement_type, quantity,
                             usable_delta, reserved_delta, damaged_delta, usable_after,
                             source_type, source_id, source_line_id, event_key, actor_id, note, occurred_at)
SELECT m.id, b.id, m.product_id, m.warehouse_id, m.movement_type, m.quantity,
       IF(m.movement_type = 'DAMAGED', 0, m.quantity),
       IF(m.movement_type = 'DISPATCH', -r.quantity, 0),
       IF(m.movement_type = 'DAMAGED', m.quantity, 0),
       m.usable_after,
       IF(m.source_type = 'SHIPMENT', 'SALES_ORDER', m.source_type),
       IF(m.source_type = 'SHIPMENT', s.sales_order_id, m.source_id),
       m.source_line_id, CONCAT('legacy:', m.id), m.actor_id, m.note, m.occurred_at
FROM scwms.stock_movements m
JOIN inventory_balances b ON b.product_id = m.product_id AND b.warehouse_id = m.warehouse_id
LEFT JOIN scwms.shipments s ON m.source_type = 'SHIPMENT' AND s.id = m.source_id
LEFT JOIN scwms.stock_reservations r ON m.movement_type = 'DISPATCH' AND r.sales_order_item_id = m.source_line_id
                                    AND r.status = 'CONSUMED'
ORDER BY m.id;

-- Reservations as ledger rows, taken from stock_reservations.
INSERT INTO stock_movements (balance_id, product_id, warehouse_id, movement_type, quantity,
                             usable_delta, reserved_delta, damaged_delta, usable_after,
                             source_type, source_id, source_line_id, event_key, actor_id, note, occurred_at)
SELECT b.id, r.product_id, r.warehouse_id, 'RESERVE', r.quantity, 0, r.quantity, 0, NULL,
       'SALES_ORDER', so.id, i.id, CONCAT('reserve:', i.id), so.created_by, so.order_number, r.created_at
FROM scwms.stock_reservations r
JOIN scwms.sales_order_items i ON i.id = r.sales_order_item_id
JOIN scwms.sales_orders so ON so.id = i.sales_order_id
JOIN inventory_balances b ON b.product_id = r.product_id AND b.warehouse_id = r.warehouse_id
ORDER BY r.created_at, r.id;

INSERT INTO stock_movements (balance_id, product_id, warehouse_id, movement_type, quantity,
                             usable_delta, reserved_delta, damaged_delta, usable_after,
                             source_type, source_id, source_line_id, event_key, actor_id, note, occurred_at)
SELECT b.id, r.product_id, r.warehouse_id, 'RELEASE', -r.quantity, 0, -r.quantity, 0, NULL,
       'SALES_ORDER', so.id, i.id, CONCAT('release:', i.id), COALESCE(so.cancelled_by, so.created_by),
       so.order_number, COALESCE(r.closed_at, so.cancelled_at, so.updated_at)
FROM scwms.stock_reservations r
JOIN scwms.sales_order_items i ON i.id = r.sales_order_item_id
JOIN scwms.sales_orders so ON so.id = i.sales_order_id
JOIN inventory_balances b ON b.product_id = r.product_id AND b.warehouse_id = r.warehouse_id
WHERE r.status = 'RELEASED'
ORDER BY r.closed_at, r.id;

INSERT INTO audit_events (id, actor_id, action, entity_type, entity_id, reference, warehouse_id, details, created_at)
SELECT id, actor_id, action, entity_type, entity_id, reference, warehouse_id, details, created_at
FROM scwms.audit_events;

-- Row counts next to the old database, for a quick look before switching the backend over.
SELECT 'employees' AS table_name, (SELECT COUNT(*) FROM scwms.employees) AS old_rows, (SELECT COUNT(*) FROM employees) AS new_rows
UNION ALL SELECT 'purchase_orders', (SELECT COUNT(*) FROM scwms.purchase_orders), (SELECT COUNT(*) FROM purchase_orders)
UNION ALL SELECT 'purchase_order_items', (SELECT COUNT(*) FROM scwms.purchase_order_items), (SELECT COUNT(*) FROM purchase_order_items)
UNION ALL SELECT 'sales_orders', (SELECT COUNT(*) FROM scwms.sales_orders), (SELECT COUNT(*) FROM sales_orders)
UNION ALL SELECT 'inventory_balances', (SELECT COUNT(*) FROM scwms.inventory_balances), (SELECT COUNT(*) FROM inventory_balances)
UNION ALL SELECT 'stock_movements', (SELECT COUNT(*) FROM scwms.stock_movements), (SELECT COUNT(*) FROM stock_movements)
UNION ALL SELECT 'audit_events', (SELECT COUNT(*) FROM scwms.audit_events), (SELECT COUNT(*) FROM audit_events);
