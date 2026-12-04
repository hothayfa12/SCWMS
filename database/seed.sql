-- Initial reference data only. No default user or passwords. Execute once after schema.sql.
USE scwms;
SET NAMES utf8mb4;
SET time_zone = '+00:00';
START TRANSACTION;
INSERT INTO roles (code,name,description) VALUES
 ('ADMIN','Administrator','System administration, approval and oversight'),
 ('PROCUREMENT','Procurement Officer','Catalog, suppliers, purchasing and correspondence'),
 ('WAREHOUSE','Warehouse Officer','Assigned warehouses and physical stock operations'),
 ('SALES','Sales Officer','Customers, sales orders and delivery follow-up');

INSERT INTO permissions (code,description) VALUES
 ('DASHBOARD_READ','View scoped dashboard'),
 ('CATEGORY_READ','View categories'),('CATEGORY_MANAGE','Manage categories'),
 ('UNIT_READ','View units'),('UNIT_MANAGE','Manage units'),
 ('PRODUCT_READ','View products'),('PRODUCT_MANAGE','Manage products'),('PRODUCT_IMPORT','Import products in bulk'),
 ('SUPPLIER_READ','View suppliers and offers'),('SUPPLIER_MANAGE','Manage suppliers and offers'),
 ('PURCHASE_READ','View purchase orders'),('PURCHASE_MANAGE','Create and edit purchase orders'),('PURCHASE_APPROVE','Approve or reject purchase orders'),('PURCHASE_CORRESPONDENCE','Review correspondence and record confirmations'),('PURCHASE_PAYMENT','Record administrative payment status'),('PURCHASE_RETURN_REQUEST','Request purchase returns'),('PURCHASE_RETURN_DISPATCH','Dispatch purchase returns'),
 ('WAREHOUSE_READ','View scoped warehouses'),('WAREHOUSE_MANAGE','Manage warehouse master records'),('WAREHOUSE_ASSIGN','Assign users to warehouses'),('RECEIPT_POST','Post physical receipts'),
 ('INVENTORY_READ','View scoped inventory and movements'),('INVENTORY_POLICY_MANAGE','Manage stock safety levels'),('TRANSFER_REQUEST','Request stock transfers'),('TRANSFER_APPROVE','Approve or reject transfers'),('TRANSFER_DISPATCH','Dispatch transfers'),('TRANSFER_RECEIVE','Receive transfers'),('STOCKTAKE_MANAGE','Count and submit stocktakes'),('ADJUSTMENT_REQUEST','Request stock adjustments'),('ADJUSTMENT_APPROVE','Approve and post stock adjustments'),('REPLENISHMENT_READ','View replenishment suggestions'),('REPLENISHMENT_REVIEW','Review and convert replenishment suggestions'),
 ('CUSTOMER_READ','View customers'),('CUSTOMER_MANAGE','Manage customers and addresses'),('SALE_READ','View sales orders'),('SALE_MANAGE','Create and edit sales orders'),('SALE_RESERVE','Reserve sale stock'),('SALE_CANCEL','Cancel an order before dispatch'),('SHIPMENT_READ','View shipments'),('SHIPMENT_PREPARE','Prepare shipments'),('SHIPMENT_DISPATCH','Dispatch shipments'),('SHIPMENT_DELIVER','Confirm delivery'),('SALE_RETURN_REQUEST','Request customer returns'),('SALE_RETURN_RECEIVE','Inspect and receive customer returns'),
 ('REPORT_INVENTORY','View inventory reports'),('REPORT_PURCHASE','View purchasing reports'),('REPORT_SALES','View sales reports'),('REPORT_EXPORT','Export allowed reports'),
 ('USER_MANAGE','Manage employee accounts'),('ROLE_PERMISSION_MANAGE','Manage role permission assignments'),('AUDIT_READ','View audit trail'),
 ('ACCOUNT_MANAGE','Manage own profile and password'),('PREFERENCE_MANAGE','Manage own preferences'),('NOTIFICATION_READ','View and acknowledge own notifications');

-- Administrator has oversight, master-data, administration and approval permissions by default.
-- Resource-level warehouse checks and no-self-approval remain mandatory in Spring Boot.
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id,p.id FROM roles r CROSS JOIN permissions p
WHERE r.code='ADMIN' AND p.code IN (
 'DASHBOARD_READ','CATEGORY_READ','CATEGORY_MANAGE','UNIT_READ','UNIT_MANAGE','PRODUCT_READ','PRODUCT_MANAGE','PRODUCT_IMPORT',
 'SUPPLIER_READ','SUPPLIER_MANAGE','PURCHASE_READ','PURCHASE_APPROVE','WAREHOUSE_READ','WAREHOUSE_MANAGE','WAREHOUSE_ASSIGN',
 'INVENTORY_READ','INVENTORY_POLICY_MANAGE','TRANSFER_APPROVE','ADJUSTMENT_APPROVE','REPLENISHMENT_READ','CUSTOMER_READ','SALE_READ','SHIPMENT_READ',
 'REPORT_INVENTORY','REPORT_PURCHASE','REPORT_SALES','REPORT_EXPORT','USER_MANAGE','ROLE_PERMISSION_MANAGE','AUDIT_READ','ACCOUNT_MANAGE','PREFERENCE_MANAGE','NOTIFICATION_READ');

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id,p.id FROM roles r CROSS JOIN permissions p
WHERE r.code='PROCUREMENT' AND p.code IN (
 'DASHBOARD_READ','CATEGORY_READ','CATEGORY_MANAGE','UNIT_READ','UNIT_MANAGE','PRODUCT_READ','PRODUCT_MANAGE','PRODUCT_IMPORT',
 'SUPPLIER_READ','SUPPLIER_MANAGE','PURCHASE_READ','PURCHASE_MANAGE','PURCHASE_CORRESPONDENCE','PURCHASE_PAYMENT','PURCHASE_RETURN_REQUEST',
 'WAREHOUSE_READ','INVENTORY_READ','REPLENISHMENT_READ','REPLENISHMENT_REVIEW','REPORT_PURCHASE','REPORT_EXPORT','ACCOUNT_MANAGE','PREFERENCE_MANAGE','NOTIFICATION_READ');

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id,p.id FROM roles r CROSS JOIN permissions p
WHERE r.code='WAREHOUSE' AND p.code IN (
 'DASHBOARD_READ','CATEGORY_READ','UNIT_READ','PRODUCT_READ','PURCHASE_READ','WAREHOUSE_READ','RECEIPT_POST','PURCHASE_RETURN_REQUEST','PURCHASE_RETURN_DISPATCH',
 'INVENTORY_READ','TRANSFER_REQUEST','TRANSFER_DISPATCH','TRANSFER_RECEIVE','STOCKTAKE_MANAGE','ADJUSTMENT_REQUEST','REPLENISHMENT_READ',
 'SALE_READ','SHIPMENT_READ','SHIPMENT_PREPARE','SHIPMENT_DISPATCH','SALE_RETURN_RECEIVE','REPORT_INVENTORY','REPORT_EXPORT','ACCOUNT_MANAGE','PREFERENCE_MANAGE','NOTIFICATION_READ');

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id,p.id FROM roles r CROSS JOIN permissions p
WHERE r.code='SALES' AND p.code IN (
 'DASHBOARD_READ','CATEGORY_READ','UNIT_READ','PRODUCT_READ','WAREHOUSE_READ','INVENTORY_READ','CUSTOMER_READ','CUSTOMER_MANAGE',
 'SALE_READ','SALE_MANAGE','SALE_RESERVE','SALE_CANCEL','SHIPMENT_READ','SHIPMENT_DELIVER','SALE_RETURN_REQUEST','REPORT_SALES','REPORT_EXPORT',
 'ACCOUNT_MANAGE','PREFERENCE_MANAGE','NOTIFICATION_READ');

INSERT INTO units (name,symbol,quantity_scale) VALUES
 ('Piece','pcs',0),('Box','box',0),('Kilogram','kg',3),('Liter','L',3),('Meter','m',3);
COMMIT;
