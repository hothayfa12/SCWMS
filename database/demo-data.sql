-- OPTIONAL local demo data only; execute once AFTER seed.sql. No user, stock or transactions.
USE scwms;
SET NAMES utf8mb4;
START TRANSACTION;
INSERT INTO categories (name,description) VALUES ('Office Supplies','Demo category'),('Cleaning Supplies','Demo category');
INSERT INTO warehouses (code,name,address) VALUES ('WH-DEMO-01','Demo Main Warehouse','Demo address 1'),('WH-DEMO-02','Demo Secondary Warehouse','Demo address 2');
INSERT INTO suppliers (code,name,email,address) VALUES ('SUP-DEMO-01','Demo Supplier','supplier@example.invalid','Demo address');
INSERT INTO customers (code,name,email) VALUES ('CUS-DEMO-01','Demo Customer','customer@example.invalid');
INSERT INTO products (sku,name,category_id,unit_id,selling_price,selling_currency)
SELECT 'DEMO-PEN-01','Demo Pen',c.id,u.id,2.5000,'USD' FROM categories c CROSS JOIN units u WHERE c.name='Office Supplies' AND u.symbol='pcs';
INSERT INTO supplier_products (supplier_id,product_id,unit_price,currency,lead_time_days,minimum_order_quantity)
SELECT s.id,p.id,1.0000,'USD',5,10 FROM suppliers s CROSS JOIN products p WHERE s.code='SUP-DEMO-01' AND p.sku='DEMO-PEN-01';
INSERT INTO inventory_balances (warehouse_id,product_id,safety_stock)
SELECT w.id,p.id,10 FROM warehouses w CROSS JOIN products p WHERE w.code IN ('WH-DEMO-01','WH-DEMO-02') AND p.sku='DEMO-PEN-01';
COMMIT;
