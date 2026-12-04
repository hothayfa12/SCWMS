// Run using mongosh authenticated as a database administrator; safe to rerun.
// MySQL BIGINT IDs are stored as BSON int64 (Java Long), not ObjectId or JS doubles.
const appDb = db.getSiblingDB('scwms');
for (const name of ['purchase_order_messages', 'notifications', 'user_preferences']) {
  if (!appDb.getCollectionNames().includes(name)) appDb.createCollection(name);
}
appDb.purchase_order_messages.createIndex({provider:1, providerMessageId:1}, {unique:true, name:'uq_provider_message'});
appDb.purchase_order_messages.createIndex({purchaseOrderId:1, messageAt:-1}, {name:'ix_order_date'});
appDb.purchase_order_messages.createIndex({supplierId:1, messageAt:-1}, {name:'ix_supplier_date'});
appDb.purchase_order_messages.createIndex({provider:1, threadId:1}, {name:'ix_provider_thread'});
appDb.notifications.createIndex({userId:1, eventKey:1}, {unique:true, name:'uq_user_event'});
appDb.notifications.createIndex({userId:1, readAt:1, createdAt:-1}, {name:'ix_user_read_date'});
appDb.user_preferences.createIndex({userId:1}, {unique:true, name:'uq_user_preferences'});
print('SCWMS MongoDB collections and indexes ready.');
