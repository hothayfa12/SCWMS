import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';
import 'purchase_models.dart';

abstract class PurchaseRepository {
  Future<PaginatedResult<PurchaseOrderDetail>> listOrders({
    int page = 0,
    int size = 20,
    String? q,
    String? warehouseId,
    String? status,
    String? sort,
  });

  Future<PurchaseOrderDetail> getOrder(String id);

  Future<PurchaseOrderDetail> createOrder({
    required String supplierId,
    required String warehouseId,
    required String orderDate,
    required List<CreatePurchaseLineInput> items,
    String? notes,
  });

  Future<PurchaseOrderDetail> updateOrder({
    required String id,
    required int expectedVersion,
    required String supplierId,
    required String warehouseId,
    required String orderDate,
    required List<CreatePurchaseLineInput> items,
    String? notes,
  });

  Future<PurchaseOrderDetail> submitOrder(String id, int expectedVersion);
  Future<PurchaseOrderDetail> approveOrder(String id, int expectedVersion);
  Future<PurchaseOrderDetail> rejectOrder(
    String id,
    int expectedVersion,
    String reason,
  );
  Future<PurchaseOrderDetail> reviseOrder(String id, int expectedVersion);
  Future<PurchaseOrderDetail> confirmSupplier({
    required String id,
    required int expectedVersion,
    required String expectedArrival,
    String? supplierReference,
    String? notes,
  });
  Future<PurchaseOrderDetail> markInTransit(String id, int expectedVersion);
  Future<PurchaseOrderDetail> cancelOrder(
    String id,
    int expectedVersion,
    String reason,
  );
  Future<PurchaseOrderDetail> updatePayment({
    required String id,
    required int expectedVersion,
    required String paymentStatus,
    String? notes,
  });
  Future<List<PurchaseReceiptSummary>> listReceipts(String orderId);
  Future<List<PurchaseCorrespondenceItem>> listCorrespondence(String orderId);
  Future<ExchangeRateQuote> getExchangeRate({
    required String base,
    String quote = 'USD',
  });
  Future<PurchaseOrderDetail> receiveGoods({
    required String orderId,
    required int expectedVersion,
    required List<ReceiptLineInput> items,
    String? idempotencyKey,
  });
}

class RemotePurchaseRepository implements PurchaseRepository {
  RemotePurchaseRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<PurchaseOrderDetail>> listOrders({
    int page = 0,
    int size = 20,
    String? q,
    String? warehouseId,
    String? status,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/purchase-orders',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (warehouseId != null && warehouseId.isNotEmpty)
          'warehouseId': warehouseId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, PurchaseOrderDetail.fromJson);
  }

  @override
  Future<PurchaseOrderDetail> getOrder(String id) async {
    final data = await _client.get('/api/v1/purchase-orders/$id');
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> createOrder({
    required String supplierId,
    required String warehouseId,
    required String orderDate,
    required List<CreatePurchaseLineInput> items,
    String? notes,
  }) async {
    final data = await _client.post(
      '/api/v1/purchase-orders',
      data: {
        'supplierId': supplierId,
        'warehouseId': warehouseId,
        'orderDate': orderDate,
        'currency': 'USD',
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'items': items.map((e) => e.toJson()).toList(),
      },
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> updateOrder({
    required String id,
    required int expectedVersion,
    required String supplierId,
    required String warehouseId,
    required String orderDate,
    required List<CreatePurchaseLineInput> items,
    String? notes,
  }) async {
    final data = await _client.patch(
      '/api/v1/purchase-orders/$id',
      data: {
        'expectedVersion': expectedVersion,
        'supplierId': supplierId,
        'warehouseId': warehouseId,
        'orderDate': orderDate,
        'currency': 'USD',
        'notes': (notes ?? '').trim(),
        'items': items.map((e) => e.toJson()).toList(),
      },
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> submitOrder(
    String id,
    int expectedVersion,
  ) async {
    final data = await _client.post(
      '/api/v1/purchase-orders/$id/submit',
      data: {'expectedVersion': expectedVersion},
      idempotencyKey: _client.newIdempotencyKey(),
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> approveOrder(
    String id,
    int expectedVersion,
  ) async {
    final data = await _client.post(
      '/api/v1/purchase-orders/$id/approve',
      data: {'expectedVersion': expectedVersion},
      idempotencyKey: _client.newIdempotencyKey(),
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> rejectOrder(
    String id,
    int expectedVersion,
    String reason,
  ) async {
    final data = await _client.post(
      '/api/v1/purchase-orders/$id/reject',
      data: {'expectedVersion': expectedVersion, 'reason': reason.trim()},
      idempotencyKey: _client.newIdempotencyKey(),
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> reviseOrder(
    String id,
    int expectedVersion,
  ) async {
    final data = await _client.post(
      '/api/v1/purchase-orders/$id/revise',
      data: {'expectedVersion': expectedVersion},
      idempotencyKey: _client.newIdempotencyKey(),
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> confirmSupplier({
    required String id,
    required int expectedVersion,
    required String expectedArrival,
    String? supplierReference,
    String? notes,
  }) async {
    final data = await _client.post(
      '/api/v1/purchase-orders/$id/confirm-supplier',
      data: {
        'expectedVersion': expectedVersion,
        'expectedArrival': expectedArrival,
        if (supplierReference != null && supplierReference.trim().isNotEmpty)
          'supplierReference': supplierReference.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      idempotencyKey: _client.newIdempotencyKey(),
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> markInTransit(
    String id,
    int expectedVersion,
  ) async {
    final data = await _client.post(
      '/api/v1/purchase-orders/$id/mark-in-transit',
      data: {'expectedVersion': expectedVersion},
      idempotencyKey: _client.newIdempotencyKey(),
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> cancelOrder(
    String id,
    int expectedVersion,
    String reason,
  ) async {
    final data = await _client.post(
      '/api/v1/purchase-orders/$id/cancel',
      data: {'expectedVersion': expectedVersion, 'reason': reason.trim()},
      idempotencyKey: _client.newIdempotencyKey(),
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> updatePayment({
    required String id,
    required int expectedVersion,
    required String paymentStatus,
    String? notes,
  }) async {
    final data = await _client.patch(
      '/api/v1/purchase-orders/$id/payment',
      data: {
        'expectedVersion': expectedVersion,
        'paymentStatus': paymentStatus,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      idempotencyKey: _client.newIdempotencyKey(),
    );
    return PurchaseOrderDetail.fromJson(data);
  }

  @override
  Future<List<PurchaseReceiptSummary>> listReceipts(String orderId) async {
    final data = await _client.get(
      '/api/v1/purchase-orders/$orderId/receipts',
      queryParameters: {'size': 50},
    );
    return PaginatedResult.fromJson(
      data,
      PurchaseReceiptSummary.fromJson,
    ).items;
  }

  @override
  Future<List<PurchaseCorrespondenceItem>> listCorrespondence(
    String orderId,
  ) async {
    final data = await _client.get(
      '/api/v1/purchase-orders/$orderId/correspondence',
      queryParameters: {'size': 50},
    );
    return PaginatedResult.fromJson(
      data,
      PurchaseCorrespondenceItem.fromJson,
    ).items;
  }

  @override
  Future<ExchangeRateQuote> getExchangeRate({
    required String base,
    String quote = 'USD',
  }) async {
    final data = await _client.get(
      '/api/v1/exchange-rates',
      queryParameters: {
        'base': base.trim().toUpperCase(),
        'quote': quote.trim().toUpperCase(),
      },
    );
    return ExchangeRateQuote.fromJson(data);
  }

  @override
  Future<PurchaseOrderDetail> receiveGoods({
    required String orderId,
    required int expectedVersion,
    required List<ReceiptLineInput> items,
    String? idempotencyKey,
  }) async {
    final data = await _client.post(
      '/api/v1/purchase-orders/$orderId/receipts',
      data: {
        'expectedVersion': expectedVersion,
        'items': items.map((e) => e.toJson()).toList(),
      },
      idempotencyKey: idempotencyKey ?? _client.newIdempotencyKey(),
    );
    final po = data['purchaseOrder'];
    if (po is Map) {
      return PurchaseOrderDetail.fromJson(Map<String, dynamic>.from(po));
    }
    return getOrder(orderId);
  }
}

/// Isolated dev fixture repository (enabled ONLY via USE_FIXTURES=true).
class FixturePurchaseRepository implements PurchaseRepository {
  final Set<String> _usedIdempotencyKeys = {};

  final List<PurchaseOrderDetail> _orders = [
    const PurchaseOrderDetail(
      id: '142',
      orderNumber: 'PO-2026-0142',
      supplierId: '1',
      supplierName: 'TechSource Distribution',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      createdByName: 'Sami Mansour',
      orderDate: '2026-12-05',
      status: 'PENDING_APPROVAL',
      currency: 'USD',
      total: '24500.06',
      version: 2,
      notes: 'Q4 laptop & workstation restock',
      paymentStatus: 'UNPAID',
      items: [
        PurchaseOrderLine(
          id: '1001',
          productId: '1',
          productSku: 'SKU-1042',
          productName: 'ThinkPad E16 Laptop',
          orderedQty: '20',
          unitPrice: '920.00',
          lineTotal: '18400.00',
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: '20',
        ),
        PurchaseOrderLine(
          id: '1002',
          productId: '2',
          productSku: 'SKU-1120',
          productName: '27" IPS Monitor',
          orderedQty: '23',
          unitPrice: '265.22',
          lineTotal: '6100.06',
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: '23',
        ),
      ],
      allowedActions: ['APPROVE', 'REJECT', 'CANCEL'],
    ),
    const PurchaseOrderDetail(
      id: '140',
      orderNumber: 'PO-2026-0140',
      supplierId: '2',
      supplierName: 'Horizon Hardware',
      warehouseId: '2',
      warehouseName: 'North Depot',
      createdByName: 'Sami Mansour',
      orderDate: '2026-12-04',
      status: 'AWAITING_CONFIRMATION',
      currency: 'USD',
      total: '16400.00',
      version: 3,
      paymentStatus: 'UNPAID',
      items: [
        PurchaseOrderLine(
          id: '1003',
          productId: '3',
          productSku: 'SKU-2088',
          productName: 'USB-C Docking Station',
          orderedQty: '100',
          unitPrice: '164.00',
          lineTotal: '16400.00',
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: '100',
        ),
      ],
      allowedActions: ['CONFIRM_SUPPLIER', 'EDIT', 'UPDATE_PAYMENT', 'CANCEL'],
    ),
    const PurchaseOrderDetail(
      id: '136',
      orderNumber: 'PO-2026-0136',
      supplierId: '4',
      supplierName: 'Global Office Co.',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      createdByName: 'Sami Mansour',
      orderDate: '2026-12-01',
      expectedArrival: '2026-12-07',
      status: 'IN_TRANSIT',
      currency: 'USD',
      total: '12800.00',
      version: 4,
      paymentStatus: 'PARTIAL',
      items: [
        PurchaseOrderLine(
          id: '1004',
          productId: '1',
          productSku: 'SKU-1042',
          productName: 'ThinkPad E16 Laptop',
          orderedQty: '30',
          unitPrice: '300.00',
          lineTotal: '9000.00',
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: '30',
        ),
        PurchaseOrderLine(
          id: '1005',
          productId: '2',
          productSku: 'SKU-1120',
          productName: '27" IPS Monitor',
          orderedQty: '15',
          unitPrice: '160.00',
          lineTotal: '2400.00',
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: '15',
        ),
        PurchaseOrderLine(
          id: '1006',
          productId: '3',
          productSku: 'SKU-2088',
          productName: 'USB-C Docking Station',
          orderedQty: '20',
          unitPrice: '70.00',
          lineTotal: '1400.00',
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: '20',
        ),
      ],
      allowedActions: ['RECEIVE', 'UPDATE_PAYMENT', 'CANCEL'],
    ),
    const PurchaseOrderDetail(
      id: '130',
      orderNumber: 'PO-2026-0130',
      supplierId: '3',
      supplierName: 'Apex Packaging',
      warehouseId: '2',
      warehouseName: 'North Depot',
      createdByName: 'Sami Mansour',
      orderDate: '2026-11-25',
      status: 'DRAFT',
      currency: 'USD',
      total: '4350.00',
      version: 1,
      paymentStatus: 'UNPAID',
      items: [
        PurchaseOrderLine(
          id: '1007',
          productId: '5',
          productSku: 'SKU-4012',
          productName: 'Heavy-Duty Shipping Boxes (25 Pack)',
          orderedQty: '150',
          unitPrice: '29.00',
          lineTotal: '4350.00',
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: '150',
        ),
      ],
      allowedActions: ['EDIT', 'SUBMIT', 'CANCEL'],
    ),
  ];

  @override
  Future<PaginatedResult<PurchaseOrderDetail>> listOrders({
    int page = 0,
    int size = 20,
    String? q,
    String? warehouseId,
    String? status,
    String? sort,
  }) async {
    var list = List<PurchaseOrderDetail>.from(_orders);
    if (q != null && q.trim().isNotEmpty) {
      final needle = q.trim().toLowerCase();
      list =
          list
              .where(
                (o) =>
                    o.orderNumber.toLowerCase().contains(needle) ||
                    o.supplierName.toLowerCase().contains(needle),
              )
              .toList();
    }
    if (warehouseId != null && warehouseId.isNotEmpty) {
      list = list.where((o) => o.warehouseId == warehouseId).toList();
    }
    if (status != null && status.isNotEmpty) {
      list = list.where((o) => o.status == status).toList();
    }
    return PaginatedResult(
      items: list,
      page: page,
      size: size,
      totalElements: list.length,
      totalPages: 1,
    );
  }

  @override
  Future<PurchaseOrderDetail> getOrder(String id) async {
    return _orders.firstWhere((o) => o.id == id, orElse: () => _orders.first);
  }

  @override
  Future<PurchaseOrderDetail> createOrder({
    required String supplierId,
    required String warehouseId,
    required String orderDate,
    required List<CreatePurchaseLineInput> items,
    String? notes,
  }) async {
    double total = 0;
    final lines = <PurchaseOrderLine>[];
    for (int i = 0; i < items.length; i++) {
      final qty = double.tryParse(items[i].quantity) ?? 0;
      final unitPriceStr = items[i].unitPrice ?? '0.00';
      final price = double.tryParse(unitPriceStr) ?? 0;
      final lt = qty * price;
      total += lt;
      lines.add(
        PurchaseOrderLine(
          id: '${2000 + i}',
          productId: items[i].productId,
          productSku: 'SKU-${items[i].productId}',
          productName: 'Product #${items[i].productId}',
          orderedQty: items[i].quantity,
          unitPrice: unitPriceStr,
          lineTotal: lt.toStringAsFixed(2),
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: items[i].quantity,
        ),
      );
    }
    final created = PurchaseOrderDetail(
      id: '${_orders.length + 200}',
      orderNumber: 'PO-2026-0${_orders.length + 150}',
      supplierId: supplierId,
      supplierName: 'Supplier #$supplierId',
      warehouseId: warehouseId,
      warehouseName: 'Warehouse #$warehouseId',
      createdByName: 'Sami Mansour',
      orderDate: orderDate,
      status: 'DRAFT',
      currency: 'USD',
      total: total.toStringAsFixed(2),
      version: 1,
      notes: notes,
      paymentStatus: 'UNPAID',
      items: lines,
      allowedActions: const ['EDIT', 'SUBMIT', 'CANCEL'],
    );
    _orders.insert(0, created);
    return created;
  }

  @override
  Future<PurchaseOrderDetail> updateOrder({
    required String id,
    required int expectedVersion,
    required String supplierId,
    required String warehouseId,
    required String orderDate,
    required List<CreatePurchaseLineInput> items,
    String? notes,
  }) async {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx < 0) {
      throw const ApiFailure(
        statusCode: 404,
        code: 'NOT_FOUND',
        message: 'Purchase order not found',
      );
    }
    final old = _orders[idx];
    if (old.version != expectedVersion) {
      throw const ApiFailure(
        statusCode: 409,
        code: 'VERSION_CONFLICT',
        message: 'Reload the resource and retry',
      );
    }
    if (!const {'DRAFT', 'AWAITING_CONFIRMATION', 'CONFIRMED'}
        .contains(old.status)) {
      throw const ApiFailure(
        statusCode: 409,
        code: 'INVALID_STATE',
        message: 'Purchase order cannot be edited in its current status',
      );
    }
    double total = 0;
    final lines = <PurchaseOrderLine>[];
    for (int i = 0; i < items.length; i++) {
      final qty = double.tryParse(items[i].quantity) ?? 0;
      final unitPriceStr = items[i].unitPrice ?? '0.00';
      final price = double.tryParse(unitPriceStr) ?? 0;
      final lt = qty * price;
      total += lt;
      lines.add(
        PurchaseOrderLine(
          id: '${3000 + i}',
          productId: items[i].productId,
          productSku: 'SKU-${items[i].productId}',
          productName: 'Product #${items[i].productId}',
          orderedQty: items[i].quantity,
          unitPrice: unitPriceStr,
          lineTotal: lt.toStringAsFixed(2),
          acceptedQty: '0',
          damagedQty: '0',
          remainingQty: items[i].quantity,
        ),
      );
    }
    final trimmedNotes = (notes ?? '').trim();
    final updated = PurchaseOrderDetail(
      id: old.id,
      orderNumber: old.orderNumber,
      supplierId: supplierId,
      supplierName:
          supplierId == old.supplierId
              ? old.supplierName
              : 'Supplier #$supplierId',
      warehouseId: warehouseId,
      warehouseName:
          warehouseId == old.warehouseId
              ? old.warehouseName
              : 'Warehouse #$warehouseId',
      createdByName: old.createdByName,
      orderDate: orderDate,
      expectedArrival: null,
      status: 'DRAFT',
      currency: 'USD',
      total: total.toStringAsFixed(2),
      version: old.version + 1,
      notes: trimmedNotes.isEmpty ? null : trimmedNotes,
      supplierConfirmedAt: null,
      supplierReference: null,
      paymentStatus: old.paymentStatus,
      emailSendStatus: 'NOT_SENT',
      items: lines,
      timeline: old.timeline,
      allowedActions: const ['EDIT', 'SUBMIT', 'CANCEL'],
    );
    _orders[idx] = updated;
    return updated;
  }

  PurchaseOrderDetail _replace(
    String id,
    int expectedVersion, {
    required String status,
    String? expectedArrival,
    String? supplierReference,
    String? paymentStatus,
    List<String>? allowedActions,
  }) {
    final idx = _orders.indexWhere((o) => o.id == id);
    final old = _orders[idx];
    if (old.version != expectedVersion) {
      throw const ApiFailure(
        statusCode: 409,
        code: 'VERSION_CONFLICT',
        message: 'Reload the resource and retry',
      );
    }
    final updated = PurchaseOrderDetail(
      id: old.id,
      orderNumber: old.orderNumber,
      supplierId: old.supplierId,
      supplierName: old.supplierName,
      warehouseId: old.warehouseId,
      warehouseName: old.warehouseName,
      createdByName: old.createdByName,
      orderDate: old.orderDate,
      expectedArrival: expectedArrival ?? old.expectedArrival,
      status: status,
      currency: old.currency,
      total: old.total,
      version: old.version + 1,
      notes: old.notes,
      supplierConfirmedAt: old.supplierConfirmedAt,
      supplierReference: supplierReference ?? old.supplierReference,
      paymentStatus: paymentStatus ?? old.paymentStatus,
      items: old.items,
      timeline: old.timeline,
      allowedActions: allowedActions ?? old.allowedActions,
    );
    _orders[idx] = updated;
    return updated;
  }

  @override
  Future<PurchaseOrderDetail> submitOrder(
    String id,
    int expectedVersion,
  ) async => _replace(
    id,
    expectedVersion,
    status: 'PENDING_APPROVAL',
    allowedActions: const ['APPROVE', 'REJECT', 'CANCEL'],
  );

  @override
  Future<PurchaseOrderDetail> approveOrder(
    String id,
    int expectedVersion,
  ) async => _replace(
    id,
    expectedVersion,
    status: 'AWAITING_CONFIRMATION',
    allowedActions: const [
      'CONFIRM_SUPPLIER',
      'EDIT',
      'UPDATE_PAYMENT',
      'CANCEL',
    ],
  );

  @override
  Future<PurchaseOrderDetail> rejectOrder(
    String id,
    int expectedVersion,
    String reason,
  ) async => _replace(
    id,
    expectedVersion,
    status: 'REJECTED',
    allowedActions: const ['REVISE', 'CANCEL'],
  );

  @override
  Future<PurchaseOrderDetail> reviseOrder(
    String id,
    int expectedVersion,
  ) async => _replace(
    id,
    expectedVersion,
    status: 'DRAFT',
    allowedActions: const ['EDIT', 'SUBMIT', 'CANCEL'],
  );

  @override
  Future<PurchaseOrderDetail> confirmSupplier({
    required String id,
    required int expectedVersion,
    required String expectedArrival,
    String? supplierReference,
    String? notes,
  }) async => _replace(
    id,
    expectedVersion,
    status: 'CONFIRMED',
    expectedArrival: expectedArrival,
    supplierReference: supplierReference,
    allowedActions: const [
      'MARK_IN_TRANSIT',
      'EDIT',
      'RECEIVE',
      'UPDATE_PAYMENT',
      'CANCEL',
    ],
  );

  @override
  Future<PurchaseOrderDetail> markInTransit(
    String id,
    int expectedVersion,
  ) async => _replace(
    id,
    expectedVersion,
    status: 'IN_TRANSIT',
    allowedActions: const ['RECEIVE', 'UPDATE_PAYMENT'],
  );

  @override
  Future<PurchaseOrderDetail> cancelOrder(
    String id,
    int expectedVersion,
    String reason,
  ) async => _replace(
    id,
    expectedVersion,
    status: 'CANCELLED',
    allowedActions: const [],
  );

  @override
  Future<PurchaseOrderDetail> updatePayment({
    required String id,
    required int expectedVersion,
    required String paymentStatus,
    String? notes,
  }) async {
    final current = await getOrder(id);
    return _replace(
      id,
      expectedVersion,
      status: current.status,
      paymentStatus: paymentStatus,
    );
  }

  @override
  Future<List<PurchaseReceiptSummary>> listReceipts(String orderId) async =>
      const [];

  @override
  Future<List<PurchaseCorrespondenceItem>> listCorrespondence(
    String orderId,
  ) async => const [];

  @override
  Future<ExchangeRateQuote> getExchangeRate({
    required String base,
    String quote = 'USD',
  }) async {
    final b = base.trim().toUpperCase();
    final q = quote.trim().toUpperCase();
    if (b == q) {
      return ExchangeRateQuote(
        base: b,
        quote: q,
        rate: '1',
        date: '2026-12-29',
        source: 'IDENTITY',
      );
    }
    const fixtureRates = <String, String>{
      'EUR': '1.0850',
      'ILS': '0.2750',
      'GBP': '1.2650',
      'JOD': '1.4104',
    };
    return ExchangeRateQuote(
      base: b,
      quote: q,
      rate: fixtureRates[b] ?? '1.0000',
      date: '2026-12-29',
      source: 'Frankfurter',
    );
  }

  @override
  Future<PurchaseOrderDetail> receiveGoods({
    required String orderId,
    required int expectedVersion,
    required List<ReceiptLineInput> items,
    String? idempotencyKey,
  }) async {
    if (idempotencyKey != null &&
        _usedIdempotencyKeys.contains(idempotencyKey)) {
      return getOrder(orderId);
    }
    if (idempotencyKey != null) _usedIdempotencyKeys.add(idempotencyKey);
    return _replace(
      orderId,
      expectedVersion,
      status: 'RECEIVED',
      allowedActions: const ['UPDATE_PAYMENT'],
    );
  }
}

final purchaseRepositoryProvider = Provider<PurchaseRepository>((ref) {
  return RemotePurchaseRepository(ref.watch(apiClientProvider));
});
