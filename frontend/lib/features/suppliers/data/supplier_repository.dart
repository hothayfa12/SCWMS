import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';
import '../../catalog/data/catalog_models.dart';
import '../../dashboard/data/dashboard_models.dart';

class SupplierItem {
  const SupplierItem({
    required this.id,
    required this.name,
    required this.contactPerson,
    required this.email,
    required this.phone,
    required this.status,
    this.address,
    this.notes,
    this.version = 0,
  });

  final String id;
  final String name;
  final String contactPerson;
  final String email;
  final String phone;
  final String status; // ACTIVE | INACTIVE
  final String? address;
  final String? notes;
  final int version;

  factory SupplierItem.fromJson(Map<String, dynamic> json) {
    return SupplierItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      contactPerson: (json['contactPerson'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      address: json['address']?.toString(),
      notes: json['notes']?.toString(),
      version:
          json['version'] is int
              ? json['version'] as int
              : int.tryParse('${json['version'] ?? 0}') ?? 0,
    );
  }
}

abstract class SupplierRepository {
  Future<PaginatedResult<SupplierItem>> listSuppliers({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  });

  Future<SupplierItem> getSupplier(String id);

  Future<SupplierItem> saveSupplier({
    String? id,
    int? expectedVersion,
    required String name,
    required String contactPerson,
    required String email,
    required String phone,
    required String status,
    String? address,
    String? notes,
  });

  Future<List<ProductSupplierOffer>> listSupplierOffers(String supplierId);

  Future<ProductSupplierOffer> saveOffer({
    required String supplierId,
    String? linkId,
    required String productId,
    required String unitPrice,
    required String currency,
    required int leadTimeDays,
  });

  Future<void> deleteOffer({
    required String supplierId,
    required String linkId,
  });

  Future<List<DashboardPurchaseRow>> listSupplierPurchaseOrders(
    String supplierId,
  );
}

class RemoteSupplierRepository implements SupplierRepository {
  RemoteSupplierRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<SupplierItem>> listSuppliers({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/suppliers',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, SupplierItem.fromJson);
  }

  @override
  Future<SupplierItem> getSupplier(String id) async {
    final data = await _client.get('/api/v1/suppliers/$id');
    return SupplierItem.fromJson(data);
  }

  @override
  Future<SupplierItem> saveSupplier({
    String? id,
    int? expectedVersion,
    required String name,
    required String contactPerson,
    required String email,
    required String phone,
    required String status,
    String? address,
    String? notes,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'contactPerson': contactPerson.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'status': status,
      if (address != null && address.trim().isNotEmpty)
        'address': address.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (id != null && expectedVersion != null)
        'expectedVersion': expectedVersion,
    };
    final data =
        id == null
            ? await _client.post('/api/v1/suppliers', data: payload)
            : await _client.patch('/api/v1/suppliers/$id', data: payload);
    return SupplierItem.fromJson(data);
  }

  @override
  Future<List<ProductSupplierOffer>> listSupplierOffers(
    String supplierId,
  ) async {
    final data = await _client.get(
      '/api/v1/suppliers/$supplierId/products',
      queryParameters: {'size': 50},
    );
    return PaginatedResult.fromJson(data, ProductSupplierOffer.fromJson).items;
  }

  @override
  Future<ProductSupplierOffer> saveOffer({
    required String supplierId,
    String? linkId,
    required String productId,
    required String unitPrice,
    required String currency,
    required int leadTimeDays,
  }) async {
    final payload = {
      'productId': productId,
      'unitPrice': unitPrice.trim(),
      'currency': currency.trim().toUpperCase(),
      'leadTimeDays': leadTimeDays,
    };
    final data =
        linkId == null
            ? await _client.post(
              '/api/v1/suppliers/$supplierId/products',
              data: payload,
            )
            : await _client.patch(
              '/api/v1/suppliers/$supplierId/products/$linkId',
              data: payload,
            );
    return ProductSupplierOffer.fromJson(data);
  }

  @override
  Future<void> deleteOffer({
    required String supplierId,
    required String linkId,
  }) => _client.delete('/api/v1/suppliers/$supplierId/products/$linkId');

  @override
  Future<List<DashboardPurchaseRow>> listSupplierPurchaseOrders(
    String supplierId,
  ) async {
    final data = await _client.get(
      '/api/v1/purchase-orders',
      queryParameters: {'supplierId': supplierId, 'size': 20},
    );
    return PaginatedResult.fromJson(data, DashboardPurchaseRow.fromJson).items;
  }
}

class FixtureSupplierRepository implements SupplierRepository {
  final List<SupplierItem> _suppliers = [
    const SupplierItem(
      id: '1',
      name: 'TechSource Distribution',
      contactPerson: 'Khaled Nasser',
      email: 'orders@techsource.example',
      phone: '+971 4 555 0192',
      address: 'Industrial Zone 4, Building 12',
      status: 'ACTIVE',
      version: 1,
    ),
    const SupplierItem(
      id: '2',
      name: 'Horizon Hardware',
      contactPerson: 'Maya Al-Mansoor',
      email: 'sales@horizonhw.example',
      phone: '+971 4 555 0148',
      address: 'Business Bay, Tower 3',
      status: 'ACTIVE',
      version: 1,
    ),
    const SupplierItem(
      id: '3',
      name: 'Apex Packaging',
      contactPerson: 'Rami Darwish',
      email: 'info@apexpack.example',
      phone: '+971 2 555 0175',
      status: 'ACTIVE',
      version: 1,
    ),
    const SupplierItem(
      id: '4',
      name: 'Global Office Co.',
      contactPerson: 'Elena Petrova',
      email: 'supply@globaloffice.example',
      phone: '+971 4 555 0110',
      status: 'ACTIVE',
      version: 1,
    ),
    const SupplierItem(
      id: '5',
      name: 'Prime Logistics Supply',
      contactPerson: 'Tariq Salem',
      email: 'contact@primelogistics.example',
      phone: '+971 6 555 0188',
      status: 'INACTIVE',
      version: 1,
    ),
  ];

  final List<ProductSupplierOffer> _offers = [
    const ProductSupplierOffer(
      id: '201',
      supplierId: '1',
      supplierName: 'TechSource Distribution',
      productId: '1',
      productSku: 'SKU-1042',
      productName: 'ThinkPad E16 Laptop',
      unitPrice: '920.00',
      currency: 'USD',
      leadTimeDays: 5,
    ),
    const ProductSupplierOffer(
      id: '202',
      supplierId: '1',
      supplierName: 'TechSource Distribution',
      productId: '2',
      productSku: 'SKU-1120',
      productName: '27" IPS Monitor',
      unitPrice: '265.00',
      currency: 'USD',
      leadTimeDays: 4,
    ),
    const ProductSupplierOffer(
      id: '203',
      supplierId: '1',
      supplierName: 'TechSource Distribution',
      productId: '3',
      productSku: 'SKU-2088',
      productName: 'USB-C Docking Station',
      unitPrice: '98.00',
      currency: 'EUR',
      leadTimeDays: 7,
    ),
  ];

  @override
  Future<PaginatedResult<SupplierItem>> listSuppliers({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  }) async {
    var list = List<SupplierItem>.from(_suppliers);
    if (q != null && q.trim().isNotEmpty) {
      final needle = q.trim().toLowerCase();
      list =
          list
              .where(
                (s) =>
                    s.name.toLowerCase().contains(needle) ||
                    s.contactPerson.toLowerCase().contains(needle) ||
                    s.email.toLowerCase().contains(needle),
              )
              .toList();
    }
    if (status != null && status.isNotEmpty) {
      list = list.where((s) => s.status == status).toList();
    }
    if (sort == 'name,asc') {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (sort == 'name,desc') {
      list.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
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
  Future<SupplierItem> getSupplier(String id) async {
    return _suppliers.firstWhere(
      (s) => s.id == id,
      orElse: () => _suppliers.first,
    );
  }

  @override
  Future<SupplierItem> saveSupplier({
    String? id,
    int? expectedVersion,
    required String name,
    required String contactPerson,
    required String email,
    required String phone,
    required String status,
    String? address,
    String? notes,
  }) async {
    final item = SupplierItem(
      id: id ?? '${_suppliers.length + 10}',
      name: name.trim(),
      contactPerson: contactPerson.trim(),
      email: email.trim(),
      phone: phone.trim(),
      status: status,
      address: address?.trim(),
      notes: notes?.trim(),
      version: (expectedVersion ?? 0) + 1,
    );
    final idx = _suppliers.indexWhere((s) => s.id == item.id);
    if (idx >= 0) {
      _suppliers[idx] = item;
    } else {
      _suppliers.insert(0, item);
    }
    return item;
  }

  @override
  Future<List<ProductSupplierOffer>> listSupplierOffers(
    String supplierId,
  ) async {
    return _offers.where((o) => o.supplierId == supplierId).toList();
  }

  @override
  Future<ProductSupplierOffer> saveOffer({
    required String supplierId,
    String? linkId,
    required String productId,
    required String unitPrice,
    required String currency,
    required int leadTimeDays,
  }) async {
    final item = ProductSupplierOffer(
      id: linkId ?? '${_offers.length + 300}',
      supplierId: supplierId,
      supplierName: (await getSupplier(supplierId)).name,
      productId: productId,
      productSku: 'SKU-$productId',
      productName: 'Product #$productId',
      unitPrice: unitPrice.trim(),
      currency: currency.trim().toUpperCase(),
      leadTimeDays: leadTimeDays,
    );
    final idx = _offers.indexWhere((o) => o.id == item.id);
    if (idx >= 0) {
      _offers[idx] = item;
    } else {
      _offers.add(item);
    }
    return item;
  }

  @override
  Future<void> deleteOffer({
    required String supplierId,
    required String linkId,
  }) async {
    _offers.removeWhere((o) => o.id == linkId && o.supplierId == supplierId);
  }

  @override
  Future<List<DashboardPurchaseRow>> listSupplierPurchaseOrders(
    String supplierId,
  ) async {
    return const [
      DashboardPurchaseRow(
        id: '142',
        orderNumber: 'PO-2026-0142',
        supplierName: 'TechSource Distribution',
        warehouseName: 'Central Hub',
        requestedBy: 'Sami Mansour',
        expectedArrival: '2026-12-05',
        total: '24500.00',
        status: 'PENDING_APPROVAL',
      ),
      DashboardPurchaseRow(
        id: '131',
        orderNumber: 'PO-2026-0131',
        supplierName: 'TechSource Distribution',
        warehouseName: 'North Depot',
        requestedBy: 'Sami Mansour',
        expectedArrival: '2026-11-24',
        total: '18400.00',
        status: 'CONFIRMED_IN_TRANSIT',
      ),
      DashboardPurchaseRow(
        id: '118',
        orderNumber: 'PO-2026-0118',
        supplierName: 'TechSource Distribution',
        warehouseName: 'Central Hub',
        requestedBy: 'Sami Mansour',
        expectedArrival: '2026-11-08',
        total: '31200.00',
        status: 'RECEIVED',
      ),
    ];
  }
}

final supplierRepositoryProvider = Provider<SupplierRepository>((ref) {
  return RemoteSupplierRepository(ref.watch(apiClientProvider));
});
