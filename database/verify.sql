-- SCWMS consistency checks. Each row is a check and its problem count; all must be 0.
--   mysql scwms < database/verify.sql

SELECT 'usable_physical equals usable stock movements' AS check_name, COUNT(*) AS problems
FROM inventory_balances b
LEFT JOIN (SELECT product_id, warehouse_id, SUM(quantity) q FROM stock_movements
           WHERE movement_type <> 'DAMAGED' GROUP BY product_id, warehouse_id) m
       ON m.product_id = b.product_id AND m.warehouse_id = b.warehouse_id
WHERE b.usable_physical <> COALESCE(m.q, 0)
UNION ALL
SELECT 'damaged equals DAMAGED movements', COUNT(*)
FROM inventory_balances b
LEFT JOIN (SELECT product_id, warehouse_id, SUM(quantity) q FROM stock_movements
           WHERE movement_type = 'DAMAGED' GROUP BY product_id, warehouse_id) m
       ON m.product_id = b.product_id AND m.warehouse_id = b.warehouse_id
WHERE b.damaged <> COALESCE(m.q, 0)
UNION ALL
SELECT 'reserved equals ACTIVE reservations', COUNT(*)
FROM inventory_balances b
LEFT JOIN (SELECT product_id, warehouse_id, SUM(quantity) q FROM stock_reservations
           WHERE status = 'ACTIVE' GROUP BY product_id, warehouse_id) r
       ON r.product_id = b.product_id AND r.warehouse_id = b.warehouse_id
WHERE b.reserved <> COALESCE(r.q, 0)
UNION ALL
SELECT 'movement without a balance row', COUNT(*)
FROM (SELECT DISTINCT product_id, warehouse_id FROM stock_movements) m
LEFT JOIN inventory_balances b ON b.product_id = m.product_id AND b.warehouse_id = m.warehouse_id
WHERE b.id IS NULL
UNION ALL
SELECT 'purchase order subtotal equals its lines', COUNT(*)
FROM purchase_orders po
LEFT JOIN (SELECT purchase_order_id, SUM(line_total) s FROM purchase_order_items GROUP BY purchase_order_id) l
       ON l.purchase_order_id = po.id
WHERE po.subtotal <> COALESCE(l.s, 0)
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
SELECT 'no self-approval', COUNT(*)
FROM purchase_orders WHERE approved_by = created_by
UNION ALL
SELECT 'approved by an admin', COUNT(*)
FROM purchase_orders po
LEFT JOIN employees a ON a.id = po.approved_by
WHERE po.status IN ('AWAITING_CONFIRMATION','CONFIRMED','IN_TRANSIT','PARTIALLY_RECEIVED','RECEIVED')
  AND (a.id IS NULL OR a.role <> 'ADMIN')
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
SELECT 'dispatched lines have exactly one DISPATCH movement', COUNT(*)
FROM sales_order_items soi
JOIN sales_orders so ON so.id = soi.sales_order_id
LEFT JOIN stock_movements m ON m.source_type = 'SHIPMENT' AND m.source_line_id = soi.id
WHERE so.status IN ('IN_TRANSIT','COMPLETED')
  AND (m.id IS NULL OR m.quantity <> -soi.quantity)
UNION ALL
SELECT 'no stock left orders that were not dispatched', COUNT(*)
FROM stock_movements m
JOIN sales_order_items soi ON soi.id = m.source_line_id
JOIN sales_orders so ON so.id = soi.sales_order_id
WHERE m.source_type = 'SHIPMENT' AND so.status NOT IN ('IN_TRANSIT','COMPLETED')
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
WHERE e.role = 'WAREHOUSE' AND e.status = 'ACTIVE' AND ew.warehouse_id IS NULL;
