-- OPTIONAL local demo data. Run once after seed; no credentials or orders.
USE scwms;
SET NAMES utf8mb4;
START TRANSACTION;
INSERT INTO categories (name) VALUES ('Electronics'),('Office Supplies'),('Accessories');
INSERT INTO products (sku,name,category_id,unit_id,selling_price) VALUES
 ('PRD-001','Laptop',(SELECT id FROM categories WHERE name='Electronics'),(SELECT id FROM units WHERE symbol='pcs'),650.00),
 ('PRD-002','Monitor',(SELECT id FROM categories WHERE name='Electronics'),(SELECT id FROM units WHERE symbol='pcs'),150.00),
 ('PRD-003','Keyboard',(SELECT id FROM categories WHERE name='Accessories'),(SELECT id FROM units WHERE symbol='pcs'),30.00),
 ('PRD-004','Mouse',(SELECT id FROM categories WHERE name='Accessories'),(SELECT id FROM units WHERE symbol='pcs'),15.00),
 ('PRD-005','Notebook',(SELECT id FROM categories WHERE name='Office Supplies'),(SELECT id FROM units WHERE symbol='pcs'),5.00);
INSERT INTO suppliers (code,name,email,phone) VALUES
 ('SUP-001','Global Electronics','supplier1@example.com','000-1001'),
 ('SUP-002','Office Solutions','supplier2@example.com','000-1002'),
 ('SUP-003','Tech Supplies','supplier3@example.com','000-1003');
INSERT INTO warehouses (code,name,address) VALUES ('WH-001','Main Warehouse','Main Street'),('WH-002','Secondary Warehouse','Industrial Area');
INSERT INTO customers (code,name,email,phone,address) VALUES
 ('CUS-001','Alpha Company','customer1@example.com','000-2001','Main Street'),
 ('CUS-002','Beta Company','customer2@example.com','000-2002','City Center'),
 ('CUS-003','Gamma Store','customer3@example.com','000-2003','Market Street');
INSERT INTO inventory_balances (warehouse_id,product_id,on_hand_quantity,safety_stock)
 SELECT w.id,p.id,0,10 FROM warehouses w CROSS JOIN products p;
COMMIT;
