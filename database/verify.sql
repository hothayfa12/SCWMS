-- SCWMS consistency checks. Each row is a check and its problem count; all must be 0.
--   mysql scwms < database/verify.sql
-- Works on a fresh install and on a database updated with updates/001_backend_integration.sql.

SELECT 'usable_physical equals the sum of usable_delta' AS check_name, COUNT(*) AS problems
FROM inventory_balances b
LEFT JOIN (SELECT balance_id, SUM(usable_delta) u FROM stock_movements GROUP BY balance_id) m ON m.balance_id = b.id
WHERE b.usable_physical <> COALESCE(m.u, 0)
UNION ALL
SELECT 'reserved equals the sum of reserved_delta', COUNT(*)
FROM inventory_balances b
LEFT JOIN (SELECT balance_id, SUM(reserved_delta) r FROM stock_movements GROUP BY balance_id) m ON m.balance_id = b.id
WHERE b.reserved <> COALESCE(m.r, 0)
UNION ALL
SELECT 'damaged equals the sum of damaged_delta', COUNT(*)
FROM inventory_balances b
LEFT JOIN (SELECT balance_id, SUM(damaged_delta) d FROM stock_movements GROUP BY balance_id) m ON m.balance_id = b.id
WHERE b.damaged <> COALESCE(m.d, 0)
UNION ALL
SELECT 'reserved equals ACTIVE reservations', COUNT(*)
FROM inventory_balances b
LEFT JOIN (SELECT product_id, warehouse_id, SUM(quantity) q FROM stock_reservations
           WHERE status = 'ACTIVE' GROUP BY product_id, warehouse_id) r
       ON r.product_id = b.product_id AND r.warehouse_id = b.warehouse_id
WHERE b.reserved <> COALESCE(r.q, 0)
UNION ALL
SELECT 'movement points at the balance of its product and warehouse', COUNT(*)
FROM stock_movements m
JOIN inventory_balances b ON b.id = m.balance_id
WHERE b.product_id <> m.product_id OR b.warehouse_id <> m.warehouse_id
UNION ALL
SELECT 'movement quantity is its first non-zero delta', COUNT(*)
FROM stock_movements
WHERE quantity <> CASE WHEN usable_delta <> 0 THEN usable_delta
                       WHEN reserved_delta <> 0 THEN reserved_delta ELSE damaged_delta END
UNION ALL
SELECT 'purchase order totals equal its lines', COUNT(*)
FROM purchase_orders po
LEFT JOIN (SELECT purchase_order_id, SUM(line_total) s FROM purchase_order_items GROUP BY purchase_order_id) l
       ON l.purchase_order_id = po.id
WHERE po.subtotal <> COALESCE(l.s, 0) OR po.total <> po.subtotal OR po.total_usd <> po.total
UNION ALL
SELECT 'offer price times rate gives the USD price', COUNT(*)
FROM purchase_order_items
WHERE exchange_rate IS NOT NULL AND ABS(ROUND(offer_unit_price * exchange_rate, 4) - unit_price) > 0.0001
UNION ALL
SELECT 'purchase order received qty equals its receipts', COUNT(*)
FROM purchase_order_items poi
LEFT JOIN (SELECT purchase_order_item_id, SUM(accepted_qty) a, SUM(damaged_qty) d
           FROM receipt_items GROUP BY purchase_order_item_id) g
       ON g.purchase_order_item_id = poi.id
WHERE poi.received_qty <> COALESCE(g.a, 0) OR poi.damaged_qty <> COALESCE(g.d, 0)
UNION ALL
SELECT 'RECEIVED purchase orders fully received', COUNT(*)
FROM purchase_orders po
JOIN purchase_order_items poi ON poi.purchase_order_id = po.id
WHERE po.status = 'RECEIVED' AND poi.received_qty + poi.damaged_qty <> poi.quantity
UNION ALL
SELECT 'stock arrived only for received purchase orders', COUNT(*)
FROM receipts r
JOIN purchase_orders po ON po.id = r.purchase_order_id
WHERE po.status NOT IN ('PARTIALLY_RECEIVED', 'RECEIVED')
UNION ALL
SELECT 'receipt movements equal receipt lines', COUNT(*)
FROM receipts r
JOIN (SELECT receipt_id, SUM(accepted_qty) a, SUM(damaged_qty) d FROM receipt_items GROUP BY receipt_id) i
     ON i.receipt_id = r.id
LEFT JOIN (SELECT source_id, SUM(usable_delta) u, SUM(damaged_delta) d FROM stock_movements
           WHERE source_type = 'RECEIPT' GROUP BY source_id) m ON m.source_id = r.id
WHERE COALESCE(m.u, 0) <> i.a OR COALESCE(m.d, 0) <> i.d
UNION ALL
SELECT 'approved orders have an APPROVED event by an admin who did not create them', COUNT(*)
FROM purchase_orders po
WHERE po.status IN ('AWAITING_CONFIRMATION','CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED','RECEIVED')
  AND NOT EXISTS (SELECT 1 FROM purchase_order_events e JOIN employees a ON a.id = e.actor_id
                  WHERE e.purchase_order_id = po.id AND e.event_type = 'APPROVED'
                    AND a.role = 'ADMIN' AND e.actor_id <> po.created_by)
UNION ALL
SELECT 'no self-approval or self-rejection', COUNT(*)
FROM purchase_order_events e
JOIN purchase_orders po ON po.id = e.purchase_order_id
WHERE e.event_type IN ('APPROVED','REJECTED') AND e.actor_id = po.created_by
UNION ALL
SELECT 'sales order subtotal equals its lines', COUNT(*)
FROM sales_orders so
LEFT JOIN (SELECT sales_order_id, SUM(line_total) s FROM sales_order_items GROUP BY sales_order_id) l
       ON l.sales_order_id = so.id
WHERE so.subtotal <> COALESCE(l.s, 0)
UNION ALL
SELECT 'every sales line has one reservation', COUNT(*)
FROM sales_order_items soi
LEFT JOIN stock_reservations r ON r.sales_order_item_id = soi.id
WHERE r.id IS NULL OR r.quantity <> soi.quantity
UNION ALL
SELECT 'reservation state matches order state', COUNT(*)
FROM stock_reservations r
JOIN sales_order_items soi ON soi.id = r.sales_order_item_id
JOIN sales_orders so ON so.id = soi.sales_order_id
WHERE (so.status IN ('RESERVED','PREPARING') AND r.status <> 'ACTIVE')
   OR (so.status = 'CANCELLED' AND r.status <> 'RELEASED')
   OR (so.status IN ('IN_TRANSIT','COMPLETED') AND r.status <> 'CONSUMED')
UNION ALL
SELECT 'dispatched lines have exactly one dispatch movement', COUNT(*)
FROM (SELECT soi.id
      FROM sales_order_items soi
      JOIN sales_orders so ON so.id = soi.sales_order_id
      LEFT JOIN (SELECT source_line_id AS line_id, event_key, usable_delta FROM stock_movements
                 WHERE source_type = 'SALES_ORDER' AND movement_type IN ('SALE_DISPATCH','DISPATCH')) m
             ON m.event_key = CONCAT('dispatch:', soi.id) OR m.line_id = soi.id
      WHERE so.status IN ('IN_TRANSIT','COMPLETED')
      GROUP BY soi.id, soi.quantity
      HAVING COUNT(m.event_key) <> 1 OR SUM(m.usable_delta) <> -soi.quantity) x
UNION ALL
SELECT 'no stock left orders that were not dispatched', COUNT(*)
FROM stock_movements m
JOIN sales_orders so ON so.id = m.source_id
WHERE m.source_type = 'SALES_ORDER' AND m.movement_type IN ('SALE_DISPATCH','DISPATCH')
  AND so.status NOT IN ('IN_TRANSIT','COMPLETED')
UNION ALL
SELECT 'every order has a shipment in the matching state', COUNT(*)
FROM sales_orders so
LEFT JOIN shipments s ON s.sales_order_id = so.id
WHERE s.id IS NULL
   OR s.status <> CASE so.status WHEN 'RESERVED' THEN 'PENDING_PREPARATION' WHEN 'COMPLETED' THEN 'DELIVERED'
                                 ELSE so.status END
UNION ALL
SELECT 'warehouse staff have a warehouse scope', COUNT(*)
FROM employees e
LEFT JOIN employee_warehouses ew ON ew.employee_id = e.id
WHERE e.role = 'WO' AND e.status = 'ACTIVE' AND ew.warehouse_id IS NULL
UNION ALL
SELECT 'quantities fit the unit scale', COUNT(*)
FROM stock_movements m
JOIN products p ON p.id = m.product_id
JOIN units u ON u.id = p.unit_id
WHERE ROUND(m.quantity, u.quantity_scale) <> m.quantity;
