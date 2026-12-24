import '../../../core/auth/user_profile.dart';

class DashboardMetric {
  const DashboardMetric({
    required this.key,
    required this.value,
    required this.label,
    this.unit,
    this.currency,
  });

  final String key;
  final Object? value;
  final String label;
  final String? unit;
  final String? currency;

  factory DashboardMetric.fromJson(Map<String, dynamic> json) {
    return DashboardMetric(
      key: (json['key'] ?? '').toString(),
      value: json['value'],
      label: (json['label'] ?? '').toString(),
      unit: json['unit']?.toString(),
      currency: json['currency']?.toString(),
    );
  }
}

class DashboardPurchaseRow {
  const DashboardPurchaseRow({
    required this.id,
    required this.orderNumber,
    required this.supplierName,
    required this.warehouseName,
    required this.requestedBy,
    required this.total,
    required this.status,
    this.expectedArrival,
    this.isOverdue = false,
  });

  final String id;
  final String orderNumber;
  final String supplierName;
  final String warehouseName;
  final String requestedBy;
  final String total;
  final String status;
  final String? expectedArrival;
  final bool isOverdue;

  factory DashboardPurchaseRow.fromJson(Map<String, dynamic> json) {
    final supplier = json['supplier'];
    final warehouse = json['warehouse'];
    final createdBy = json['createdBy'];
    final eta = json['expectedArrival']?.toString();
    final etaDate = eta != null ? DateTime.tryParse(eta) : null;
    final overdue = etaDate != null && etaDate.isBefore(DateTime.now().toUtc());
    return DashboardPurchaseRow(
      id: (json['id'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? '').toString(),
      supplierName:
          supplier is Map
              ? (supplier['name'] ?? '').toString()
              : (json['supplierName'] ?? '').toString(),
      warehouseName:
          warehouse is Map
              ? (warehouse['name'] ?? '').toString()
              : (json['warehouseName'] ?? '').toString(),
      requestedBy:
          createdBy is Map
              ? (createdBy['name'] ?? '').toString()
              : (json['requestedBy'] ?? '').toString(),
      total: (json['total'] ?? '0').toString(),
      status: (json['status'] ?? '').toString(),
      expectedArrival: eta,
      isOverdue: overdue,
    );
  }
}

class DashboardLowStockRow {
  const DashboardLowStockRow({
    required this.productId,
    required this.sku,
    required this.productName,
    required this.warehouseName,
    required this.available,
    required this.incoming,
    required this.threshold,
    required this.stockStatus,
  });

  final String productId;
  final String sku;
  final String productName;
  final String warehouseName;
  final String available;
  final String incoming;
  final String threshold;
  final String stockStatus;

  factory DashboardLowStockRow.fromJson(Map<String, dynamic> json) {
    return DashboardLowStockRow(
      productId: (json['productId'] ?? '').toString(),
      sku: (json['sku'] ?? '').toString(),
      productName: (json['productName'] ?? '').toString(),
      warehouseName: (json['warehouseName'] ?? '').toString(),
      available: (json['available'] ?? '0').toString(),
      incoming: (json['incoming'] ?? '0').toString(),
      threshold: (json['lowStockThreshold'] ?? '0').toString(),
      stockStatus: (json['stockStatus'] ?? 'LOW_STOCK').toString(),
    );
  }
}

class DashboardActivityRow {
  const DashboardActivityRow({
    required this.timestamp,
    required this.actorName,
    required this.action,
    required this.referenceNumber,
    required this.warehouseName,
  });

  final String timestamp;
  final String actorName;
  final String action;
  final String referenceNumber;
  final String warehouseName;

  factory DashboardActivityRow.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'];
    return DashboardActivityRow(
      timestamp: (json['timestamp'] ?? '').toString(),
      actorName:
          actor is Map
              ? (actor['name'] ?? 'System').toString()
              : (json['actorName'] ?? 'System').toString(),
      action: (json['action'] ?? '').toString(),
      referenceNumber: (json['referenceNumber'] ?? '—').toString(),
      warehouseName:
          (json['warehouseName'] ?? json['warehouseId'] ?? '—').toString(),
    );
  }
}

class DashboardSalesRow {
  const DashboardSalesRow({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.warehouseName,
    required this.reservedQty,
    required this.total,
    required this.status,
    this.deliveredDate,
  });

  final String id;
  final String orderNumber;
  final String customerName;
  final String warehouseName;
  final String reservedQty;
  final String total;
  final String status;
  final String? deliveredDate;

  factory DashboardSalesRow.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'];
    final warehouse = json['warehouse'];
    return DashboardSalesRow(
      id: (json['id'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? '').toString(),
      customerName:
          customer is Map
              ? (customer['name'] ?? '').toString()
              : (json['customerName'] ?? '').toString(),
      warehouseName:
          warehouse is Map
              ? (warehouse['name'] ?? '').toString()
              : (json['warehouseName'] ?? '').toString(),
      reservedQty: (json['reservedQuantity'] ?? '0').toString(),
      total: (json['total'] ?? '0').toString(),
      status: (json['status'] ?? '').toString(),
      deliveredDate: json['deliveredAt']?.toString(),
    );
  }
}

class DashboardShipmentRow {
  const DashboardShipmentRow({
    required this.id,
    required this.shipmentNumber,
    required this.salesOrderNumber,
    required this.warehouseName,
    required this.customerName,
    required this.status,
    this.dispatchedAt,
  });

  final String id;
  final String shipmentNumber;
  final String salesOrderNumber;
  final String warehouseName;
  final String customerName;
  final String status;
  final String? dispatchedAt;

  factory DashboardShipmentRow.fromJson(Map<String, dynamic> json) {
    final warehouse = json['warehouse'];
    final customer = json['customer'];
    return DashboardShipmentRow(
      id: (json['id'] ?? '').toString(),
      shipmentNumber: (json['shipmentNumber'] ?? '').toString(),
      salesOrderNumber: (json['orderNumber'] ?? '').toString(),
      warehouseName:
          warehouse is Map
              ? (warehouse['name'] ?? '').toString()
              : (json['warehouseName'] ?? '').toString(),
      customerName:
          customer is Map
              ? (customer['name'] ?? '').toString()
              : (json['customerName'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      dispatchedAt: json['dispatchedAt']?.toString(),
    );
  }
}

class DashboardPayload {
  const DashboardPayload({
    required this.role,
    required this.period,
    required this.metrics,
    this.pendingApprovals = const [],
    this.openPurchaseOrders = const [],
    this.deliveries = const [],
    this.incomingAwaitingReceipt = const [],
    this.ordersToPrepare = const [],
    this.openSalesOrders = const [],
    this.completedSalesOrders = const [],
    this.activeShipments = const [],
    this.lowStockAlerts = const [],
    this.recentActivity = const [],
  });

  final UserRole role;
  final String period;
  final List<DashboardMetric> metrics;
  final List<DashboardPurchaseRow> pendingApprovals;
  final List<DashboardPurchaseRow> openPurchaseOrders;
  final List<DashboardPurchaseRow> deliveries;
  final List<DashboardPurchaseRow> incomingAwaitingReceipt;
  final List<DashboardSalesRow> ordersToPrepare;
  final List<DashboardSalesRow> openSalesOrders;
  final List<DashboardSalesRow> completedSalesOrders;
  final List<DashboardShipmentRow> activeShipments;
  final List<DashboardLowStockRow> lowStockAlerts;
  final List<DashboardActivityRow> recentActivity;

  DashboardMetric? metricByKey(String key) {
    for (final m in metrics) {
      if (m.key == key) return m;
    }
    return null;
  }

  factory DashboardPayload.fromJson(Map<String, dynamic> json) {
    final rawMetrics = json['metrics'];
    final tables =
        json['tables'] is Map
            ? Map<String, dynamic>.from(json['tables'] as Map)
            : const <String, dynamic>{};
    final rawAlerts = json['alerts'];

    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) mapper) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => mapper(Map<String, dynamic>.from(e)))
          .toList();
    }

    return DashboardPayload(
      role: UserRole.fromApi(json['role']?.toString()),
      period: (json['period'] ?? 'MONTH').toString(),
      metrics: parseList(rawMetrics, DashboardMetric.fromJson),
      pendingApprovals: parseList(
        tables['pendingApprovals'],
        DashboardPurchaseRow.fromJson,
      ),
      openPurchaseOrders: parseList(
        tables['openPurchaseOrders'],
        DashboardPurchaseRow.fromJson,
      ),
      deliveries: parseList(
        tables['deliveries'],
        DashboardPurchaseRow.fromJson,
      ),
      incomingAwaitingReceipt: parseList(
        tables['incomingAwaitingReceipt'],
        DashboardPurchaseRow.fromJson,
      ),
      ordersToPrepare: parseList(
        tables['ordersToPrepare'],
        DashboardSalesRow.fromJson,
      ),
      openSalesOrders: parseList(
        tables['openSalesOrders'],
        DashboardSalesRow.fromJson,
      ),
      completedSalesOrders: parseList(
        tables['recentCompletedOrders'] ?? tables['completedSalesOrders'],
        DashboardSalesRow.fromJson,
      ),
      activeShipments: parseList(
        tables['activeShipments'] ?? tables['shipmentsAwaitingDelivery'],
        DashboardShipmentRow.fromJson,
      ),
      lowStockAlerts: parseList(
        tables['lowStock'] ?? tables['lowStockAlerts'] ?? rawAlerts,
        DashboardLowStockRow.fromJson,
      ),
      recentActivity: parseList(
        tables['recentActivity'],
        DashboardActivityRow.fromJson,
      ),
    );
  }
}
