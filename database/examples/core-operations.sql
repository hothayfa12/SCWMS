-- SCWMS | core stock operations in plain SQL.
-- Each block is what one @Transactional service method does. Lock order is always
-- the order row first, then inventory_balances rows sorted by product_id.

-- A. Reserve stock for a sales order line
-- START TRANSACTION;
-- SELECT usable_physical, reserved, available FROM inventory_balances
--  WHERE product_id = :product AND warehouse_id = :warehouse FOR UPDATE;
-- -- available < :qty -> 409 INSUFFICIENT_STOCK
-- INSERT INTO sales_order_items (sales_order_id, product_id, quantity, unit_price) VALUES (:so, :product, :qty, :price);
-- INSERT INTO stock_reservations (sales_order_item_id, product_id, warehouse_id, quantity)
--   VALUES (LAST_INSERT_ID(), :product, :warehouse, :qty);
-- UPDATE inventory_balances SET reserved = reserved + :qty, version = version + 1
--  WHERE product_id = :product AND warehouse_id = :warehouse;
-- COMMIT;

-- B. Dispatch a sales order (runnable; picks the first PREPARING order and rolls back)
-- usable_physical and reserved both drop, one DISPATCH movement per line,
-- reservations become CONSUMED. Dispatching the same line twice hits the unique key.
START TRANSACTION;

SELECT id, warehouse_id INTO @so, @wh
  FROM sales_orders WHERE status = 'PREPARING' ORDER BY id LIMIT 1 FOR UPDATE;
SELECT employee_id INTO @actor FROM employee_warehouses WHERE warehouse_id = @wh LIMIT 1;

SELECT b.product_id, b.usable_physical, b.reserved
  FROM inventory_balances b
  JOIN sales_order_items i ON i.product_id = b.product_id AND b.warehouse_id = @wh
 WHERE i.sales_order_id = @so
 ORDER BY b.product_id
 FOR UPDATE;

UPDATE shipments SET status = 'IN_TRANSIT', dispatched_by = @actor, dispatched_at = UTC_TIMESTAMP(3)
 WHERE sales_order_id = @so;
SELECT id INTO @shipment FROM shipments WHERE sales_order_id = @so;

UPDATE inventory_balances b
  JOIN sales_order_items i ON i.product_id = b.product_id AND b.warehouse_id = @wh
   SET b.usable_physical = b.usable_physical - i.quantity,
       b.reserved = b.reserved - i.quantity,
       b.version = b.version + 1
 WHERE i.sales_order_id = @so;

INSERT INTO stock_movements (product_id, warehouse_id, movement_type, quantity, usable_after,
                             source_type, source_id, source_line_id, actor_id, note)
SELECT i.product_id, @wh, 'DISPATCH', -i.quantity, b.usable_physical,
       'SHIPMENT', @shipment, i.id, @actor, so.order_number
  FROM sales_order_items i
  JOIN sales_orders so ON so.id = i.sales_order_id
  JOIN inventory_balances b ON b.product_id = i.product_id AND b.warehouse_id = @wh
 WHERE i.sales_order_id = @so;

UPDATE stock_reservations r JOIN sales_order_items i ON i.id = r.sales_order_item_id
   SET r.status = 'CONSUMED', r.closed_at = UTC_TIMESTAMP(3)
 WHERE i.sales_order_id = @so AND r.status = 'ACTIVE';

UPDATE sales_orders SET status = 'IN_TRANSIT', version = version + 1 WHERE id = @so;

INSERT INTO audit_events (actor_id, action, entity_type, entity_id, reference, warehouse_id)
SELECT @actor, 'SHIPMENT_DISPATCHED', 'SalesOrder', id, order_number, @wh FROM sales_orders WHERE id = @so;

SELECT order_number, status FROM sales_orders WHERE id = @so;
ROLLBACK;

-- C. Cancel a sales order before dispatch (releases each ACTIVE reservation once)
-- START TRANSACTION;
-- SELECT status FROM sales_orders WHERE id = :so FOR UPDATE;   -- RESERVED or PREPARING only
-- UPDATE inventory_balances b
--   JOIN stock_reservations r ON r.product_id = b.product_id AND r.warehouse_id = b.warehouse_id
--   JOIN sales_order_items i ON i.id = r.sales_order_item_id
--    SET b.reserved = b.reserved - r.quantity, b.version = b.version + 1
--  WHERE i.sales_order_id = :so AND r.status = 'ACTIVE';
-- UPDATE stock_reservations r JOIN sales_order_items i ON i.id = r.sales_order_item_id
--    SET r.status = 'RELEASED', r.closed_at = UTC_TIMESTAMP(3)
--  WHERE i.sales_order_id = :so AND r.status = 'ACTIVE';
-- UPDATE shipments SET status = 'CANCELLED' WHERE sales_order_id = :so;
-- UPDATE sales_orders SET status = 'CANCELLED', cancelled_by = :actor,
--        cancelled_at = UTC_TIMESTAMP(3), cancel_reason = :reason WHERE id = :so;
-- COMMIT;

-- D. Receive a purchase order (accepted -> usable_physical, damaged -> damaged)
-- START TRANSACTION;
-- SELECT status FROM purchase_orders WHERE id = :po FOR UPDATE;   -- IN_TRANSIT or PARTIALLY_RECEIVED
-- INSERT INTO receipts (...); INSERT INTO receipt_items (...);
-- INSERT INTO inventory_balances (product_id, warehouse_id) VALUES (:product, :warehouse)
--   ON DUPLICATE KEY UPDATE id = id;                               -- first receipt of a product here
-- UPDATE inventory_balances SET usable_physical = usable_physical + :accepted,
--        damaged = damaged + :damaged, version = version + 1
--  WHERE product_id = :product AND warehouse_id = :warehouse;
-- INSERT INTO stock_movements (... 'RECEIPT', +:accepted ...), (... 'DAMAGED', +:damaged ...);
-- UPDATE purchase_order_items SET received_qty = received_qty + :accepted, damaged_qty = damaged_qty + :damaged ...;
-- UPDATE purchase_orders SET status = 'RECEIVED', received_at = UTC_TIMESTAMP(3) WHERE id = :po;
-- COMMIT;
