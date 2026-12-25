// SCWMS | MongoDB 8.0 | collections, validators, indexes and demo documents.
// Docker runs it once on an empty volume (01-scwms.js). Elsewhere:
//   mongosh "<connection string>" database/mongo-init.js
// Database: $MONGO_DATABASE or "scwms". SCWMS_SKIP_DEMO=true skips the demo documents.
// Safe to rerun: validators are updated with collMod and existing indexes are left alone.
// Nothing here takes part in stock or money changes; those stay in MySQL.
// MySQL ids are stored as int64 and checked by the services (no cross-database keys).

(function () {
'use strict';

const dbName = (typeof process !== 'undefined' && process.env && process.env.MONGO_DATABASE) || 'scwms';
const skipDemo = typeof process !== 'undefined' && process.env && process.env.SCWMS_SKIP_DEMO === 'true';
const target = db.getSiblingDB(dbName);

const ID = { bsonType: ['int', 'long'], minimum: 1 };
const DATE = { bsonType: 'date' };

// Older user_preferences documents may hold emailNotifications as a single boolean.
// Turn it into the object form (same value for each flag) before the validator is applied.
function migrateEmailNotifications() {
  if (target.getCollectionNames().indexOf('user_preferences') === -1) return;
  [true, false].forEach(function (flag) {
    target.getCollection('user_preferences').updateMany(
      { emailNotifications: flag },
      { $set: { emailNotifications: { purchaseApprovals: flag, lowStock: flag, deliveryDelays: flag } } });
  });
}
migrateEmailNotifications();

function ensureCollection(name, schema, extra) {
  const options = Object.assign({
    validator: { $jsonSchema: schema },
    validationLevel: 'moderate',
    validationAction: 'error'
  }, extra || {});
  const exists = target.getCollectionNames().indexOf(name) !== -1;
  if (exists) {
    target.runCommand({ collMod: name, validator: options.validator,
                        validationLevel: options.validationLevel,
                        validationAction: options.validationAction });
  } else {
    target.createCollection(name, options);
  }
  return target.getCollection(name);
}

// 01 user_preferences: one document per employee.
// The backend upserts employeeId, theme, pageSize and updatedAt. emailNotifications is all false
// on insert unless the user turns it on; each flag decides if that alert is e-mailed to them.
const userPreferences = ensureCollection('user_preferences', {
  bsonType: 'object',
  required: ['employeeId', 'theme', 'pageSize', 'emailNotifications', 'updatedAt'],
  additionalProperties: false,
  properties: {
    _id: { bsonType: 'objectId' },
    _class: { bsonType: 'string' },
    employeeId: ID,
    theme: { enum: ['LIGHT', 'DARK', 'SYSTEM'] },
    pageSize: { enum: [10, 20, 25, 50, 100] },
    language: { enum: ['en', 'ar'] },
    displayCurrency: { enum: ['USD', 'EUR', 'ILS'] },
    defaultWarehouseId: { bsonType: ['int', 'long', 'null'] },
    emailNotifications: {
      bsonType: 'object',
      additionalProperties: false,
      required: ['purchaseApprovals', 'lowStock', 'deliveryDelays'],
      properties: {
        purchaseApprovals: { bsonType: 'bool' },
        lowStock: { bsonType: 'bool' },
        deliveryDelays: { bsonType: 'bool' }
      }
    },
    dashboardWidgets: {
      bsonType: 'array', maxItems: 12, uniqueItems: true,
      items: { enum: ['KPI_CARDS', 'SALES_TREND', 'PURCHASES_TREND', 'TOP_PRODUCTS',
                      'LOW_STOCK', 'OVERDUE_DELIVERIES', 'RECENT_ACTIVITY', 'PENDING_APPROVALS'] }
    },
    savedFilters: {
      bsonType: 'array', maxItems: 20,
      items: {
        bsonType: 'object', required: ['screen', 'name', 'query'],
        properties: {
          screen: { bsonType: 'string', maxLength: 40 },
          name: { bsonType: 'string', maxLength: 60 },
          query: { bsonType: 'object' }
        }
      }
    },
    updatedAt: DATE
  }
});
userPreferences.createIndex({ employeeId: 1 }, { unique: true, name: 'uq_employee' });

// 02 notifications: employee e-mail alerts and their send status, removed after expiresAt
const notifications = ensureCollection('notifications', {
  bsonType: 'object',
  required: ['employeeId', 'type', 'title', 'eventKey', 'createdAt', 'expiresAt'],
  properties: {
    _id: { bsonType: 'objectId' },
    _class: { bsonType: 'string' },
    employeeId: ID,
    type: { enum: ['PO_APPROVAL_REQUIRED', 'PO_APPROVED', 'PO_REJECTED', 'LOW_STOCK',
                   'DELIVERY_OVERDUE', 'PO_RECEIVED', 'ORDER_READY_TO_DISPATCH',
                   'IMPORT_FINISHED', 'EMAIL_FAILED'] },
    title: { bsonType: 'string', minLength: 1, maxLength: 120 },
    message: { bsonType: 'string', maxLength: 500 },
    relatedEntityType: { enum: ['PurchaseOrder', 'SalesOrder', 'Product', 'ImportJob'] },
    relatedEntityId: { bsonType: ['int', 'long', 'string'] },
    reference: { bsonType: 'string', maxLength: 40 },
    eventKey: { bsonType: 'string', maxLength: 120 },
    readAt: { bsonType: ['date', 'null'] },
    createdAt: DATE,
    expiresAt: DATE
  }
});
notifications.createIndex({ employeeId: 1, readAt: 1, createdAt: -1 }, { name: 'ix_inbox' });
// eventKey stops the same alert being created twice
notifications.createIndex({ employeeId: 1, eventKey: 1 }, { unique: true, name: 'uq_employee_event' });
notifications.createIndex({ expiresAt: 1 }, { expireAfterSeconds: 0, name: 'ttl_expires' });

// 03 purchase_order_messages: supplier correspondence for each PO.
// The backend upserts each sent Gmail message by provider + providerMessageId.
// Order numbers: PO-2026-0012 (older data) or PO-2026-<16 hex digits> (backend).
const poMessages = ensureCollection('purchase_order_messages', {
  bsonType: 'object',
  required: ['purchaseOrderId', 'orderNumber', 'supplierId', 'direction', 'status', 'to', 'subject', 'messageAt'],
  properties: {
    _id: { bsonType: 'objectId' },
    _class: { bsonType: 'string' },
    purchaseOrderId: ID,
    orderNumber: { bsonType: 'string', pattern: '^PO-[0-9]{4}-[A-F0-9]{4,16}$' },
    supplierId: ID,
    direction: { enum: ['OUTBOUND', 'INBOUND'] },
    channel: { enum: ['EMAIL'] },
    provider: { bsonType: 'string', maxLength: 40 },
    providerMessageId: { bsonType: ['string', 'null'] },
    threadId: { bsonType: ['string', 'null'] },
    from: { bsonType: 'string' },
    to: { bsonType: 'array', minItems: 1, items: { bsonType: 'string' } },
    cc: { bsonType: 'array', items: { bsonType: 'string' } },
    subject: { bsonType: 'string', maxLength: 200 },
    bodyText: { bsonType: 'string' },
    attachments: {
      bsonType: 'array',
      items: {
        bsonType: 'object', required: ['fileName', 'contentType'],
        properties: {
          fileName: { bsonType: 'string' },
          contentType: { bsonType: 'string' },
          sizeBytes: { bsonType: ['int', 'long'] }
        }
      }
    },
    status: { enum: ['QUEUED', 'SENT', 'FAILED', 'RECEIVED'] },
    attempts: { bsonType: 'int', minimum: 0 },
    error: { bsonType: ['string', 'null'], maxLength: 500 },
    sentBy: { bsonType: ['int', 'long', 'null'] },
    sentAt: { bsonType: ['date', 'null'] },
    messageAt: DATE
  }
});
poMessages.createIndex({ purchaseOrderId: 1, messageAt: -1 }, { name: 'ix_order_date' });
poMessages.createIndex({ supplierId: 1, messageAt: -1 }, { name: 'ix_supplier_date' });
poMessages.createIndex({ provider: 1, threadId: 1 }, { name: 'ix_provider_thread' });
poMessages.createIndex({ status: 1, messageAt: 1 }, { name: 'ix_status_retry' });
poMessages.createIndex({ provider: 1, providerMessageId: 1 }, {
  unique: true, name: 'uq_provider_message',
  partialFilterExpression: { providerMessageId: { $type: 'string' } }
});

// 04 exchange_rate_snapshots: cached rates from the rates API
const rates = ensureCollection('exchange_rate_snapshots', {
  bsonType: 'object',
  required: ['base', 'rates', 'provider', 'fetchedAt'],
  properties: {
    _id: { bsonType: 'objectId' },
    _class: { bsonType: 'string' },
    base: { bsonType: 'string', pattern: '^[A-Z]{3}$' },
    rates: { bsonType: 'object' },
    provider: { bsonType: 'string' },
    providerUpdatedAt: { bsonType: ['date', 'null'] },
    fetchedAt: DATE
  }
});
rates.createIndex({ base: 1, fetchedAt: -1 }, { name: 'ix_latest' });
// Each PO keeps its own rate in MySQL, so snapshots are only a cache.
rates.createIndex({ fetchedAt: 1 }, { expireAfterSeconds: 180 * 24 * 3600, name: 'ttl_fetched' });

// 05 product_import_jobs: result of each CSV import
const importJobs = ensureCollection('product_import_jobs', {
  bsonType: 'object',
  required: ['fileName', 'uploadedBy', 'mode', 'status', 'totals', 'startedAt'],
  properties: {
    _id: { bsonType: 'objectId' },
    _class: { bsonType: 'string' },
    fileName: { bsonType: 'string', maxLength: 200 },
    uploadedBy: ID,
    mode: { enum: ['CREATE_ONLY', 'UPSERT', 'VALIDATE_ONLY'] },
    status: { enum: ['PROCESSING', 'COMPLETED', 'COMPLETED_WITH_ERRORS', 'FAILED'] },
    totals: {
      bsonType: 'object', required: ['rows', 'created', 'updated', 'failed'],
      properties: {
        rows: { bsonType: 'int', minimum: 0 },
        created: { bsonType: 'int', minimum: 0 },
        updated: { bsonType: 'int', minimum: 0 },
        failed: { bsonType: 'int', minimum: 0 }
      }
    },
    errors: {
      bsonType: 'array', maxItems: 1000,
      items: {
        bsonType: 'object', required: ['row', 'message'],
        properties: {
          row: { bsonType: 'int', minimum: 1 },
          sku: { bsonType: ['string', 'null'] },
          field: { bsonType: ['string', 'null'] },
          message: { bsonType: 'string' }
        }
      }
    },
    startedAt: DATE,
    finishedAt: { bsonType: ['date', 'null'] }
  }
});
importJobs.createIndex({ uploadedBy: 1, startedAt: -1 }, { name: 'ix_user_history' });
importJobs.createIndex({ status: 1, startedAt: -1 }, { name: 'ix_status' });

// Demo documents, using the ids in demo-data.sql
if (!skipDemo) {
  const L = (n) => NumberLong(n);
  const at = (s) => new Date(s);
  const in90 = (s) => new Date(new Date(s).getTime() + 90 * 24 * 3600 * 1000);
  const allWidgets = ['KPI_CARDS', 'SALES_TREND', 'PURCHASES_TREND', 'TOP_PRODUCTS',
                      'LOW_STOCK', 'OVERDUE_DELIVERIES', 'PENDING_APPROVALS'];

  if (userPreferences.countDocuments({}) === 0) {
    userPreferences.insertMany([
      { employeeId: L(1), theme: 'DARK', pageSize: 50, language: 'en', displayCurrency: 'USD',
        defaultWarehouseId: null, emailNotifications: { purchaseApprovals: true, lowStock: true, deliveryDelays: true },
        dashboardWidgets: allWidgets, updatedAt: at('2026-12-01T09:00:00Z') },
      { employeeId: L(2), theme: 'LIGHT', pageSize: 20, language: 'en', displayCurrency: 'EUR',
        defaultWarehouseId: null, emailNotifications: { purchaseApprovals: true, lowStock: true, deliveryDelays: true },
        dashboardWidgets: ['KPI_CARDS', 'PURCHASES_TREND', 'OVERDUE_DELIVERIES', 'PENDING_APPROVALS'],
        savedFilters: [{ screen: 'purchase-orders', name: 'Late deliveries', query: { status: ['CONFIRMED', 'IN_TRANSIT'], overdue: true } }],
        updatedAt: at('2026-11-20T08:30:00Z') },
      { employeeId: L(3), theme: 'SYSTEM', pageSize: 20, language: 'ar', displayCurrency: 'USD',
        defaultWarehouseId: null, emailNotifications: { purchaseApprovals: true, lowStock: false, deliveryDelays: true },
        updatedAt: at('2026-10-02T07:45:00Z') },
      { employeeId: L(4), theme: 'LIGHT', pageSize: 50, language: 'ar', displayCurrency: 'USD',
        defaultWarehouseId: L(1), emailNotifications: { purchaseApprovals: false, lowStock: true, deliveryDelays: true },
        dashboardWidgets: ['KPI_CARDS', 'LOW_STOCK', 'OVERDUE_DELIVERIES'], updatedAt: at('2026-09-14T06:10:00Z') },
      { employeeId: L(5), theme: 'DARK', pageSize: 10, language: 'ar', displayCurrency: 'ILS',
        defaultWarehouseId: L(3), emailNotifications: { purchaseApprovals: false, lowStock: true, deliveryDelays: false },
        updatedAt: at('2026-08-30T12:00:00Z') },
      { employeeId: L(6), theme: 'LIGHT', pageSize: 20, language: 'en', displayCurrency: 'USD',
        defaultWarehouseId: null, emailNotifications: { purchaseApprovals: false, lowStock: true, deliveryDelays: false },
        dashboardWidgets: ['KPI_CARDS', 'SALES_TREND', 'TOP_PRODUCTS'], updatedAt: at('2026-12-10T10:20:00Z') }
    ]);
  }

  if (notifications.countDocuments({}) === 0) {
    const po = (id) => ({ relatedEntityType: 'PurchaseOrder', relatedEntityId: L(id), reference: 'PO-2026-' + String(id).padStart(4, '0') });
    notifications.insertMany([
      Object.assign({ employeeId: L(1), type: 'PO_APPROVAL_REQUIRED', title: 'PO-2026-0018 needs your approval',
        message: 'EuroSupply GmbH, 2 lines, submitted by Lina Procurement.',
        eventKey: 'PO_APPROVAL_REQUIRED:18', readAt: null,
        createdAt: at('2026-12-12T14:21:05Z'), expiresAt: in90('2026-12-12T14:21:05Z') }, po(18)),
      Object.assign({ employeeId: L(2), type: 'DELIVERY_OVERDUE', title: 'PO-2026-0012 is late',
        message: 'Expected on 9 Dec 2026 at Central Warehouse.',
        eventKey: 'DELIVERY_OVERDUE:12:2026-12-10', readAt: null,
        createdAt: at('2026-12-10T05:00:00Z'), expiresAt: in90('2026-12-10T05:00:00Z') }, po(12)),
      Object.assign({ employeeId: L(2), type: 'PO_REJECTED', title: 'PO-2026-0014 was rejected',
        message: 'Price is higher than the local supplier offer.',
        eventKey: 'PO_REJECTED:14', readAt: at('2026-12-02T08:00:00Z'),
        createdAt: at('2026-12-02T07:00:00Z'), expiresAt: in90('2026-12-02T07:00:00Z') }, po(14)),
      { employeeId: L(4), type: 'LOW_STOCK', title: 'Low stock: USB-C Charger 65W',
        message: 'Available quantity is at or below the threshold in Central Warehouse.',
        relatedEntityType: 'Product', relatedEntityId: L(1), reference: 'ELC-001',
        eventKey: 'LOW_STOCK:1:1:2026-12-14', readAt: null,
        createdAt: at('2026-12-14T06:00:00Z'), expiresAt: in90('2026-12-14T06:00:00Z') },
      { employeeId: L(4), type: 'ORDER_READY_TO_DISPATCH', title: 'SO-2026-0120 is ready to dispatch',
        message: 'Bright Future School, prepared at Central Warehouse.',
        relatedEntityType: 'SalesOrder', relatedEntityId: L(120), reference: 'SO-2026-0120',
        eventKey: 'ORDER_READY_TO_DISPATCH:120', readAt: null,
        createdAt: at('2026-12-14T13:21:00Z'), expiresAt: in90('2026-12-14T13:21:00Z') },
      { employeeId: L(1), type: 'IMPORT_FINISHED', title: 'Product import finished with 2 errors',
        message: '18 products created, 2 rows rejected.',
        relatedEntityType: 'ImportJob', relatedEntityId: 'products-2026-06-25.csv',
        eventKey: 'IMPORT_FINISHED:products-2026-06-25.csv', readAt: at('2026-06-25T10:05:00Z'),
        createdAt: at('2026-06-25T10:01:00Z'), expiresAt: in90('2027-01-01T00:00:00Z') }
    ]);
  }

  if (poMessages.countDocuments({}) === 0) {
    const mail = (id, supplierId, to, name, extra) => Object.assign({
      purchaseOrderId: L(id), orderNumber: 'PO-2026-' + String(id).padStart(4, '0'), supplierId: L(supplierId),
      direction: 'OUTBOUND', channel: 'EMAIL', provider: 'smtp', from: 'procurement@scwms.demo', to: [to],
      subject: 'Purchase order PO-2026-' + String(id).padStart(4, '0') + ' from SCWMS',
      bodyText: 'Dear ' + name + ',\nPlease find our purchase order attached and confirm the delivery date.\nRegards,\nLina Procurement',
      sentBy: L(2)
    }, extra);
    poMessages.insertMany([
      mail(12, 2, 'sales@eurosupply.example', 'EuroSupply GmbH', {
        providerMessageId: '<po-2026-0012.1@scwms.demo>', threadId: 'po-2026-0012',
        attachments: [{ fileName: 'PO-2026-0012.pdf', contentType: 'application/pdf', sizeBytes: NumberInt(48210) }],
        status: 'SENT', attempts: NumberInt(1), error: null,
        sentAt: at('2026-11-21T04:16:21Z'), messageAt: at('2026-11-21T04:16:21Z') }),
      mail(15, 1, 'orders@globaltech.example', 'Global Tech Trading', {
        providerMessageId: null, threadId: 'po-2026-0015',
        status: 'FAILED', attempts: NumberInt(1), error: 'SMTP timeout after 10 s',
        sentAt: null, messageAt: at('2026-12-04T07:35:00Z') }),
      mail(15, 1, 'orders@globaltech.example', 'Global Tech Trading', {
        providerMessageId: '<po-2026-0015.2@scwms.demo>', threadId: 'po-2026-0015',
        status: 'SENT', attempts: NumberInt(2), error: null,
        sentAt: at('2026-12-04T07:50:04Z'), messageAt: at('2026-12-04T07:50:04Z') })
    ]);
  }

  if (rates.countDocuments({}) === 0) {
    rates.insertMany([
      { base: 'USD', rates: { USD: 1, EUR: 0.92, ILS: 3.65, JOD: 0.709 }, provider: 'open.er-api.com',
        providerUpdatedAt: at('2026-12-15T00:02:31Z'), fetchedAt: at('2026-12-15T06:00:00Z') },
      { base: 'USD', rates: { USD: 1, EUR: 0.93, ILS: 3.68, JOD: 0.709 }, provider: 'open.er-api.com',
        providerUpdatedAt: at('2026-12-14T00:02:29Z'), fetchedAt: at('2026-12-14T06:00:00Z') }
    ]);
  }

  if (importJobs.countDocuments({}) === 0) {
    importJobs.insertOne({
      fileName: 'products-2026-06-25.csv', uploadedBy: L(1), mode: 'CREATE_ONLY', status: 'COMPLETED_WITH_ERRORS',
      totals: { rows: NumberInt(20), created: NumberInt(18), updated: NumberInt(0), failed: NumberInt(2) },
      errors: [
        { row: NumberInt(7), sku: 'ELC-001', field: 'sku', message: 'SKU already exists' },
        { row: NumberInt(15), sku: 'FOD-009', field: 'sale_price', message: 'Must be a number of 0 or more' }
      ],
      startedAt: at('2026-06-25T10:00:00Z'), finishedAt: at('2026-06-25T10:00:03Z')
    });
  }
}

print('SCWMS MongoDB ready in database "' + dbName + '": ' + target.getCollectionNames().sort().join(', '));
})();
