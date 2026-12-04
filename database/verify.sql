-- =====================================================
-- SCWMS v1.0
-- Database Verification Script
-- MySQL 8.4 LTS
-- Read-only checks
-- =====================================================

USE scwms;

-- 01. Database information
SELECT
    VERSION() AS mysql_version,
    DATABASE() AS database_name;

-- 02. Total tables
SELECT COUNT(*) AS table_count
FROM information_schema.tables
WHERE table_schema = 'scwms'
  AND table_type = 'BASE TABLE';

-- 03. Table engines and collations
SELECT
    table_name,
    engine,
    table_collation
FROM information_schema.tables
WHERE table_schema = 'scwms'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- 04. Permissions assigned to each role
SELECT
    r.code,
    COUNT(rp.permission_id) AS permission_count
FROM scwms.roles r
         LEFT JOIN scwms.role_permissions rp
                   ON rp.role_id = r.id
GROUP BY r.id, r.code
ORDER BY r.code;

-- 05. Total permissions
SELECT COUNT(*) AS permission_count
FROM scwms.permissions;

-- 06. Total measurement units
SELECT COUNT(*) AS seeded_units
FROM scwms.units;

-- 07. Total users
SELECT COUNT(*) AS user_count
FROM scwms.users;

-- 08. Check invalid inventory balances
SELECT COUNT(*) AS invalid_balances
FROM scwms.inventory_balances
WHERE on_hand_quantity < 0
   OR reserved_quantity < 0
   OR reserved_quantity > on_hand_quantity
   OR damaged_quantity < 0;

-- 09. Verify active stock reservations
SELECT
    b.id,
    b.reserved_quantity,
    COALESCE(
            SUM(
                    CASE
                        WHEN sr.status = 'ACTIVE'
                            THEN sr.quantity
                        ELSE 0
                        END
            ), 0
    ) AS active_reservation_total
FROM scwms.inventory_balances b
         LEFT JOIN scwms.stock_reservations sr
                   ON sr.balance_id = b.id
GROUP BY b.id, b.reserved_quantity
HAVING b.reserved_quantity <> active_reservation_total;

-- 10. Verify inventory movement ledger
SELECT
    b.id,
    b.on_hand_quantity,
    b.reserved_quantity,
    b.damaged_quantity,
    COALESCE(SUM(m.on_hand_delta), 0) AS ledger_usable,
    COALESCE(SUM(m.reserved_delta), 0) AS ledger_reserved,
    COALESCE(SUM(m.damaged_delta), 0) AS ledger_damaged
FROM scwms.inventory_balances b
         LEFT JOIN scwms.inventory_movements m
                   ON m.balance_id = b.id
GROUP BY
    b.id,
    b.on_hand_quantity,
    b.reserved_quantity,
    b.damaged_quantity
HAVING b.on_hand_quantity <> ledger_usable
    OR b.reserved_quantity <> ledger_reserved
    OR b.damaged_quantity <> ledger_damaged;