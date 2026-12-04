-- Read-only. Qualified names also work in phpMyAdmin's information_schema context.
SELECT VERSION() AS mysql_version;
SELECT COUNT(*) AS table_count FROM information_schema.tables WHERE table_schema='scwms' AND table_type='BASE TABLE';
SELECT COUNT(*) AS column_count FROM information_schema.columns WHERE table_schema='scwms';
SELECT COUNT(*) AS role_count FROM scwms.roles;
SELECT COUNT(*) AS permission_count FROM scwms.permissions;
SELECT COUNT(*) AS unit_count FROM scwms.units;
SELECT COUNT(*) AS user_count FROM scwms.users;
SELECT r.code,COUNT(rp.permission_id) AS permission_count FROM scwms.roles r LEFT JOIN scwms.role_permissions rp ON rp.role_id=r.id GROUP BY r.id,r.code ORDER BY r.code;
-- Expect no rows from each consistency query below.
SELECT b.id,b.on_hand_quantity,COALESCE(SUM(m.quantity_delta),0) AS ledger_quantity
 FROM scwms.inventory_balances b LEFT JOIN scwms.inventory_movements m ON m.balance_id=b.id
 GROUP BY b.id,b.on_hand_quantity HAVING b.on_hand_quantity<>ledger_quantity;
SELECT p.id FROM scwms.purchase_orders p WHERE p.status='RECEIVED' AND
 (NOT EXISTS (SELECT 1 FROM scwms.purchase_order_items i WHERE i.purchase_order_id=p.id)
 OR EXISTS (SELECT 1 FROM scwms.purchase_order_items i WHERE i.purchase_order_id=p.id AND NOT EXISTS
 (SELECT 1 FROM scwms.inventory_movements m JOIN scwms.inventory_balances b ON b.id=m.balance_id WHERE m.purchase_order_id=p.id AND b.warehouse_id=p.warehouse_id AND b.product_id=i.product_id AND m.quantity_delta=i.quantity)));
SELECT s.id FROM scwms.sales_orders s LEFT JOIN scwms.shipments sh ON sh.sales_order_id=s.id
 WHERE (s.status IN ('DISPATCHED','DELIVERED') AND (sh.id IS NULL OR (s.status='DELIVERED' AND sh.delivered_at IS NULL) OR (s.status='DISPATCHED' AND sh.delivered_at IS NOT NULL)))
 OR (s.status IN ('DRAFT','CANCELLED') AND sh.id IS NOT NULL);
SELECT s.id FROM scwms.sales_orders s WHERE s.status IN ('DISPATCHED','DELIVERED') AND
 (NOT EXISTS (SELECT 1 FROM scwms.sales_order_items i WHERE i.sales_order_id=s.id)
 OR EXISTS (SELECT 1 FROM scwms.sales_order_items i WHERE i.sales_order_id=s.id AND NOT EXISTS
 (SELECT 1 FROM scwms.inventory_movements m JOIN scwms.inventory_balances b ON b.id=m.balance_id WHERE m.sales_order_id=s.id AND b.warehouse_id=s.warehouse_id AND b.product_id=i.product_id AND m.quantity_delta=-i.quantity)));
-- Detect extra movements, wrong source state, or warehouse/product/quantity mismatch.
SELECT m.id FROM scwms.inventory_movements m JOIN scwms.inventory_balances b ON b.id=m.balance_id
 WHERE (m.movement_type='PURCHASE_RECEIPT' AND NOT EXISTS (SELECT 1 FROM scwms.purchase_orders p JOIN scwms.purchase_order_items i ON i.purchase_order_id=p.id WHERE p.id=m.purchase_order_id AND p.status='RECEIVED' AND p.warehouse_id=b.warehouse_id AND i.product_id=b.product_id AND i.quantity=m.quantity_delta))
 OR (m.movement_type='SALE_DISPATCH' AND NOT EXISTS (SELECT 1 FROM scwms.sales_orders s JOIN scwms.sales_order_items i ON i.sales_order_id=s.id WHERE s.id=m.sales_order_id AND s.status IN ('DISPATCHED','DELIVERED') AND s.warehouse_id=b.warehouse_id AND i.product_id=b.product_id AND -i.quantity=m.quantity_delta));
