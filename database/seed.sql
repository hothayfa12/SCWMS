-- SCWMS | reference data every environment needs (units and categories).
-- Loaded after schema.sql. Demo users and orders are in demo-data.sql.
-- quantity_scale: decimals allowed in a quantity (0 = whole units only).

SET NAMES utf8mb4;

INSERT INTO units (id, code, name, quantity_scale, allows_decimal) VALUES
  (1, 'PCS', 'Piece',     0, FALSE),
  (2, 'BOX', 'Box',       0, FALSE),
  (3, 'KG',  'Kilogram',  3, TRUE),
  (4, 'L',   'Litre',     3, TRUE),
  (5, 'M',   'Metre',     3, TRUE),
  (6, 'PK',  'Pack',      0, FALSE);

INSERT INTO categories (id, code, name, description) VALUES
  (1, 'ELC', 'Electronics',       'Devices, cables and accessories'),
  (2, 'OFF', 'Office Supplies',   'Paper, stationery and office consumables'),
  (3, 'CLN', 'Cleaning',          'Cleaning and hygiene products'),
  (4, 'FOD', 'Food & Beverages',  'Packaged food and drinks'),
  (5, 'HRD', 'Hardware',          'Tools and building materials'),
  (6, 'MED', 'Medical Supplies',  'First aid and medical consumables');
