import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';
import 'catalog_models.dart';

abstract class CatalogRepository {
  Future<PaginatedResult<ProductItem>> listProducts({
    int page = 0,
    int size = 20,
    String? q,
    String? categoryId,
    String? status,
    String? sort,
  });

  Future<ProductItem> getProduct(String id);

  Future<ProductItem> createProduct({
    required String sku,
    required String name,
    required String categoryId,
    required String unitId,
    required String salePrice,
    required String status,
    required String lowStockThreshold,
    String? description,
  });

  Future<ProductItem> updateProduct({
    required String id,
    required int expectedVersion,
    required String sku,
    required String name,
    required String categoryId,
    required String unitId,
    required String salePrice,
    required String status,
    required String lowStockThreshold,
    String? description,
  });

  Future<void> deleteProduct(String id);

  Future<PaginatedResult<CategoryItem>> listCategories({
    int page = 0,
    int size = 50,
    String? q,
  });

  Future<CategoryItem> saveCategory({
    String? id,
    required String name,
    String? code,
  });

  Future<void> deleteCategory(String id);

  Future<PaginatedResult<UnitItem>> listUnits({
    int page = 0,
    int size = 50,
    String? q,
  });

  Future<UnitItem> saveUnit({
    String? id,
    required String name,
    required String code,
    required int quantityScale,
  });

  Future<void> deleteUnit(String id);

  Future<List<ProductStockRow>> listProductInventory(String productId);
  Future<List<ProductSupplierOffer>> listProductOffers(String productId);

  Future<String> downloadProductsCsvTemplate();

  Future<CsvImportPreviewResult> previewProductsCsv({
    required String filename,
    required Uint8List bytes,
  });

  Future<CsvImportCommitResult> importProductsCsv({
    required String filename,
    required Uint8List bytes,
  });
}

class RemoteCatalogRepository implements CatalogRepository {
  RemoteCatalogRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<ProductItem>> listProducts({
    int page = 0,
    int size = 20,
    String? q,
    String? categoryId,
    String? status,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/products',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, ProductItem.fromJson);
  }

  @override
  Future<ProductItem> getProduct(String id) async {
    final data = await _client.get('/api/v1/products/$id');
    return ProductItem.fromJson(data);
  }

  @override
  Future<ProductItem> createProduct({
    required String sku,
    required String name,
    required String categoryId,
    required String unitId,
    required String salePrice,
    required String status,
    required String lowStockThreshold,
    String? description,
  }) async {
    final data = await _client.post(
      '/api/v1/products',
      data: {
        'sku': sku.trim(),
        'name': name.trim(),
        'categoryId': categoryId,
        'unitId': unitId,
        'salePrice': salePrice.trim(),
        'status': status,
        'currency': 'USD',
        'lowStockThreshold': lowStockThreshold.trim(),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
    return ProductItem.fromJson(data);
  }

  @override
  Future<ProductItem> updateProduct({
    required String id,
    required int expectedVersion,
    required String sku,
    required String name,
    required String categoryId,
    required String unitId,
    required String salePrice,
    required String status,
    required String lowStockThreshold,
    String? description,
  }) async {
    final data = await _client.patch(
      '/api/v1/products/$id',
      data: {
        'sku': sku.trim(),
        'name': name.trim(),
        'categoryId': categoryId,
        'unitId': unitId,
        'salePrice': salePrice.trim(),
        'status': status,
        'currency': 'USD',
        'lowStockThreshold': lowStockThreshold.trim(),
        'description': (description ?? '').trim(),
        'expectedVersion': expectedVersion,
      },
    );
    return ProductItem.fromJson(data);
  }

  @override
  Future<void> deleteProduct(String id) =>
      _client.delete('/api/v1/products/$id');

  @override
  Future<PaginatedResult<CategoryItem>> listCategories({
    int page = 0,
    int size = 50,
    String? q,
  }) async {
    final data = await _client.get(
      '/api/v1/categories',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      },
    );
    return PaginatedResult.fromJson(data, CategoryItem.fromJson);
  }

  @override
  Future<CategoryItem> saveCategory({
    String? id,
    required String name,
    String? code,
  }) async {
    final payload = {
      'name': name.trim(),
      if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
    };
    final data =
        id == null
            ? await _client.post('/api/v1/categories', data: payload)
            : await _client.patch('/api/v1/categories/$id', data: payload);
    return CategoryItem.fromJson(data);
  }

  @override
  Future<void> deleteCategory(String id) =>
      _client.delete('/api/v1/categories/$id');

  @override
  Future<PaginatedResult<UnitItem>> listUnits({
    int page = 0,
    int size = 50,
    String? q,
  }) async {
    final data = await _client.get(
      '/api/v1/units',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      },
    );
    return PaginatedResult.fromJson(data, UnitItem.fromJson);
  }

  @override
  Future<UnitItem> saveUnit({
    String? id,
    required String name,
    required String code,
    required int quantityScale,
  }) async {
    final payload = {
      'name': name.trim(),
      'code': code.trim(),
      'quantityScale': quantityScale,
    };
    final data =
        id == null
            ? await _client.post('/api/v1/units', data: payload)
            : await _client.patch('/api/v1/units/$id', data: payload);
    return UnitItem.fromJson(data);
  }

  @override
  Future<void> deleteUnit(String id) => _client.delete('/api/v1/units/$id');

  @override
  Future<List<ProductStockRow>> listProductInventory(String productId) async {
    final data = await _client.get(
      '/api/v1/inventory',
      queryParameters: {'productId': productId, 'size': 50},
    );
    return PaginatedResult.fromJson(data, ProductStockRow.fromJson).items;
  }

  @override
  Future<List<ProductSupplierOffer>> listProductOffers(String productId) async {
    final data = await _client.get(
      '/api/v1/supplier-products',
      queryParameters: {'productId': productId, 'size': 50},
    );
    return PaginatedResult.fromJson(data, ProductSupplierOffer.fromJson).items;
  }

  @override
  Future<String> downloadProductsCsvTemplate() =>
      _client.getText('/api/v1/products/import/template', accept: 'text/csv');

  @override
  Future<CsvImportPreviewResult> previewProductsCsv({
    required String filename,
    required Uint8List bytes,
  }) async {
    final data = await _client.postMultipart(
      '/api/v1/products/import/preview',
      fieldName: 'file',
      filename: filename,
      bytes: bytes,
    );
    return CsvImportPreviewResult.fromJson(data);
  }

  @override
  Future<CsvImportCommitResult> importProductsCsv({
    required String filename,
    required Uint8List bytes,
  }) async {
    final data = await _client.postMultipart(
      '/api/v1/products/import',
      fieldName: 'file',
      filename: filename,
      bytes: bytes,
    );
    return CsvImportCommitResult.fromJson(data);
  }
}

/// Isolated dev fixture repository (enabled ONLY via USE_FIXTURES=true).
class FixtureCatalogRepository implements CatalogRepository {
  final List<CategoryItem> _categories = [
    const CategoryItem(id: '1', name: 'Laptops & Computers', code: 'ELC'),
    const CategoryItem(id: '2', name: 'Displays', code: 'DSP'),
    const CategoryItem(id: '3', name: 'Accessories', code: 'ACC'),
    const CategoryItem(id: '4', name: 'Warehouse Equipment', code: 'WHQ'),
    const CategoryItem(id: '5', name: 'Packaging', code: 'PKG'),
  ];

  final List<UnitItem> _units = [
    const UnitItem(id: '1', name: 'Piece', code: 'PCS', quantityScale: 0),
    const UnitItem(id: '2', name: 'Unit', code: 'UNT', quantityScale: 0),
    const UnitItem(id: '3', name: 'Pack', code: 'PK', quantityScale: 0),
    const UnitItem(id: '4', name: 'Kilogram', code: 'KG', quantityScale: 3),
  ];

  final List<ProductItem> _products = [
    const ProductItem(
      id: '1',
      sku: 'SKU-1042',
      name: 'ThinkPad E16 Laptop',
      categoryId: '1',
      categoryName: 'Laptops & Computers',
      unitId: '1',
      unitName: 'Piece',
      salePrice: '1150.0000',
      currency: 'USD',
      status: 'ACTIVE',
      lowStockThreshold: '15.000',
      description:
          '16-inch enterprise business laptop, Intel Core Ultra 7, 16GB RAM, 512GB NVMe SSD, 3-year onsite warranty.',
      version: 1,
      createdAt: '2026-03-14T09:00:00Z',
      updatedAt: '2026-11-28T11:30:00Z',
    ),
    const ProductItem(
      id: '2',
      sku: 'SKU-1120',
      name: '27" IPS Monitor',
      categoryId: '2',
      categoryName: 'Displays',
      unitId: '1',
      unitName: 'Piece',
      salePrice: '340.0000',
      currency: 'USD',
      status: 'ACTIVE',
      lowStockThreshold: '15.000',
      description: '27-inch QHD IPS display with USB-C power delivery.',
      version: 1,
      createdAt: '2026-04-02T10:00:00Z',
      updatedAt: '2026-11-20T14:00:00Z',
    ),
    const ProductItem(
      id: '3',
      sku: 'SKU-2088',
      name: 'USB-C Docking Station',
      categoryId: '3',
      categoryName: 'Accessories',
      unitId: '1',
      unitName: 'Piece',
      salePrice: '145.0000',
      currency: 'USD',
      status: 'ACTIVE',
      lowStockThreshold: '20.000',
      version: 1,
      createdAt: '2026-05-10T08:00:00Z',
      updatedAt: '2026-11-12T09:00:00Z',
    ),
    const ProductItem(
      id: '4',
      sku: 'SKU-3105',
      name: 'Thermal Label Printer',
      categoryId: '4',
      categoryName: 'Warehouse Equipment',
      unitId: '2',
      unitName: 'Unit',
      salePrice: '290.0000',
      currency: 'USD',
      status: 'ACTIVE',
      lowStockThreshold: '10.000',
      version: 1,
    ),
    const ProductItem(
      id: '5',
      sku: 'SKU-4012',
      name: 'Heavy-Duty Shipping Boxes (25 Pack)',
      categoryId: '5',
      categoryName: 'Packaging',
      unitId: '3',
      unitName: 'Pack',
      salePrice: '38.5000',
      currency: 'USD',
      status: 'ACTIVE',
      lowStockThreshold: '30.000',
      version: 1,
    ),
    const ProductItem(
      id: '6',
      sku: 'SKU-0914',
      name: 'Ergonomic Wired Mouse (Legacy)',
      categoryId: '3',
      categoryName: 'Accessories',
      unitId: '1',
      unitName: 'Piece',
      salePrice: '22.0000',
      currency: 'USD',
      status: 'INACTIVE',
      lowStockThreshold: '10.000',
      version: 1,
    ),
  ];

  @override
  Future<PaginatedResult<ProductItem>> listProducts({
    int page = 0,
    int size = 20,
    String? q,
    String? categoryId,
    String? status,
    String? sort,
  }) async {
    var list = List<ProductItem>.from(_products);
    if (q != null && q.trim().isNotEmpty) {
      final needle = q.trim().toLowerCase();
      list =
          list
              .where(
                (p) =>
                    p.sku.toLowerCase().contains(needle) ||
                    p.name.toLowerCase().contains(needle),
              )
              .toList();
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      list = list.where((p) => p.categoryId == categoryId).toList();
    }
    if (status != null && status.isNotEmpty) {
      list = list.where((p) => p.status == status).toList();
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
  Future<ProductItem> getProduct(String id) async {
    return _products.firstWhere(
      (p) => p.id == id,
      orElse: () => _products.first,
    );
  }

  @override
  Future<ProductItem> createProduct({
    required String sku,
    required String name,
    required String categoryId,
    required String unitId,
    required String salePrice,
    required String status,
    required String lowStockThreshold,
    String? description,
  }) async {
    final cat = _categories.firstWhere(
      (c) => c.id == categoryId,
      orElse: () => _categories.first,
    );
    final unit = _units.firstWhere(
      (u) => u.id == unitId,
      orElse: () => _units.first,
    );
    final item = ProductItem(
      id: '${_products.length + 10}',
      sku: sku.trim(),
      name: name.trim(),
      categoryId: cat.id,
      categoryName: cat.name,
      unitId: unit.id,
      unitName: unit.name,
      salePrice: salePrice.trim(),
      currency: 'USD',
      status: status,
      lowStockThreshold: lowStockThreshold.trim(),
      description: description?.trim(),
      version: 1,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    _products.insert(0, item);
    return item;
  }

  @override
  Future<ProductItem> updateProduct({
    required String id,
    required int expectedVersion,
    required String sku,
    required String name,
    required String categoryId,
    required String unitId,
    required String salePrice,
    required String status,
    required String lowStockThreshold,
    String? description,
  }) async {
    final idx = _products.indexWhere((p) => p.id == id);
    final cat = _categories.firstWhere(
      (c) => c.id == categoryId,
      orElse: () => _categories.first,
    );
    final unit = _units.firstWhere(
      (u) => u.id == unitId,
      orElse: () => _units.first,
    );
    final updated = ProductItem(
      id: id,
      sku: sku.trim(),
      name: name.trim(),
      categoryId: cat.id,
      categoryName: cat.name,
      unitId: unit.id,
      unitName: unit.name,
      salePrice: salePrice.trim(),
      currency: 'USD',
      status: status,
      lowStockThreshold: lowStockThreshold.trim(),
      description: description?.trim(),
      version: expectedVersion + 1,
      createdAt: idx >= 0 ? _products[idx].createdAt : null,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    if (idx >= 0) _products[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteProduct(String id) async {
    _products.removeWhere((p) => p.id == id);
  }

  @override
  Future<PaginatedResult<CategoryItem>> listCategories({
    int page = 0,
    int size = 50,
    String? q,
  }) async {
    return PaginatedResult(
      items: List.from(_categories),
      page: 0,
      size: size,
      totalElements: _categories.length,
      totalPages: 1,
    );
  }

  @override
  Future<CategoryItem> saveCategory({
    String? id,
    required String name,
    String? code,
  }) async {
    final item = CategoryItem(
      id: id ?? '${_categories.length + 10}',
      name: name.trim(),
      code: code?.trim(),
    );
    final idx = _categories.indexWhere((c) => c.id == item.id);
    if (idx >= 0) {
      _categories[idx] = item;
    } else {
      _categories.add(item);
    }
    return item;
  }

  @override
  Future<void> deleteCategory(String id) async {
    _categories.removeWhere((c) => c.id == id);
  }

  @override
  Future<PaginatedResult<UnitItem>> listUnits({
    int page = 0,
    int size = 50,
    String? q,
  }) async {
    return PaginatedResult(
      items: List.from(_units),
      page: 0,
      size: size,
      totalElements: _units.length,
      totalPages: 1,
    );
  }

  @override
  Future<UnitItem> saveUnit({
    String? id,
    required String name,
    required String code,
    required int quantityScale,
  }) async {
    final item = UnitItem(
      id: id ?? '${_units.length + 10}',
      name: name.trim(),
      code: code.trim(),
      quantityScale: quantityScale,
    );
    final idx = _units.indexWhere((u) => u.id == item.id);
    if (idx >= 0) {
      _units[idx] = item;
    } else {
      _units.add(item);
    }
    return item;
  }

  @override
  Future<void> deleteUnit(String id) async {
    _units.removeWhere((u) => u.id == id);
  }

  @override
  Future<List<ProductStockRow>> listProductInventory(String productId) async {
    return const [
      ProductStockRow(
        warehouseId: '1',
        warehouseName: 'Central Hub',
        usablePhysical: '60',
        reserved: '12',
        available: '48',
        incoming: '120',
        stockStatus: 'IN_STOCK',
      ),
      ProductStockRow(
        warehouseId: '2',
        warehouseName: 'North Depot',
        usablePhysical: '40',
        reserved: '8',
        available: '32',
        incoming: '80',
        stockStatus: 'IN_STOCK',
      ),
    ];
  }

  @override
  Future<List<ProductSupplierOffer>> listProductOffers(String productId) async {
    return const [
      ProductSupplierOffer(
        id: '101',
        supplierId: '1',
        supplierName: 'TechSource Distribution',
        productId: '1',
        productSku: 'SKU-1042',
        productName: 'ThinkPad E16 Laptop',
        unitPrice: '920.00',
        currency: 'USD',
        leadTimeDays: 5,
      ),
      ProductSupplierOffer(
        id: '102',
        supplierId: '2',
        supplierName: 'Horizon Hardware',
        productId: '1',
        productSku: 'SKU-1042',
        productName: 'ThinkPad E16 Laptop',
        unitPrice: '875.00',
        currency: 'EUR',
        leadTimeDays: 7,
      ),
    ];
  }

  @override
  Future<String> downloadProductsCsvTemplate() async =>
      'sku,name,categoryId,unitId,salePrice,currency,lowStockThreshold,status,description\r\n';

  @override
  Future<CsvImportPreviewResult> previewProductsCsv({
    required String filename,
    required Uint8List bytes,
  }) async {
    return const CsvImportPreviewResult(
      totalCount: 2,
      validCount: 1,
      rejectedCount: 1,
      rows: [
        CsvImportPreviewRow(
          row: 2,
          sku: 'CSV-101',
          name: 'USB-C Hub 7-in-1',
          categoryId: '1',
          unitId: '1',
          salePrice: '35.00',
          status: 'ACTIVE',
          valid: true,
        ),
        CsvImportPreviewRow(
          row: 3,
          sku: 'SKU-1042',
          name: 'Duplicate Laptop',
          categoryId: '1',
          unitId: '1',
          salePrice: '1150.00',
          status: 'ACTIVE',
          valid: false,
        ),
      ],
      errors: [
        CsvImportRowError(
          row: 3,
          code: 'DUPLICATE_SKU',
          message: 'Product SKU already exists',
        ),
      ],
    );
  }

  @override
  Future<CsvImportCommitResult> importProductsCsv({
    required String filename,
    required Uint8List bytes,
  }) async {
    return const CsvImportCommitResult(
      importedCount: 1,
      rejectedCount: 1,
      errors: [
        CsvImportRowError(
          row: 3,
          code: 'DUPLICATE_SKU',
          message: 'Product SKU already exists',
        ),
      ],
    );
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return RemoteCatalogRepository(ref.watch(apiClientProvider));
});
