import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';

class SalesOrderLine {
  const SalesOrderLine({
    required this.id,
    required this.productId,
    required this.productSku,
    required this.productName,
    required this.quantity,
    required this.reservedQty,
    this.unitPrice,
    this.lineTotal,
  });

  final String id;
  final String productId;
  final String productSku;
  final String productName;
  final String quantity;
  final String reservedQty;
  final String? unitPrice;
  final String? lineTotal;

  factory SalesOrderLine.fromJson(Map<String, dynamic> json) {
    final prod = json['product'];
    return SalesOrderLine(
      id: (json['id'] ?? '').toString(),
      productId: prod is Map ? (prod['id'] ?? '').toString() : '',
      productSku:
          prod is Map ? (prod['code'] ?? prod['sku'] ?? '').toString() : '',
      productName: prod is Map ? (prod['name'] ?? '').toString() : '',
      quantity: (json['quantity'] ?? '0').toString(),
      reservedQty: (json['reservedQty'] ?? '0').toString(),
      unitPrice: json['unitPrice']?.toString(),
      lineTotal: json['lineTotal']?.toString(),
    );
  }
}

class SalesTimelineEntry {
  const SalesTimelineEntry({
    required this.action,
    required this.at,
    required this.actorName,
  });

  final String action;
  final String at;
  final String actorName;

  factory SalesTimelineEntry.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'];
    return SalesTimelineEntry(
      action: (json['action'] ?? '').toString(),
      at: (json['at'] ?? '').toString(),
      actorName: actor is Map ? (actor['name'] ?? '').toString() : '',
    );
  }
}

class SalesOrderDetail {
  const SalesOrderDetail({
    required this.id,
    required this.orderNumber,
    required this.customerId,
    required this.customerName,
    required this.warehouseId,
    required this.warehouseName,
    required this.status,
    required this.createdAt,
    required this.reservedQuantity,
    required this.version,
    this.total,
    this.currency,
    this.deliveryAddressSnapshot,
    this.notes,
    this.shipmentId,
    this.items = const [],
    this.timeline = const [],
    this.allowedActions = const [],
  });

  final String id;
  final String orderNumber;
  final String customerId;
  final String customerName;
  final String warehouseId;
  final String warehouseName;
  final String status;
  final String createdAt;
  final String reservedQuantity;
  final int version;
  final String? total;
  final String? currency;
  final String? deliveryAddressSnapshot;
  final String? notes;
  final String? shipmentId;
  final List<SalesOrderLine> items;
  final List<SalesTimelineEntry> timeline;
  final List<String> allowedActions;

  factory SalesOrderDetail.fromJson(Map<String, dynamic> json) {
    final cust = json['customer'];
    final wh = json['warehouse'];
    final rawItems = json['items'];
    final rawTimeline = json['timeline'];
    final rawActions = json['allowedActions'];

    return SalesOrderDetail(
      id: (json['id'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? '').toString(),
      customerId: cust is Map ? (cust['id'] ?? '').toString() : '',
      customerName: cust is Map ? (cust['name'] ?? '').toString() : '',
      warehouseId: wh is Map ? (wh['id'] ?? '').toString() : '',
      warehouseName: wh is Map ? (wh['name'] ?? '').toString() : '',
      status: (json['status'] ?? 'RESERVED').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      reservedQuantity: (json['reservedQuantity'] ?? '0').toString(),
      version: int.tryParse('${json['version'] ?? 0}') ?? 0,
      total: json['total']?.toString(),
      currency: json['currency']?.toString(),
      deliveryAddressSnapshot: json['deliveryAddressSnapshot']?.toString(),
      notes: json['notes']?.toString(),
      shipmentId: json['shipmentId']?.toString(),
      items:
          rawItems is List
              ? rawItems
                  .whereType<Map>()
                  .map(
                    (e) =>
                        SalesOrderLine.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList()
              : const [],
      timeline:
          rawTimeline is List
              ? rawTimeline
                  .whereType<Map>()
                  .map(
                    (e) => SalesTimelineEntry.fromJson(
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

class CreateSalesLineInput {
  const CreateSalesLineInput({
    required this.productId,
    required this.quantity,
    required this.unitPrice,
  });

  final String productId;
  final String quantity;
  final String unitPrice;

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'quantity': quantity,
    'unitPrice': unitPrice,
  };
}

abstract class SalesRepository {
  Future<PaginatedResult<SalesOrderDetail>> listOrders({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? customerId,
    String? warehouseId,
    String? sort,
  });

  Future<SalesOrderDetail> getOrder(String id);

  Future<SalesOrderDetail> createOrder({
    required String customerId,
    required String warehouseId,
    required String addressId,
    required List<CreateSalesLineInput> items,
    String? notes,
    String currency = 'USD',
    String? idempotencyKey,
  });

  Future<SalesOrderDetail> cancelOrder({
    required String id,
    required int expectedVersion,
    required String reason,
    String? idempotencyKey,
  });
}

class RemoteSalesRepository implements SalesRepository {
  RemoteSalesRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<SalesOrderDetail>> listOrders({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? customerId,
    String? warehouseId,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/sales-orders',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
        if (customerId != null && customerId.isNotEmpty)
          'customerId': customerId,
        if (warehouseId != null && warehouseId.isNotEmpty)
          'warehouseId': warehouseId,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, SalesOrderDetail.fromJson);
  }

  @override
  Future<SalesOrderDetail> getOrder(String id) async {
    final data = await _client.get('/api/v1/sales-orders/$id');
    return SalesOrderDetail.fromJson(data);
  }

  @override
  Future<SalesOrderDetail> createOrder({
    required String customerId,
    required String warehouseId,
    required String addressId,
    required List<CreateSalesLineInput> items,
    String? notes,
    String currency = 'USD',
    String? idempotencyKey,
  }) async {
    final data = await _client.post(
      '/api/v1/sales-orders',
      idempotencyKey: idempotencyKey ?? _client.newIdempotencyKey(),
      data: {
        'customerId': customerId,
        'warehouseId': warehouseId,
        'deliveryAddress': {'addressId': addressId},
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'items': items.map((e) => e.toJson()).toList(),
        'currency': currency,
      },
    );
    return SalesOrderDetail.fromJson(data);
  }

  @override
  Future<SalesOrderDetail> cancelOrder({
    required String id,
    required int expectedVersion,
    required String reason,
    String? idempotencyKey,
  }) async {
    final data = await _client.post(
      '/api/v1/sales-orders/$id/cancel',
      idempotencyKey: idempotencyKey ?? _client.newIdempotencyKey(),
      data: {'expectedVersion': expectedVersion, 'reason': reason.trim()},
    );
    return SalesOrderDetail.fromJson(data);
  }
}

class FixtureSalesRepository implements SalesRepository {
  final List<SalesOrderDetail> _orders = [
    const SalesOrderDetail(
      id: '101',
      orderNumber: 'SO-2026-0412',
      customerId: '1',
      customerName: 'Al-Noor Retail Group',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      status: 'RESERVED',
      createdAt: '2026-04-12T10:15:00Z',
      reservedQuantity: '10',
      version: 1,
      total: '11500.00',
      currency: 'USD',
      deliveryAddressSnapshot: 'King Fahd Rd, Tower B, Riyadh, Saudi Arabia',
      notes: 'Deliver to loading dock B before 4 PM.',
      shipmentId: '201',
      allowedActions: ['CANCEL'],
      items: [
        SalesOrderLine(
          id: '1',
          productId: '1',
          productSku: 'SKU-1042',
          productName: 'ThinkPad E16 Laptop',
          quantity: '10',
          reservedQty: '10',
          unitPrice: '1150.00',
          lineTotal: '11500.00',
        ),
      ],
      timeline: [
        SalesTimelineEntry(
          action: 'RESERVE',
          at: '2026-04-12T10:15:00Z',
          actorName: 'Omar Hassan (SO)',
        ),
      ],
    ),
    const SalesOrderDetail(
      id: '102',
      orderNumber: 'SO-2026-0409',
      customerId: '2',
      customerName: 'Gulf Tech Distributors',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      status: 'COMPLETED',
      createdAt: '2026-04-09T14:30:00Z',
      reservedQuantity: '0',
      version: 3,
      total: '4600.00',
      currency: 'USD',
      deliveryAddressSnapshot: 'Sheikh Zayed Rd, Warehouse 12, Dubai, UAE',
      shipmentId: '202',
      allowedActions: [],
      items: [
        SalesOrderLine(
          id: '2',
          productId: '1',
          productSku: 'SKU-1042',
          productName: 'ThinkPad E16 Laptop',
          quantity: '4',
          reservedQty: '0',
          unitPrice: '1150.00',
          lineTotal: '4600.00',
        ),
      ],
    ),
  ];

  @override
  Future<PaginatedResult<SalesOrderDetail>> listOrders({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? customerId,
    String? warehouseId,
    String? sort,
  }) async {
    final query = (q ?? '').trim().toLowerCase();
    final filtered =
        _orders.where((o) {
          if (status != null && status.isNotEmpty && o.status != status) {
            return false;
          }
          if (customerId != null &&
              customerId.isNotEmpty &&
              o.customerId != customerId) {
            return false;
          }
          if (warehouseId != null &&
              warehouseId.isNotEmpty &&
              o.warehouseId != warehouseId) {
            return false;
          }
          if (query.isNotEmpty) {
            return o.orderNumber.toLowerCase().contains(query) ||
                o.customerName.toLowerCase().contains(query);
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
  Future<SalesOrderDetail> getOrder(String id) async {
    return _orders.firstWhere((o) => o.id == id, orElse: () => _orders.first);
  }

  @override
  Future<SalesOrderDetail> createOrder({
    required String customerId,
    required String warehouseId,
    required String addressId,
    required List<CreateSalesLineInput> items,
    String? notes,
    String currency = 'USD',
    String? idempotencyKey,
  }) async {
    double total = 0;
    double totalQty = 0;
    final lines = <SalesOrderLine>[];
    for (var idx = 0; idx < items.length; idx++) {
      final line = items[idx];
      final q = double.tryParse(line.quantity) ?? 0;
      final p = double.tryParse(line.unitPrice) ?? 0;
      if (q > 80) {
        throw const ApiFailure(
          statusCode: 409,
          code: 'INSUFFICIENT_STOCK',
          message: 'Insufficient available stock for requested product.',
        );
      }
      total += q * p;
      totalQty += q;
      lines.add(
        SalesOrderLine(
          id: '${idx + 1}',
          productId: line.productId,
          productSku: 'SKU-${line.productId}',
          productName: 'Product #${line.productId}',
          quantity: line.quantity,
          reservedQty: line.quantity,
          unitPrice: line.unitPrice,
          lineTotal: (q * p).toStringAsFixed(2),
        ),
      );
    }
    final created = SalesOrderDetail(
      id: '${_orders.length + 101}',
      orderNumber: 'SO-2026-0${413 + _orders.length}',
      customerId: customerId,
      customerName: 'Al-Noor Retail Group',
      warehouseId: warehouseId,
      warehouseName: 'Central Hub',
      status: 'RESERVED',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      reservedQuantity: totalQty.toStringAsFixed(0),
      version: 0,
      total: total.toStringAsFixed(2),
      currency: currency,
      deliveryAddressSnapshot: 'King Fahd Rd, Tower B, Riyadh, Saudi Arabia',
      notes: notes,
      shipmentId: '${201 + _orders.length}',
      allowedActions: const ['CANCEL'],
      items: lines,
    );
    _orders.insert(0, created);
    return created;
  }

  @override
  Future<SalesOrderDetail> cancelOrder({
    required String id,
    required int expectedVersion,
    required String reason,
    String? idempotencyKey,
  }) async {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx < 0) {
      throw const ApiFailure(
        statusCode: 404,
        code: 'NOT_FOUND',
        message: 'Sales order not found.',
      );
    }
    final o = _orders[idx];
    final updated = SalesOrderDetail(
      id: o.id,
      orderNumber: o.orderNumber,
      customerId: o.customerId,
      customerName: o.customerName,
      warehouseId: o.warehouseId,
      warehouseName: o.warehouseName,
      status: 'CANCELLED',
      createdAt: o.createdAt,
      reservedQuantity: '0',
      version: o.version + 1,
      total: o.total,
      currency: o.currency,
      deliveryAddressSnapshot: o.deliveryAddressSnapshot,
      notes: reason,
      shipmentId: o.shipmentId,
      items: o.items,
      timeline: [
        ...o.timeline,
        SalesTimelineEntry(
          action: 'CANCEL',
          at: DateTime.now().toUtc().toIso8601String(),
          actorName: 'Current User',
        ),
      ],
      allowedActions: const [],
    );
    _orders[idx] = updated;
    return updated;
  }
}

final salesRepositoryProvider = Provider<SalesRepository>((ref) {
  return RemoteSalesRepository(ref.watch(apiClientProvider));
});
