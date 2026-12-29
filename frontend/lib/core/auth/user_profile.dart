enum UserRole {
  admin('ADMIN', 'Administrator'),
  po('PO', 'Procurement Officer'),
  wo('WO', 'Warehouse Officer'),
  so('SO', 'Sales Officer');

  const UserRole(this.apiValue, this.displayLabel);

  final String apiValue;
  final String displayLabel;

  static UserRole fromApi(String? raw) {
    return switch ((raw ?? '').toUpperCase()) {
      'ADMIN' => UserRole.admin,
      'PO' => UserRole.po,
      'WO' => UserRole.wo,
      'SO' => UserRole.so,
      _ => UserRole.wo,
    };
  }
}

class WarehouseRef {
  const WarehouseRef({required this.id, required this.name, this.code});

  final String id;
  final String name;
  final String? code;

  factory WarehouseRef.fromJson(Map<String, dynamic> json) {
    return WarehouseRef(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      code: json['code']?.toString(),
    );
  }
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.status,
    required this.warehouseIds,
    required this.warehouses,
    required this.permissions,
    required this.mustChangePassword,
    this.lastPasswordChangedAt,
    this.version = 0,
  });

  final String id;
  final String fullName;
  final String email;
  final UserRole role;
  final String status;
  final List<String> warehouseIds;
  final List<WarehouseRef> warehouses;
  final List<String> permissions;
  final bool mustChangePassword;
  final String? lastPasswordChangedAt;
  final int version;

  bool hasPermission(String permission) => permissions.contains(permission);

  bool canAccessRoute(String path) {
    final parsed = Uri.tryParse(path)?.path ?? path;
    final normalized =
        parsed.length > 1 && parsed.endsWith('/')
            ? parsed.substring(0, parsed.length - 1)
            : parsed;

    if (normalized == '/dashboard' || normalized == '/account') return true;
    if (normalized.startsWith('/products')) {
      return hasPermission('PRODUCT_READ');
    }
    if (normalized.startsWith('/suppliers')) {
      return hasPermission('SUPPLIER_READ');
    }
    if (normalized == '/purchase-orders/new' ||
        RegExp(r'^/purchase-orders/[^/]+/edit$').hasMatch(normalized)) {
      return hasPermission('PURCHASE_MANAGE');
    }
    if (RegExp(r'^/purchase-orders/[^/]+/receive$').hasMatch(normalized)) {
      return hasPermission('RECEIPT_POST');
    }
    if (normalized.startsWith('/purchase-orders')) {
      return hasPermission('PURCHASE_READ');
    }
    if (normalized.startsWith('/warehouses')) {
      return hasPermission('WAREHOUSE_READ');
    }
    if (normalized.startsWith('/inventory/movements')) {
      return hasPermission('MOVEMENT_READ');
    }
    if (normalized.startsWith('/inventory')) {
      return hasPermission('INVENTORY_READ');
    }
    if (normalized.startsWith('/customers')) {
      return hasPermission('CUSTOMER_READ');
    }
    if (normalized == '/sales-orders/new') {
      return hasPermission('SALE_MANAGE');
    }
    if (normalized.startsWith('/sales-orders')) {
      return hasPermission('SALE_READ');
    }
    if (normalized.startsWith('/shipments')) {
      return hasPermission('SHIPMENT_READ');
    }
    if (normalized.startsWith('/reports')) {
      return hasPermission('REPORT_INVENTORY') ||
          hasPermission('REPORT_PROCUREMENT') ||
          hasPermission('REPORT_SALES');
    }
    if (normalized.startsWith('/employees')) {
      return hasPermission('USER_MANAGE');
    }
    if (normalized.startsWith('/audit-log')) {
      return hasPermission('AUDIT_READ');
    }
    return false;
  }

  String get assignedWarehousesLabel {
    if (role == UserRole.admin) return 'All Warehouses';
    if (warehouses.isEmpty) return 'No assigned warehouses';
    return warehouses.map((w) => w.name).join(', ');
  }

  UserProfile copyWith({
    String? fullName,
    String? email,
    bool? mustChangePassword,
    String? lastPasswordChangedAt,
    int? version,
  }) {
    return UserProfile(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role,
      status: status,
      warehouseIds: warehouseIds,
      warehouses: warehouses,
      permissions: permissions,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      lastPasswordChangedAt:
          lastPasswordChangedAt ?? this.lastPasswordChangedAt,
      version: version ?? this.version,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawWarehouseIds = json['warehouseIds'];
    final rawWarehouses = json['warehouses'];
    final rawPermissions = json['permissions'];
    return UserProfile(
      id: (json['id'] ?? '').toString(),
      fullName: (json['fullName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: UserRole.fromApi(json['role']?.toString()),
      status: (json['status'] ?? 'ACTIVE').toString(),
      warehouseIds:
          rawWarehouseIds is List
              ? rawWarehouseIds.map((e) => e.toString()).toList()
              : const [],
      warehouses:
          rawWarehouses is List
              ? rawWarehouses
                  .whereType<Map>()
                  .map(
                    (e) => WarehouseRef.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .toList()
              : const [],
      permissions:
          rawPermissions is List
              ? rawPermissions.map((e) => e.toString()).toList()
              : const [],
      mustChangePassword: json['mustChangePassword'] == true,
      lastPasswordChangedAt: json['lastPasswordChangedAt']?.toString(),
      version:
          json['version'] is int
              ? json['version'] as int
              : int.tryParse('${json['version']}') ?? 0,
    );
  }
}

class UserPreferences {
  const UserPreferences({
    required this.theme,
    required this.pageSize,
    this.emailNotifications = false,
  });

  final String theme; // LIGHT | DARK | SYSTEM
  final int pageSize; // 10 | 20 | 25 | 50 | 100
  final bool emailNotifications;

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      theme: (json['theme'] ?? 'LIGHT').toString(),
      pageSize:
          json['pageSize'] is int
              ? json['pageSize'] as int
              : int.tryParse('${json['pageSize']}') ?? 20,
      emailNotifications: json['emailNotifications'] == true,
    );
  }

  UserPreferences copyWith({
    String? theme,
    int? pageSize,
    bool? emailNotifications,
  }) {
    return UserPreferences(
      theme: theme ?? this.theme,
      pageSize: pageSize ?? this.pageSize,
      emailNotifications: emailNotifications ?? this.emailNotifications,
    );
  }

  Map<String, dynamic> toWriteJson({bool includeEmailNotifications = true}) => {
    'theme': theme,
    'pageSize': pageSize,
    if (includeEmailNotifications) 'emailNotifications': emailNotifications,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserPreferences &&
          theme == other.theme &&
          pageSize == other.pageSize &&
          emailNotifications == other.emailNotifications;

  @override
  int get hashCode => Object.hash(theme, pageSize, emailNotifications);
}
