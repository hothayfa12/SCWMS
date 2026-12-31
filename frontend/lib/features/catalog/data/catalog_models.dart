class CategoryItem {
  const CategoryItem({required this.id, required this.name, this.code});

  final String id;
  final String name;
  final String? code;

  factory CategoryItem.fromJson(Map<String, dynamic> json) {
    return CategoryItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      code: json['code']?.toString(),
    );
  }
}

class UnitItem {
  const UnitItem({
    required this.id,
    required this.name,
    required this.code,
    required this.quantityScale,
  });

  final String id;
  final String name;
  final String code;
  final int quantityScale;

  factory UnitItem.fromJson(Map<String, dynamic> json) {
    return UnitItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      quantityScale:
          json['quantityScale'] is int
              ? json['quantityScale'] as int
              : int.tryParse('${json['quantityScale'] ?? 0}') ?? 0,
    );
  }
}

class ProductItem {
  const ProductItem({
    required this.id,
    required this.sku,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.unitId,
    required this.unitName,
    required this.salePrice,
    required this.currency,
    required this.status,
    required this.lowStockThreshold,
    this.description,
    this.version = 0,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String sku;
  final String name;
  final String categoryId;
  final String categoryName;
  final String unitId;
  final String unitName;
  final String salePrice;
  final String currency;
  final String status; // ACTIVE | INACTIVE
  final String lowStockThreshold;
  final String? description;
  final int version;
  final String? createdAt;
  final String? updatedAt;

  factory ProductItem.fromJson(Map<String, dynamic> json) {
    final cat = json['category'];
    final unit = json['unit'];
    return ProductItem(
      id: (json['id'] ?? '').toString(),
      sku: (json['sku'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      categoryId:
          (json['categoryId'] ?? (cat is Map ? cat['id'] : '') ?? '')
              .toString(),
      categoryName:
          cat is Map
              ? (cat['name'] ?? '').toString()
              : (json['categoryName'] ?? '').toString(),
      unitId:
          (json['unitId'] ?? (unit is Map ? unit['id'] : '') ?? '').toString(),
      unitName:
          unit is Map
              ? (unit['name'] ?? '').toString()
              : (json['unitName'] ?? '').toString(),
      salePrice: (json['salePrice'] ?? '0').toString(),
      currency: (json['currency'] ?? 'USD').toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      lowStockThreshold: (json['lowStockThreshold'] ?? '0').toString(),
      description: json['description']?.toString(),
      version:
          json['version'] is int
              ? json['version'] as int
              : int.tryParse('${json['version'] ?? 0}') ?? 0,
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }
}

class ProductStockRow {
  const ProductStockRow({
    required this.warehouseId,
    required this.warehouseName,
    required this.usablePhysical,
    required this.reserved,
    required this.available,
    required this.incoming,
    required this.stockStatus,
  });

  final String warehouseId;
  final String warehouseName;
  final String usablePhysical;
  final String reserved;
  final String available;
  final String incoming;
  final String stockStatus;

  factory ProductStockRow.fromJson(Map<String, dynamic> json) {
    return ProductStockRow(
      warehouseId: (json['warehouseId'] ?? '').toString(),
      warehouseName: (json['warehouseName'] ?? '').toString(),
      usablePhysical: (json['usablePhysical'] ?? '0').toString(),
      reserved: (json['reserved'] ?? '0').toString(),
      available: (json['available'] ?? '0').toString(),
      incoming: (json['incoming'] ?? '0').toString(),
      stockStatus: (json['stockStatus'] ?? 'IN_STOCK').toString(),
    );
  }
}

class ProductSupplierOffer {
  const ProductSupplierOffer({
    required this.id,
    required this.supplierId,
    required this.supplierName,
    required this.productId,
    required this.productSku,
    required this.productName,
    required this.unitPrice,
    required this.currency,
    required this.leadTimeDays,
  });

  final String id;
  final String supplierId;
  final String supplierName;
  final String productId;
  final String productSku;
  final String productName;
  final String unitPrice;
  final String currency;
  final int leadTimeDays;

  factory ProductSupplierOffer.fromJson(Map<String, dynamic> json) {
    final sup = json['supplier'];
    final prod = json['product'];
    return ProductSupplierOffer(
      id: (json['id'] ?? '').toString(),
      supplierId: (json['supplierId'] ?? '').toString(),
      supplierName:
          sup is Map
              ? (sup['name'] ?? '').toString()
              : (json['supplierName'] ?? '').toString(),
      productId: (json['productId'] ?? '').toString(),
      productSku:
          prod is Map ? (prod['code'] ?? prod['sku'] ?? '').toString() : '',
      productName: prod is Map ? (prod['name'] ?? '').toString() : '',
      unitPrice: (json['unitPrice'] ?? '0').toString(),
      currency: (json['currency'] ?? 'USD').toString(),
      leadTimeDays:
          json['leadTimeDays'] is int
              ? json['leadTimeDays'] as int
              : int.tryParse('${json['leadTimeDays'] ?? 0}') ?? 0,
    );
  }
}

class CsvImportRowError {
  const CsvImportRowError({
    required this.row,
    required this.code,
    required this.message,
  });

  final int row;
  final String code;
  final String message;

  factory CsvImportRowError.fromJson(Map<String, dynamic> json) {
    return CsvImportRowError(
      row:
          json['row'] is int
              ? json['row'] as int
              : int.tryParse('${json['row'] ?? 0}') ?? 0,
      code: (json['code'] ?? 'VALIDATION_ERROR').toString(),
      message: (json['message'] ?? '').toString(),
    );
  }
}

class CsvImportPreviewRow {
  const CsvImportPreviewRow({
    required this.row,
    required this.valid,
    this.sku,
    this.name,
    this.categoryId,
    this.unitId,
    this.salePrice,
    this.status,
    this.currency,
    this.lowStockThreshold,
    this.description,
  });

  final int row;
  final bool valid;
  final String? sku;
  final String? name;
  final String? categoryId;
  final String? unitId;
  final String? salePrice;
  final String? status;
  final String? currency;
  final String? lowStockThreshold;
  final String? description;

  factory CsvImportPreviewRow.fromJson(Map<String, dynamic> json) {
    return CsvImportPreviewRow(
      row:
          json['row'] is int
              ? json['row'] as int
              : int.tryParse('${json['row'] ?? 0}') ?? 0,
      valid: json['valid'] == true,
      sku: json['sku']?.toString(),
      name: json['name']?.toString(),
      categoryId: json['categoryId']?.toString(),
      unitId: json['unitId']?.toString(),
      salePrice: json['salePrice']?.toString(),
      status: json['status']?.toString(),
      currency: json['currency']?.toString(),
      lowStockThreshold: json['lowStockThreshold']?.toString(),
      description: json['description']?.toString(),
    );
  }
}

class CsvImportPreviewResult {
  const CsvImportPreviewResult({
    required this.totalCount,
    required this.validCount,
    required this.rejectedCount,
    required this.rows,
    required this.errors,
  });

  final int totalCount;
  final int validCount;
  final int rejectedCount;
  final List<CsvImportPreviewRow> rows;
  final List<CsvImportRowError> errors;

  Map<int, CsvImportRowError> get errorsByRow => {
    for (final e in errors) e.row: e,
  };

  factory CsvImportPreviewResult.fromJson(Map<String, dynamic> json) {
    final rawRows = json['rows'];
    final rawErrors = json['errors'];
    return CsvImportPreviewResult(
      totalCount:
          json['totalCount'] is int
              ? json['totalCount'] as int
              : int.tryParse('${json['totalCount'] ?? 0}') ?? 0,
      validCount:
          json['validCount'] is int
              ? json['validCount'] as int
              : int.tryParse('${json['validCount'] ?? 0}') ?? 0,
      rejectedCount:
          json['rejectedCount'] is int
              ? json['rejectedCount'] as int
              : int.tryParse('${json['rejectedCount'] ?? 0}') ?? 0,
      rows:
          rawRows is List
              ? rawRows
                  .whereType<Map>()
                  .map(
                    (e) => CsvImportPreviewRow.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  )
                  .toList()
              : const [],
      errors:
          rawErrors is List
              ? rawErrors
                  .whereType<Map>()
                  .map(
                    (e) =>
                        CsvImportRowError.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList()
              : const [],
    );
  }
}

class CsvImportCommitResult {
  const CsvImportCommitResult({
    required this.importedCount,
    required this.rejectedCount,
    required this.errors,
  });

  final int importedCount;
  final int rejectedCount;
  final List<CsvImportRowError> errors;

  factory CsvImportCommitResult.fromJson(Map<String, dynamic> json) {
    final rawErrors = json['errors'];
    return CsvImportCommitResult(
      importedCount:
          json['importedCount'] is int
              ? json['importedCount'] as int
              : int.tryParse('${json['importedCount'] ?? 0}') ?? 0,
      rejectedCount:
          json['rejectedCount'] is int
              ? json['rejectedCount'] as int
              : int.tryParse('${json['rejectedCount'] ?? 0}') ?? 0,
      errors:
          rawErrors is List
              ? rawErrors
                  .whereType<Map>()
                  .map(
                    (e) =>
                        CsvImportRowError.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList()
              : const [],
    );
  }
}
