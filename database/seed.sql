-- SCWMS | reference data every environment needs (units and categories).
-- Loaded after schema.sql. Demo users and orders are in demo-data.sql.

SET NAMES utf8mb4;

INSERT INTO units (id, code, name, allows_decimal) VALUES
  (1, 'PCS', 'Piece',     FALSE),
  (2, 'BOX', 'Box',       FALSE),
  (3, 'KG',  'Kilogram',  TRUE),
  (4, 'L',   'Litre',     TRUE),
  (5, 'M',   'Metre',     TRUE),
  (6, 'PK',  'Pack',      FALSE);

INSERT INTO categories (id, name, description) VALUES
  (1, 'Electronics',       'Devices, cables and accessories'),
  (2, 'Office Supplies',   'Paper, stationery and office consumables'),
  (3, 'Cleaning',          'Cleaning and hygiene products'),
  (4, 'Food & Beverages',  'Packaged food and drinks'),
  (5, 'Hardware',          'Tools and building materials'),
  (6, 'Medical Supplies',  'First aid and medical consumables');
