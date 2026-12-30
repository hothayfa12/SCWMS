import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';

class ShipmentLineItem {
  const ShipmentLineItem({
    required this.productId,
    required this.productSku,
    required this.productName,
    required this.quantity,
  });

  final String productId;
  final String productSku;
  final String productName;
  final String quantity;

  factory ShipmentLineItem.fromJson(Map<String, dynamic> json) {
    final prod = json['product'];
    return ShipmentLineItem(
      productId: prod is Map ? (prod['id'] ?? '').toString() : '',
      productSku:
          prod is Map ? (prod['code'] ?? prod['sku'] ?? '').toString() : '',
      productName: prod is Map ? (prod['name'] ?? '').toString() : '',
      quantity: (json['quantity'] ?? '0').toString(),
    );
  }
}

class ShipmentTimelineEntry {
  const ShipmentTimelineEntry({
    required this.action,
    required this.at,
    required this.actorName,
  });

  final String action;
  final String at;
  final String actorName;

  factory ShipmentTimelineEntry.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'];
    return ShipmentTimelineEntry(
      action: (json['action'] ?? '').toString(),
      at: (json['at'] ?? '').toString(),
      actorName: actor is Map ? (actor['name'] ?? '').toString() : '',
    );
  }
}

class ShipmentDetail {
  const ShipmentDetail({
    required this.id,
    required this.shipmentNumber,
    required this.salesOrderId,
    required this.orderNumber,
    required this.warehouseId,
    required this.warehouseName,
    required this.customerId,
    required this.customerName,
    required this.status,
    required this.version,
    this.preparedByName,
    this.preparedAt,
    this.dispatchedAt,
    this.deliveredAt,
    this.deliveryAddressSnapshot,
    this.contactName,
    this.contactPhone,
    this.deliveryInstructions,
    this.items = const [],
    this.timeline = const [],
    this.allowedActions = const [],
  });

  final String id;
  final String shipmentNumber;
  final String salesOrderId;
  final String orderNumber;
  final String warehouseId;
  final String warehouseName;
  final String customerId;
  final String customerName;
  final String status;
  final int version;
  final String? preparedByName;
  final String? preparedAt;
  final String? dispatchedAt;
  final String? deliveredAt;
  final String? deliveryAddressSnapshot;
  final String? contactName;
  final String? contactPhone;
  final String? deliveryInstructions;
  final List<ShipmentLineItem> items;
  final List<ShipmentTimelineEntry> timeline;
  final List<String> allowedActions;

  factory ShipmentDetail.fromJson(Map<String, dynamic> json) {
    final wh = json['warehouse'];
    final cust = json['customer'];
    final contact = json['contact'];
    final prepBy = json['preparedBy'];
    final rawItems = json['items'];
    final rawTimeline = json['timeline'];
    final rawActions = json['allowedActions'];

    return ShipmentDetail(
      id: (json['id'] ?? '').toString(),
      shipmentNumber: (json['shipmentNumber'] ?? '').toString(),
      salesOrderId: (json['salesOrderId'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? '').toString(),
      warehouseId: wh is Map ? (wh['id'] ?? '').toString() : '',
      warehouseName: wh is Map ? (wh['name'] ?? '').toString() : '',
      customerId: cust is Map ? (cust['id'] ?? '').toString() : '',
      customerName: cust is Map ? (cust['name'] ?? '').toString() : '',
      status: (json['status'] ?? 'PENDING_PREPARATION').toString(),
      version: int.tryParse('${json['version'] ?? 0}') ?? 0,
      preparedByName: prepBy is Map ? prepBy['name']?.toString() : null,
      preparedAt: json['preparedAt']?.toString(),
      dispatchedAt: json['dispatchedAt']?.toString(),
      deliveredAt: json['deliveredAt']?.toString(),
      deliveryAddressSnapshot: json['deliveryAddressSnapshot']?.toString(),
      contactName: contact is Map ? contact['name']?.toString() : null,
      contactPhone: contact is Map ? contact['phone']?.toString() : null,
      deliveryInstructions: json['deliveryInstructions']?.toString(),
      items:
          rawItems is List
              ? rawItems
                  .whereType<Map>()
                  .map(
                    (e) =>
                        ShipmentLineItem.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList()
              : const [],
      timeline:
          rawTimeline is List
              ? rawTimeline
                  .whereType<Map>()
                  .map(
                    (e) => ShipmentTimelineEntry.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList()
              : const [],
      allowedActions:
          rawActions is List
              ? rawActions.map((e) => e.toString()).toList()
              : const [],
    );
  }
}

abstract class ShipmentRepository {
  Future<PaginatedResult<ShipmentDetail>> listShipments({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? warehouseId,
    String? orderId,
    String? sort,
  });

  Future<ShipmentDetail> getShipment(String id);

  Future<ShipmentDetail> prepare({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  });

  Future<ShipmentDetail> dispatch({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  });

  Future<ShipmentDetail> deliver({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  });
}

class RemoteShipmentRepository implements ShipmentRepository {
  RemoteShipmentRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<ShipmentDetail>> listShipments({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? warehouseId,
    String? orderId,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/shipments',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
        if (warehouseId != null && warehouseId.isNotEmpty)
          'warehouseId': warehouseId,
        if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, ShipmentDetail.fromJson);
  }

  @override
  Future<ShipmentDetail> getShipment(String id) async {
    final data = await _client.get('/api/v1/shipments/$id');
    return ShipmentDetail.fromJson(data);
  }

  Future<ShipmentDetail> _runCommand(
    String id,
    String action,
    int expectedVersion,
    String? idempotencyKey,
  ) async {
    final data = await _client.post(
      '/api/v1/shipments/$id/$action',
      idempotencyKey: idempotencyKey ?? _client.newIdempotencyKey(),
      data: {'expectedVersion': expectedVersion},
    );
    return ShipmentDetail.fromJson(data);
  }

  @override
  Future<ShipmentDetail> prepare({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  }) => _runCommand(id, 'prepare', expectedVersion, idempotencyKey);

  @override
  Future<ShipmentDetail> dispatch({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  }) => _runCommand(id, 'dispatch', expectedVersion, idempotencyKey);

  @override
  Future<ShipmentDetail> deliver({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  }) => _runCommand(id, 'deliver', expectedVersion, idempotencyKey);
}

class FixtureShipmentRepository implements ShipmentRepository {
  final List<ShipmentDetail> _shipments = [
    const ShipmentDetail(
      id: '201',
      shipmentNumber: 'SH-2026-0412',
      salesOrderId: '101',
      orderNumber: 'SO-2026-0412',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      customerId: '1',
      customerName: 'Al-Noor Retail Group',
      status: 'PENDING_PREPARATION',
      version: 0,
      deliveryAddressSnapshot: 'King Fahd Rd, Tower B, Riyadh, Saudi Arabia',
      contactName: 'Khalid Al-Mansoor',
      contactPhone: '+966 50 123 4567',
      deliveryInstructions: 'Deliver to loading dock B before 4 PM.',
      allowedActions: ['PREPARE'],
      items: [
        ShipmentLineItem(
          productId: '1',
          productSku: 'SKU-1042',
          productName: 'ThinkPad E16 Laptop',
          quantity: '10',
        ),
      ],
    ),
    const ShipmentDetail(
      id: '202',
      shipmentNumber: 'SH-2026-0409',
      salesOrderId: '102',
      orderNumber: 'SO-2026-0409',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      customerId: '2',
      customerName: 'Gulf Tech Distributors',
      status: 'DELIVERED',
      version: 3,
      preparedByName: 'Tariq Mansoor',
      preparedAt: '2026-04-09T15:00:00Z',
      dispatchedAt: '2026-04-09T16:30:00Z',
      deliveredAt: '2026-04-10T11:00:00Z',
      deliveryAddressSnapshot: 'Sheikh Zayed Rd, Warehouse 12, Dubai, UAE',
      contactName: 'Nadia Al-Hashimi',
      contactPhone: '+971 55 987 6543',
      allowedActions: [],
      items: [
        ShipmentLineItem(
          productId: '1',
          productSku: 'SKU-1042',
          productName: 'ThinkPad E16 Laptop',
          quantity: '4',
        ),
      ],
    ),
  ];

  @override
  Future<PaginatedResult<ShipmentDetail>> listShipments({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? warehouseId,
    String? orderId,
    String? sort,
  }) async {
    final query = (q ?? '').trim().toLowerCase();
    final filtered =
        _shipments.where((s) {
          if (status != null && status.isNotEmpty && s.status != status) {
            return false;
          }
          if (warehouseId != null &&
              warehouseId.isNotEmpty &&
              s.warehouseId != warehouseId) {
            return false;
          }
          if (orderId != null &&
              orderId.isNotEmpty &&
              s.salesOrderId != orderId) {
            return false;
          }
          if (query.isNotEmpty) {
            return s.shipmentNumber.toLowerCase().contains(query) ||
                s.orderNumber.toLowerCase().contains(query);
          }
          return true;
        }).toList();
    return PaginatedResult(
      items: filtered,
      page: page,
      size: size,
      totalElements: filtered.length,
      totalPages: 1,
    );
  }

  @override
  Future<ShipmentDetail> getShipment(String id) async {
    return _shipments.firstWhere(
      (s) => s.id == id,
      orElse: () => _shipments.first,
    );
  }

  ShipmentDetail _transition(
    String id,
    String nextStatus,
    List<String> nextActions,
    String actionName,
  ) {
    final idx = _shipments.indexWhere((s) => s.id == id);
    if (idx < 0) {
      throw const ApiFailure(
        statusCode: 404,
        code: 'NOT_FOUND',
        message: 'Shipment not found.',
      );
    }
    final s = _shipments[idx];
    final now = DateTime.now().toUtc().toIso8601String();
    final updated = ShipmentDetail(
      id: s.id,
      shipmentNumber: s.shipmentNumber,
      salesOrderId: s.salesOrderId,
      orderNumber: s.orderNumber,
      warehouseId: s.warehouseId,
      warehouseName: s.warehouseName,
      customerId: s.customerId,
      customerName: s.customerName,
      status: nextStatus,
      version: s.version + 1,
      preparedByName:
          nextStatus == 'PREPARING' ? 'Current WO' : s.preparedByName,
      preparedAt: nextStatus == 'PREPARING' ? now : s.preparedAt,
      dispatchedAt: nextStatus == 'IN_TRANSIT' ? now : s.dispatchedAt,
      deliveredAt: nextStatus == 'DELIVERED' ? now : s.deliveredAt,
      deliveryAddressSnapshot: s.deliveryAddressSnapshot,
      contactName: s.contactName,
      contactPhone: s.contactPhone,
      deliveryInstructions: s.deliveryInstructions,
      items: s.items,
      timeline: [
        ...s.timeline,
        ShipmentTimelineEntry(
          action: actionName,
          at: now,
          actorName: 'Current WO',
        ),
      ],
      allowedActions: nextActions,
    );
    _shipments[idx] = updated;
    return updated;
  }

  @override
  Future<ShipmentDetail> prepare({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  }) async => _transition(id, 'PREPARING', const ['DISPATCH'], 'PREPARE');

  @override
  Future<ShipmentDetail> dispatch({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  }) async => _transition(id, 'IN_TRANSIT', const ['DELIVER'], 'DISPATCH');

  @override
  Future<ShipmentDetail> deliver({
    required String id,
    required int expectedVersion,
    String? idempotencyKey,
  }) async => _transition(id, 'DELIVERED', const [], 'DELIVER');
}

final shipmentRepositoryProvider = Provider<ShipmentRepository>((ref) {
  return RemoteShipmentRepository(ref.watch(apiClientProvider));
});
