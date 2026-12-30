import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';
import '../../dashboard/data/dashboard_models.dart';

class WarehouseItem {
  const WarehouseItem({
    required this.id,
    required this.name,
    required this.address,
    required this.status,
    required this.code,
    this.version = 0,
  });

  final String id;
  final String name;
  final String address;
  final String status; // ACTIVE | INACTIVE
  final String code;
  final int version;

  factory WarehouseItem.fromJson(Map<String, dynamic> json) {
    return WarehouseItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      code: (json['code'] ?? '').toString(),
      version:
          json['version'] is int
              ? json['version'] as int
              : int.tryParse('${json['version'] ?? 0}') ?? 0,
    );
  }
}

class WarehouseInventoryRow {
  const WarehouseInventoryRow({
    required this.productId,
    required this.sku,
    required this.productName,
    required this.unit,
    required this.usablePhysical,
    required this.reserved,
    required this.available,
    required this.incoming,
    required this.stockStatus,
  });

  final String productId;
  final String sku;
  final String productName;
  final String unit;
  final String usablePhysical;
  final String reserved;
  final String available;
  final String incoming;
  final String stockStatus;

  factory WarehouseInventoryRow.fromJson(Map<String, dynamic> json) {
    return WarehouseInventoryRow(
      productId: (json['productId'] ?? '').toString(),
      sku: (json['sku'] ?? '').toString(),
      productName: (json['productName'] ?? '').toString(),
      unit: (json['unit'] ?? '').toString(),
      usablePhysical: (json['usablePhysical'] ?? '0').toString(),
      reserved: (json['reserved'] ?? '0').toString(),
      available: (json['available'] ?? '0').toString(),
      incoming: (json['incoming'] ?? '0').toString(),
      stockStatus: (json['stockStatus'] ?? 'IN_STOCK').toString(),
    );
  }
}

abstract class WarehouseRepository {
  Future<PaginatedResult<WarehouseItem>> listWarehouses({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  });

  Future<WarehouseItem> getWarehouse(String id);

  Future<WarehouseItem> saveWarehouse({
    String? id,
    int? expectedVersion,
    required String name,
    required String address,
    required String status,
    String? code,
  });

  Future<List<WarehouseInventoryRow>> listWarehouseInventory(
    String warehouseId,
  );
  Future<List<DashboardPurchaseRow>> listWarehouseIncoming(String warehouseId);
  Future<List<UserProfile>> listWarehouseEmployees(String warehouseId);
  Future<List<UserProfile>> listAllEmployees();
  Future<UserProfile> assignEmployeeWarehouses({
    required String employeeId,
    required List<String> warehouseIds,
    required int expectedVersion,
  });
}

class RemoteWarehouseRepository implements WarehouseRepository {
  RemoteWarehouseRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<WarehouseItem>> listWarehouses({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/warehouses',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, WarehouseItem.fromJson);
  }

  @override
  Future<WarehouseItem> getWarehouse(String id) async {
    final data = await _client.get('/api/v1/warehouses/$id');
    return WarehouseItem.fromJson(data);
  }

  @override
  Future<WarehouseItem> saveWarehouse({
    String? id,
    int? expectedVersion,
    required String name,
    required String address,
    required String status,
    String? code,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'address': address.trim(),
      'status': status,
      if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
      if (id != null && expectedVersion != null)
        'expectedVersion': expectedVersion,
    };
    final data =
        id == null
            ? await _client.post('/api/v1/warehouses', data: payload)
            : await _client.patch('/api/v1/warehouses/$id', data: payload);
    return WarehouseItem.fromJson(data);
  }

  @override
  Future<List<WarehouseInventoryRow>> listWarehouseInventory(
    String warehouseId,
  ) async {
    final data = await _client.get(
      '/api/v1/inventory',
      queryParameters: {'warehouseId': warehouseId, 'size': 50},
    );
    return PaginatedResult.fromJson(data, WarehouseInventoryRow.fromJson).items;
  }

  @override
  Future<List<DashboardPurchaseRow>> listWarehouseIncoming(
    String warehouseId,
  ) async {
    final data = await _client.get(
      '/api/v1/purchase-orders',
      queryParameters: {
        'warehouseId': warehouseId,
        'incoming': 'true',
        'size': 20,
      },
    );
    return PaginatedResult.fromJson(data, DashboardPurchaseRow.fromJson).items;
  }

  @override
  Future<List<UserProfile>> listWarehouseEmployees(String warehouseId) async {
    final data = await _client.get(
      '/api/v1/warehouses/$warehouseId/employees',
      queryParameters: {'size': 50},
    );
    return PaginatedResult.fromJson(data, UserProfile.fromJson).items;
  }

  @override
  Future<List<UserProfile>> listAllEmployees() async {
    final data = await _client.get(
      '/api/v1/employees',
      queryParameters: {'size': 100},
    );
    return PaginatedResult.fromJson(data, UserProfile.fromJson).items;
  }

  @override
  Future<UserProfile> assignEmployeeWarehouses({
    required String employeeId,
    required List<String> warehouseIds,
    required int expectedVersion,
  }) async {
    final data = await _client.put(
      '/api/v1/employees/$employeeId/warehouses',
      data: {'warehouseIds': warehouseIds, 'expectedVersion': expectedVersion},
    );
    return UserProfile.fromJson(data);
  }
}

class FixtureWarehouseRepository implements WarehouseRepository {
  final List<WarehouseItem> _warehouses = [
    const WarehouseItem(
      id: '1',
      name: 'Central Hub',
      address: 'Industrial District, Plot 14, Block B',
      status: 'ACTIVE',
      code: 'WH-001',
      version: 1,
    ),
    const WarehouseItem(
      id: '2',
      name: 'North Depot',
      address: 'Northern Logistics Park, Gate 3',
      status: 'ACTIVE',
      code: 'WH-002',
      version: 1,
    ),
    const WarehouseItem(
      id: '3',
      name: 'East Warehouse',
      address: 'Eastern Port Road, Unit 9',
      status: 'ACTIVE',
      code: 'WH-003',
      version: 1,
    ),
    const WarehouseItem(
      id: '4',
      name: 'South Annex',
      address: 'Southern Trade Zone, Building 2',
      status: 'ACTIVE',
      code: 'WH-004',
      version: 1,
    ),
  ];

  final List<UserProfile> _employees = [
    const UserProfile(
      id: '3',
      fullName: 'Omar Farooq',
      email: 'omar.farooq@scwms.example',
      role: UserRole.wo,
      status: 'ACTIVE',
      warehouseIds: ['1', '2'],
      warehouses: [
        WarehouseRef(id: '1', name: 'Central Hub', code: 'WH-001'),
        WarehouseRef(id: '2', name: 'North Depot', code: 'WH-002'),
      ],
      permissions: [],
      mustChangePassword: false,
      version: 1,
    ),
    const UserProfile(
      id: '6',
      fullName: 'Tariq Zaid',
      email: 'tariq.zaid@scwms.example',
      role: UserRole.wo,
      status: 'ACTIVE',
      warehouseIds: ['1', '3'],
      warehouses: [
        WarehouseRef(id: '1', name: 'Central Hub', code: 'WH-001'),
        WarehouseRef(id: '3', name: 'East Warehouse', code: 'WH-003'),
      ],
      permissions: [],
      mustChangePassword: false,
      version: 1,
    ),
  ];

  @override
  Future<PaginatedResult<WarehouseItem>> listWarehouses({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  }) async {
    var list = List<WarehouseItem>.from(_warehouses);
    if (q != null && q.trim().isNotEmpty) {
      final needle = q.trim().toLowerCase();
      list =
          list
              .where(
                (w) =>
                    w.name.toLowerCase().contains(needle) ||
                    w.address.toLowerCase().contains(needle) ||
                    w.code.toLowerCase().contains(needle),
              )
              .toList();
    }
    if (status != null && status.isNotEmpty) {
      list = list.where((w) => w.status == status).toList();
    }
    if (sort == 'name,asc') {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (sort == 'name,desc') {
      list.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
    } else if (sort == 'code,asc') {
      list.sort((a, b) => a.code.toLowerCase().compareTo(b.code.toLowerCase()));
    } else if (sort == 'code,desc') {
      list.sort((a, b) => b.code.toLowerCase().compareTo(a.code.toLowerCase()));
    } else if (sort == 'status,asc') {
      list.sort((a, b) => a.status.compareTo(b.status));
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
  Future<WarehouseItem> getWarehouse(String id) async {
    return _warehouses.firstWhere(
      (w) => w.id == id,
      orElse: () => _warehouses.first,
    );
  }

  @override
  Future<WarehouseItem> saveWarehouse({
    String? id,
    int? expectedVersion,
    required String name,
    required String address,
    required String status,
    String? code,
  }) async {
    final item = WarehouseItem(
      id: id ?? '${_warehouses.length + 10}',
      name: name.trim(),
      address: address.trim(),
      status: status,
      code:
          (code == null || code.trim().isEmpty)
              ? 'WH-0${_warehouses.length + 1}'
              : code.trim(),
      version: (expectedVersion ?? 0) + 1,
    );
    final idx = _warehouses.indexWhere((w) => w.id == item.id);
    if (idx >= 0) {
      _warehouses[idx] = item;
    } else {
      _warehouses.add(item);
    }
    return item;
  }

  @override
  Future<List<WarehouseInventoryRow>> listWarehouseInventory(
    String warehouseId,
  ) async {
    return const [
      WarehouseInventoryRow(
        productId: '1',
        sku: 'SKU-1042',
        productName: 'ThinkPad E16 Laptop',
        unit: 'Piece',
        usablePhysical: '60',
        reserved: '12',
        available: '48',
        incoming: '120',
        stockStatus: 'IN_STOCK',
      ),
      WarehouseInventoryRow(
        productId: '2',
        sku: 'SKU-1120',
        productName: '27" IPS Monitor',
        unit: 'Piece',
        usablePhysical: '10',
        reserved: '4',
        available: '6',
        incoming: '12',
        stockStatus: 'LOW_STOCK',
      ),
    ];
  }

  @override
  Future<List<DashboardPurchaseRow>> listWarehouseIncoming(
    String warehouseId,
  ) async {
    return const [
      DashboardPurchaseRow(
        id: '136',
        orderNumber: 'PO-2026-0136',
        supplierName: 'Global Office Co.',
        warehouseName: 'Central Hub',
        requestedBy: 'Sami Mansour',
        expectedArrival: '2026-12-07',
        total: '12800.00',
        status: 'CONFIRMED_IN_TRANSIT',
      ),
      DashboardPurchaseRow(
        id: '133',
        orderNumber: 'PO-2026-0133',
        supplierName: 'Apex Packaging',
        warehouseName: 'Central Hub',
        requestedBy: 'Sami Mansour',
        expectedArrival: '2026-12-03',
        total: '9200.00',
        status: 'PARTIALLY_RECEIVED',
      ),
    ];
  }

  @override
  Future<List<UserProfile>> listWarehouseEmployees(String warehouseId) async {
    return _employees
        .where((e) => e.warehouseIds.contains(warehouseId))
        .toList();
  }

  @override
  Future<List<UserProfile>> listAllEmployees() async => List.from(_employees);

  @override
  Future<UserProfile> assignEmployeeWarehouses({
    required String employeeId,
    required List<String> warehouseIds,
    required int expectedVersion,
  }) async {
    final idx = _employees.indexWhere((e) => e.id == employeeId);
    if (idx < 0) return _employees.first;
    final old = _employees[idx];
    final refs =
        _warehouses
            .where((w) => warehouseIds.contains(w.id))
            .map((w) => WarehouseRef(id: w.id, name: w.name, code: w.code))
            .toList();
    final updated = UserProfile(
      id: old.id,
      fullName: old.fullName,
      email: old.email,
      role: old.role,
      status: old.status,
      warehouseIds: warehouseIds,
      warehouses: refs,
      permissions: old.permissions,
      mustChangePassword: old.mustChangePassword,
      version: expectedVersion + 1,
    );
    _employees[idx] = updated;
    return updated;
  }
}

final warehouseRepositoryProvider = Provider<WarehouseRepository>((ref) {
  return RemoteWarehouseRepository(ref.watch(apiClientProvider));
});
