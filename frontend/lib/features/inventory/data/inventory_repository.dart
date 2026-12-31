import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';

class InventoryListItem {
  const InventoryListItem({
    required this.productId,
    required this.sku,
    required this.productName,
    required this.unit,
    required this.warehouseId,
    required this.warehouseName,
    required this.usablePhysical,
    required this.reserved,
    required this.available,
    required this.incoming,
    required this.damaged,
    required this.lowStockThreshold,
    required this.stockStatus,
  });

  final String productId;
  final String sku;
  final String productName;
  final String unit;
  final String warehouseId;
  final String warehouseName;
  final String usablePhysical;
  final String reserved;
  final String available;
  final String incoming;
  final String damaged;
  final String lowStockThreshold;
  final String stockStatus;

  factory InventoryListItem.fromJson(Map<String, dynamic> json) {
    return InventoryListItem(
      productId: (json['productId'] ?? '').toString(),
      sku: (json['sku'] ?? '').toString(),
      productName: (json['productName'] ?? '').toString(),
      unit: (json['unit'] ?? '').toString(),
      warehouseId: (json['warehouseId'] ?? '').toString(),
      warehouseName: (json['warehouseName'] ?? '').toString(),
      usablePhysical: (json['usablePhysical'] ?? '0').toString(),
      reserved: (json['reserved'] ?? '0').toString(),
      available: (json['available'] ?? '0').toString(),
      incoming: (json['incoming'] ?? '0').toString(),
      damaged: (json['damaged'] ?? '0').toString(),
      lowStockThreshold: (json['lowStockThreshold'] ?? '0').toString(),
      stockStatus: (json['stockStatus'] ?? 'IN_STOCK').toString(),
    );
  }
}

class StockMovementItem {
  const StockMovementItem({
    required this.id,
    required this.timestamp,
    required this.type,
    required this.productName,
    required this.productSku,
    required this.warehouseName,
    required this.quantity,
    required this.referenceNumber,
    required this.performedBy,
  });

  final String id;
  final String timestamp;
  final String type;
  final String productName;
  final String productSku;
  final String warehouseName;
  final String quantity;
  final String referenceNumber;
  final String performedBy;

  factory StockMovementItem.fromJson(Map<String, dynamic> json) {
    final prod = json['product'];
    final wh = json['warehouse'];
    final by = json['performedBy'];
    return StockMovementItem(
      id: (json['id'] ?? '').toString(),
      timestamp: (json['timestamp'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      productName: prod is Map ? (prod['name'] ?? '').toString() : '',
      productSku:
          prod is Map ? (prod['code'] ?? prod['sku'] ?? '').toString() : '',
      warehouseName: wh is Map ? (wh['name'] ?? '').toString() : '',
      quantity: (json['quantity'] ?? '0').toString(),
      referenceNumber: (json['referenceNumber'] ?? '—').toString(),
      performedBy: by is Map ? (by['name'] ?? '').toString() : '',
    );
  }
}

abstract class InventoryRepository {
  Future<PaginatedResult<InventoryListItem>> listInventory({
    int page = 0,
    int size = 20,
    String? q,
    String? warehouseId,
    String? stockStatus,
    String? sort,
  });

  Future<PaginatedResult<StockMovementItem>> listMovements({
    int page = 0,
    int size = 20,
    String? warehouseId,
    String? type,
    String? reference,
    String? sort,
  });
}

class RemoteInventoryRepository implements InventoryRepository {
  RemoteInventoryRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<InventoryListItem>> listInventory({
    int page = 0,
    int size = 20,
    String? q,
    String? warehouseId,
    String? stockStatus,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/inventory',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (warehouseId != null && warehouseId.isNotEmpty)
          'warehouseId': warehouseId,
        if (stockStatus != null && stockStatus.isNotEmpty)
          'stockStatus': stockStatus,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, InventoryListItem.fromJson);
  }

  @override
  Future<PaginatedResult<StockMovementItem>> listMovements({
    int page = 0,
    int size = 20,
    String? warehouseId,
    String? type,
    String? reference,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/inventory/movements',
      queryParameters: {
        'page': page,
        'size': size,
        if (warehouseId != null && warehouseId.isNotEmpty)
          'warehouseId': warehouseId,
        if (type != null && type.isNotEmpty) 'type': type,
        if (reference != null && reference.trim().isNotEmpty)
          'reference': reference.trim(),
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, StockMovementItem.fromJson);
  }
}

class FixtureInventoryRepository implements InventoryRepository {
  static const List<InventoryListItem> _rows = [
    InventoryListItem(
      productId: '1',
      sku: 'SKU-1042',
      productName: 'ThinkPad E16 Laptop',
      unit: 'Piece',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      usablePhysical: '100',
      reserved: '20',
      available: '80',
      incoming: '200',
      damaged: '2',
      lowStockThreshold: '15',
      stockStatus: 'IN_STOCK',
    ),
    InventoryListItem(
      productId: '2',
      sku: 'SKU-1120',
      productName: '27" IPS Monitor',
      unit: 'Piece',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      usablePhysical: '14',
      reserved: '8',
      available: '6',
      incoming: '15',
      damaged: '0',
      lowStockThreshold: '15',
      stockStatus: 'LOW_STOCK',
    ),
    InventoryListItem(
      productId: '3',
      sku: 'SKU-2088',
      productName: 'USB-C Docking Station',
      unit: 'Piece',
      warehouseId: '2',
      warehouseName: 'North Depot',
      usablePhysical: '5',
      reserved: '5',
      available: '0',
      incoming: '0',
      damaged: '0',
      lowStockThreshold: '20',
      stockStatus: 'OUT_OF_STOCK',
    ),
    InventoryListItem(
      productId: '4',
      sku: 'SKU-3105',
      productName: 'Thermal Label Printer',
      unit: 'Unit',
      warehouseId: '1',
      warehouseName: 'Central Hub',
      usablePhysical: '6',
      reserved: '2',
      available: '4',
      incoming: '10',
      damaged: '0',
      lowStockThreshold: '10',
      stockStatus: 'LOW_STOCK',
    ),
  ];

  static const List<StockMovementItem> _movements = [
    StockMovementItem(
      id: '1',
      timestamp: '2026-12-05T11:10:00Z',
      type: 'PURCHASE_RECEIPT',
      productName: 'ThinkPad E16 Laptop',
      productSku: 'SKU-1042',
      warehouseName: 'Central Hub',
      quantity: '+30',
      referenceNumber: 'PO-2026-0134',
      performedBy: 'Omar Farooq',
    ),
    StockMovementItem(
      id: '2',
      timestamp: '2026-12-05T09:35:00Z',
      type: 'RESERVE',
      productName: 'ThinkPad E16 Laptop',
      productSku: 'SKU-1042',
      warehouseName: 'Central Hub',
      quantity: '-18',
      referenceNumber: 'SO-2026-0319',
      performedBy: 'Nadia Kareem',
    ),
    StockMovementItem(
      id: '3',
      timestamp: '2026-12-04T16:50:00Z',
      type: 'SALE_DISPATCH',
      productName: '27" IPS Monitor',
      productSku: 'SKU-1120',
      warehouseName: 'Central Hub',
      quantity: '-12',
      referenceNumber: 'SO-2026-0309',
      performedBy: 'Tariq Zaid',
    ),
    StockMovementItem(
      id: '4',
      timestamp: '2026-12-04T14:22:00Z',
      type: 'RELEASE',
      productName: 'USB-C Docking Station',
      productSku: 'SKU-2088',
      warehouseName: 'North Depot',
      quantity: '+5',
      referenceNumber: 'SO-2026-0310',
      performedBy: 'Nadia Kareem',
    ),
  ];

  @override
  Future<PaginatedResult<InventoryListItem>> listInventory({
    int page = 0,
    int size = 20,
    String? q,
    String? warehouseId,
    String? stockStatus,
    String? sort,
  }) async {
    var list = List<InventoryListItem>.from(_rows);
    if (q != null && q.trim().isNotEmpty) {
      final needle = q.trim().toLowerCase();
      list =
          list
              .where(
                (r) =>
                    r.sku.toLowerCase().contains(needle) ||
                    r.productName.toLowerCase().contains(needle),
              )
              .toList();
    }
    if (warehouseId != null && warehouseId.isNotEmpty) {
      list = list.where((r) => r.warehouseId == warehouseId).toList();
    }
    if (stockStatus != null && stockStatus.isNotEmpty) {
      list = list.where((r) => r.stockStatus == stockStatus).toList();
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
  Future<PaginatedResult<StockMovementItem>> listMovements({
    int page = 0,
    int size = 20,
    String? warehouseId,
    String? type,
    String? reference,
    String? sort,
  }) async {
    var list = List<StockMovementItem>.from(_movements);
    if (type != null && type.isNotEmpty) {
      list = list.where((m) => m.type == type).toList();
    }
    if (reference != null && reference.trim().isNotEmpty) {
      final needle = reference.trim().toLowerCase();
      list =
          list
              .where((m) => m.referenceNumber.toLowerCase().contains(needle))
              .toList();
    }
    if (sort == 'at,asc') {
      list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    } else if (sort == 'type,asc') {
      list.sort((a, b) => a.type.compareTo(b.type));
    } else if (sort == 'type,desc') {
      list.sort((a, b) => b.type.compareTo(a.type));
    }
    return PaginatedResult(
      items: list,
      page: page,
      size: size,
      totalElements: list.length,
      totalPages: 1,
    );
  }
}

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return RemoteInventoryRepository(ref.watch(apiClientProvider));
});
