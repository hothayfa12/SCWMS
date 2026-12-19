-- SCWMS | core stock operations in plain SQL, the same steps the backend services take.
-- Each block is one @Transactional method. The backend locks the warehouse row first, then the
-- order, then the balance rows. Every stock change is one stock_movements row with its deltas
-- and an event_key, so posting the same change twice hits uq_stock_movements_event_key.

-- A. Reserve stock for a sales order line (SalesService.create)
-- START TRANSACTION;
-- SELECT id FROM warehouses WHERE id = :warehouse FOR UPDATE;
-- SELECT id, usable_physical, reserved, available FROM inventory_balances
--  WHERE product_id = :product AND warehouse_id = :warehouse FOR UPDATE;
-- -- available < :qty -> 409 INSUFFICIENT_STOCK
-- INSERT INTO sales_order_items (sales_order_id, product_id, quantity, unit_price) VALUES (:so, :product, :qty, :price);
-- SET @item = LAST_INSERT_ID();
-- INSERT INTO stock_reservations (sales_order_item_id, product_id, warehouse_id, quantity)
--   VALUES (@item, :product, :warehouse, :qty);
-- UPDATE inventory_balances SET reserved = reserved + :qty, version = version + 1 WHERE id = :balance;
-- INSERT INTO stock_movements (balance_id, product_id, warehouse_id, movement_type, quantity, usable_delta,
--        reserved_delta, damaged_delta, usable_after, source_type, source_id, event_key, actor_id)
--   VALUES (:balance, :product, :warehouse, 'RESERVE', :qty, 0, :qty, 0, :usable, 'SALES_ORDER', :so,
--           CONCAT('reserve:', @item), :actor);
-- COMMIT;

-- B. Dispatch a sales order (runnable; picks the first PREPARING order and rolls back)
-- usable_physical and reserved both drop, one SALE_DISPATCH movement per line,
-- reservations become CONSUMED. Dispatching the same line twice hits the event_key.
START TRANSACTION;

SELECT id, warehouse_id INTO @so, @wh
  FROM sales_orders WHERE status = 'PREPARING' ORDER BY id LIMIT 1;
SELECT id FROM warehouses WHERE id = @wh FOR UPDATE;
SELECT id FROM sales_orders WHERE id = @so FOR UPDATE;
SELECT employee_id INTO @actor FROM employee_warehouses WHERE warehouse_id = @wh ORDER BY employee_id LIMIT 1;

SELECT b.id, b.product_id, b.usable_physical, b.reserved
  FROM inventory_balances b
  JOIN sales_order_items i ON i.product_id = b.product_id AND b.warehouse_id = @wh
 WHERE i.sales_order_id = @so
 ORDER BY b.product_id
 FOR UPDATE;

UPDATE inventory_balances b
  JOIN sales_order_items i ON i.product_id = b.product_id AND b.warehouse_id = @wh
  JOIN stock_reservations r ON r.sales_order_item_id = i.id AND r.status = 'ACTIVE'
   SET b.usable_physical = b.usable_physical - r.quantity,
       b.reserved = b.reserved - r.quantity,
       b.version = b.version + 1
 WHERE i.sales_order_id = @so;

INSERT INTO stock_movements (balance_id, product_id, warehouse_id, movement_type, quantity, usable_delta,
                             reserved_delta, damaged_delta, usable_after, source_type, source_id,
                             event_key, actor_id, note)
SELECT b.id, i.product_id, @wh, 'SALE_DISPATCH', -r.quantity, -r.quantity, -r.quantity, 0, b.usable_physical,
       'SALES_ORDER', @so, CONCAT('dispatch:', i.id), @actor, so.order_number
  FROM sales_order_items i
  JOIN sales_orders so ON so.id = i.sales_order_id
  JOIN stock_reservations r ON r.sales_order_item_id = i.id AND r.status = 'ACTIVE'
  JOIN inventory_balances b ON b.product_id = i.product_id AND b.warehouse_id = @wh
 WHERE i.sales_order_id = @so;

UPDATE stock_reservations r JOIN sales_order_items i ON i.id = r.sales_order_item_id
   SET r.status = 'CONSUMED', r.closed_at = UTC_TIMESTAMP(3)
 WHERE i.sales_order_id = @so AND r.status = 'ACTIVE';

UPDATE shipments SET status = 'IN_TRANSIT', dispatched_by = @actor, dispatched_at = UTC_TIMESTAMP(3),
       version = version + 1
 WHERE sales_order_id = @so;
UPDATE sales_orders SET status = 'IN_TRANSIT', version = version + 1 WHERE id = @so;

INSERT INTO audit_events (actor_id, action, entity_type, entity_id, reference, warehouse_id, details)
SELECT @actor, 'DISPATCH', 'SALES_ORDER', id, order_number, @wh, NULL FROM sales_orders WHERE id = @so;

SELECT order_number, status FROM sales_orders WHERE id = @so;
ROLLBACK;

-- C. Cancel a sales order before dispatch (SalesService.cancel; one RELEASE row per line)
-- START TRANSACTION;
-- SELECT status FROM sales_orders WHERE id = :so FOR UPDATE;   -- RESERVED or PREPARING only
-- UPDATE inventory_balances b
--   JOIN stock_reservations r ON r.product_id = b.product_id AND r.warehouse_id = b.warehouse_id
--   JOIN sales_order_items i ON i.id = r.sales_order_item_id
--    SET b.reserved = b.reserved - r.quantity, b.version = b.version + 1
--  WHERE i.sales_order_id = :so AND r.status = 'ACTIVE';
-- INSERT INTO stock_movements (..., 'RELEASE', -qty, usable_delta 0, reserved_delta -qty, ...,
--        event_key CONCAT('release:', item id));
-- UPDATE stock_reservations ... SET status = 'RELEASED', closed_at = UTC_TIMESTAMP(3) ...;
-- UPDATE shipments SET status = 'CANCELLED' WHERE sales_order_id = :so;
-- UPDATE sales_orders SET status = 'CANCELLED', cancel_reason = :reason WHERE id = :so;
-- COMMIT;

-- D. Receive a purchase order (PurchaseService.receive; accepted -> usable, damaged -> damaged)
-- START TRANSACTION;
-- SELECT status FROM purchase_orders WHERE id = :po FOR UPDATE;   -- CONFIRMED, IN_TRANSIT or PARTIALLY_RECEIVED
-- INSERT INTO receipts (...); INSERT INTO receipt_items (...);
-- INSERT INTO inventory_balances (product_id, warehouse_id) VALUES (:product, :warehouse)
--   ON DUPLICATE KEY UPDATE id = id;                               -- first receipt of a product here
-- UPDATE inventory_balances SET usable_physical = usable_physical + :accepted,
--        damaged = damaged + :damaged, version = version + 1 WHERE id = :balance;
-- INSERT INTO stock_movements (..., 'PURCHASE_RECEIPT', usable_delta :accepted, damaged_delta :damaged,
--        source_type 'RECEIPT', source_id :receipt, event_key CONCAT('receipt:', :receipt, ':', :po_item));
-- UPDATE purchase_order_items SET received_qty = received_qty + :accepted, damaged_qty = damaged_qty + :damaged ...;
-- UPDATE purchase_orders SET status = 'RECEIVED' (or 'PARTIALLY_RECEIVED') WHERE id = :po;
-- COMMIT;
