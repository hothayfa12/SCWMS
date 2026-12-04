# SCWMS Database

The current baseline replaces the former extended schema. Both MySQL and MongoDB keep the database name `scwms`. MySQL 8.4 uses 18 tables and 103 columns; MongoDB 8.0 retains all three original collections and indexes.

## Files

- `schema.sql`: empty MySQL baseline (no DROP statements).
- `seed.sql`: four roles, 28 permissions, five units; no accounts or passwords.
- `verify.sql`: read-only baseline and stock/order consistency checks.
- `demo-data.sql`: optional local sample catalog, suppliers, customers, warehouses and zero stock; run once, never on production.
- `mongo-init.js`: original collection/index setup, unchanged.
- `ERD.svg`, `ERD.dot`, `DATA_DICTIONARY.md`: current relational model.
- `updates/`: reviewed future SQL changes, applied manually.

## Setup

Keep MYSQL_DATABASE and MONGO_DATABASE set to `scwms` in the local `.env`. Run `docker compose up -d` from the repository root. The existing Compose mounts run schema and seed in order, and Mongo initialization separately, on new volumes only. On existing local MySQL instances, the former baseline must be replaced once: back up needed data, stop the backend, drop and recreate only `scwms` as an administrator, and import schema followed by seed. Do not delete Mongo volumes. Existing Mongo business documents, if any, must not be reused against newly generated MySQL IDs: back up and reconcile or clear them explicitly before using the new baseline. Never perform this reset on production.

In phpMyAdmin, select `scwms`, import `schema.sql`, then `seed.sql`, then `verify.sql`. Expected baseline: 18 tables, 103 columns, 4 roles, 28 permissions, 5 units, 0 users. Permission counts: ADMIN 21, PROCUREMENT 15, SALES 14, WAREHOUSE 13. All consistency queries should return no rows. The first administrator is created via a secure application bootstrap with PasswordEncoder; never commit passwords.

## Business rules

- Four fixed roles with permissions seeded in SQL. One role per employee; users may be assigned multiple warehouses. Admin oversight is global; enforce permission and resource scope in Spring Boot. Scope reports as well. Protect the last active administrator. Use deactivation for referenced master data. CSV import validates duplicate SKU, category, unit and price.
- All stored prices use USD. A separate exchange-rate service can convert amounts for display only; never silently change stored prices. Use BigDecimal for prices and quantities. Validate unit quantity scale. Order totals are derived from line quantities and prices, with a documented two-decimal monetary rounding policy. Store UTC timestamps.
- Purchase: DRAFT → PENDING_APPROVAL → APPROVED → RECEIVED; rejection/cancellation only when allowed. No self-approval. Freeze approved lines. Full receipt of usable goods only; if delivery is incomplete or damaged, do not post a full receipt. No returns, partial receiving, payment tracking, or transfers in this baseline.
- Send the approved purchase order from a dedicated project mailbox through Gmail API (or an agreed equivalent provider); simple subject and body with order number, products, quantities and prices suffice. Store the sent message in MongoDB. No automatic inbound sync, reply parsing, mandatory PDF or separate dispatch table. Email state is independent of stock. Only send approved, eligible orders. Claim the send in a short DB transaction (UNKNOWN denotes an in-progress or uncertain send), call the provider outside it, then record the message and final state. Never blindly retry UNKNOWN: reconcile with provider to avoid duplicate emails. FAILED means a confirmed failure. Keep OAuth credentials/tokens outside the repository and Mongo documents. The actual mailbox and provider integration are not created by these scripts.
- Inventory: one balance per warehouse/product, no reservation or damaged stock. New balances start at zero; incoming can be derived from approved unreceived orders. Low stock is computed from safety_stock. Every receipt and dispatch writes a matching movement in the same transaction. No direct balance edits.
- Sales: DRAFT → DISPATCHED → DELIVERED, or CANCELLED before dispatch. One warehouse and shipment per order. Snapshot the customer's delivery address and line prices. Validate availability at dispatch even if checked at order creation. Dispatch creates shipment and deducts stock; delivery changes status only. No reservations, returns or partial shipments.
- For receiving/dispatching, lock the order and balances in a consistent order inside @Transactional. Handle concurrent creation of missing balances with the unique key, reject insufficient stock, verify allowed state, prevent duplicate postings, and roll back the whole operation on failure. Do not assume FK/CHECK alone enforce cross-table rules. Inventory movements are append-only.
- Dashboard and reports are computed queries. MongoDB stores preferences and outgoing mail. Notifications collection is retained for optional future use; no notification engine is required by this baseline.

## MongoDB (unchanged infrastructure)

Use Java Long / BSON int64 for IDs referring to MySQL records. Keep the existing indexes and collection names. `purchase_order_messages` stores `_id`, `purchaseOrderId`, `supplierId`, `provider`, `providerMessageId`, `threadId` (if supplied), `direction` (OUTBOUND for current implementation), `from`, `to` (array), `subject`, `bodyText`, `messageAt`, `syncedAt`. Unique provider + providerMessageId prevents duplicate storage. `notifications` retains userId/eventKey and read/date indexes, even if unused. `user_preferences` stores unique userId, theme, pageSize, updatedAt; emailNotifications remains optional and should not be exposed unless implemented. No shared transaction or FK between databases.

## Checks and deployment

Test login and 403 by role, out-of-scope warehouse access, duplicate SKU, full receipt twice, insufficient/concurrent dispatch, delivery without second deduction, ledger reconciliation, email send success/failure/uncertain outcome, unique Mongo message IDs and preferences. Keep `.env`, OAuth secrets and backups outside Git. No Flyway. The original Compose and application configuration need no change if the existing names and mount paths are retained. SQL is statically reviewed, not executed against live MySQL or MongoDB in this package-generation environment.
