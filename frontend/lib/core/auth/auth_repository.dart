import '../errors/api_exception.dart';
import '../network/dio_client.dart';
import 'user_profile.dart';

abstract class AuthRepository {
  Future<UserProfile?> restoreSession();
  Future<UserProfile> login({required String email, required String password});
  Future<void> logout();
  Future<UserProfile> updateProfile({String? fullName, String? email});
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<UserPreferences> getPreferences();
  Future<UserPreferences> savePreferences(UserPreferences prefs);
}

/// Real REST implementation matching Spring Boot `AuthController`,
/// `EmployeeController`, and `PreferencesController`.
class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<UserProfile?> restoreSession() async {
    try {
      final data = await _client.get('/api/v1/me');
      // Ensure CSRF token is ready for subsequent mutations in this session.
      await _client.refreshCsrf();
      return UserProfile.fromJson(data);
    } on ApiFailure catch (e) {
      if (e.isUnauthorized) return null;
      rethrow;
    }
  }

  @override
  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    // 1. Fetch fresh CSRF token before login.
    await _client.refreshCsrf();
    // 2. Submit strict LoginRequest payload (no unknown fields).
    final data = await _client.post(
      '/api/v1/auth/login',
      data: {'email': email.trim(), 'password': password},
    );
    // 3. Backend rotates session and clears CSRF on login — immediately refresh.
    _client.clearCsrf();
    await _client.refreshCsrf();
    final rawUser = data['user'];
    if (rawUser is Map) {
      return UserProfile.fromJson(Map<String, dynamic>.from(rawUser));
    }
    // Fallback to /me if user object wasn't wrapped.
    final me = await _client.get('/api/v1/me');
    return UserProfile.fromJson(me);
  }

  @override
  Future<void> logout() async {
    try {
      await _client.postNoContent('/api/v1/auth/logout');
    } finally {
      _client.clearCsrf();
    }
  }

  @override
  Future<UserProfile> updateProfile({String? fullName, String? email}) async {
    final payload = <String, dynamic>{};
    if (fullName != null) payload['fullName'] = fullName.trim();
    if (email != null) payload['email'] = email.trim();
    final data = await _client.patch('/api/v1/me', data: payload);
    return UserProfile.fromJson(data);
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _client.postNoContent(
      '/api/v1/me/change-password',
      data: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
    // Backend invalidates the session on password change (204).
    _client.clearCsrf();
  }

  @override
  Future<UserPreferences> getPreferences() async {
    final data = await _client.get('/api/v1/me/preferences');
    return UserPreferences.fromJson(data);
  }

  @override
  Future<UserPreferences> savePreferences(UserPreferences prefs) async {
    final data = await _client.put(
      '/api/v1/me/preferences',
      data: prefs.toWriteJson(),
    );
    return UserPreferences.fromJson(data);
  }
}

/// Isolated development/test fixture repository.
/// ONLY enabled when `--dart-define=USE_FIXTURES=true` or injected in tests.
/// Never represents real backend integration.
class FixtureAuthRepository implements AuthRepository {
  UserProfile? _current;
  UserPreferences _prefs = const UserPreferences(theme: 'LIGHT', pageSize: 20);

  static final Map<String, UserProfile> _accounts = {
    'admin@scwms.dev': const UserProfile(
      id: '1',
      fullName: 'Ahmed Khalid',
      email: 'admin@scwms.dev',
      role: UserRole.admin,
      status: 'ACTIVE',
      warehouseIds: [],
      warehouses: [],
      permissions: [
        'DASHBOARD_READ',
        'PRODUCT_READ',
        'WAREHOUSE_READ',
        'INVENTORY_READ',
        'ACCOUNT_MANAGE',
        'PREFERENCE_MANAGE',
        'USER_MANAGE',
        'WAREHOUSE_MANAGE',
        'WAREHOUSE_ASSIGN',
        'PURCHASE_READ',
        'PURCHASE_APPROVE',
        'SUPPLIER_READ',
        'SALE_READ',
        'SHIPMENT_READ',
        'CUSTOMER_READ',
        'MOVEMENT_READ',
        'AUDIT_READ',
        'REPORT_INVENTORY',
        'REPORT_PROCUREMENT',
        'REPORT_SALES',
      ],
      mustChangePassword: false,
      lastPasswordChangedAt: '2026-10-14T09:00:00Z',
      version: 1,
    ),
    'po@scwms.dev': const UserProfile(
      id: '2',
      fullName: 'Sami Mansour',
      email: 'po@scwms.dev',
      role: UserRole.po,
      status: 'ACTIVE',
      warehouseIds: ['1', '2', '3'],
      warehouses: [
        WarehouseRef(id: '1', name: 'Central Hub', code: 'WH-01'),
        WarehouseRef(id: '2', name: 'North Depot', code: 'WH-02'),
        WarehouseRef(id: '3', name: 'East Warehouse', code: 'WH-03'),
      ],
      permissions: [
        'DASHBOARD_READ',
        'PRODUCT_READ',
        'WAREHOUSE_READ',
        'INVENTORY_READ',
        'ACCOUNT_MANAGE',
        'PREFERENCE_MANAGE',
        'PRODUCT_MANAGE',
        'PRODUCT_IMPORT',
        'SUPPLIER_READ',
        'SUPPLIER_MANAGE',
        'PURCHASE_READ',
        'PURCHASE_MANAGE',
        'PURCHASE_PAYMENT',
        'REPORT_PROCUREMENT',
      ],
      mustChangePassword: false,
      lastPasswordChangedAt: '2026-10-14T09:00:00Z',
      version: 1,
    ),
    'wo@scwms.dev': const UserProfile(
      id: '3',
      fullName: 'Omar Farooq',
      email: 'wo@scwms.dev',
      role: UserRole.wo,
      status: 'ACTIVE',
      warehouseIds: ['1', '2'],
      warehouses: [
        WarehouseRef(id: '1', name: 'Central Hub', code: 'WH-01'),
        WarehouseRef(id: '2', name: 'North Depot', code: 'WH-02'),
      ],
      permissions: [
        'DASHBOARD_READ',
        'PRODUCT_READ',
        'WAREHOUSE_READ',
        'INVENTORY_READ',
        'ACCOUNT_MANAGE',
        'PREFERENCE_MANAGE',
        'PURCHASE_READ',
        'RECEIPT_POST',
        'SALE_READ',
        'SHIPMENT_READ',
        'SHIPMENT_MANAGE',
        'MOVEMENT_READ',
        'REPORT_INVENTORY',
      ],
      mustChangePassword: false,
      lastPasswordChangedAt: '2026-10-14T09:00:00Z',
      version: 1,
    ),
    'so@scwms.dev': const UserProfile(
      id: '4',
      fullName: 'Nadia Kareem',
      email: 'so@scwms.dev',
      role: UserRole.so,
      status: 'ACTIVE',
      warehouseIds: ['1', '2', '3'],
      warehouses: [
        WarehouseRef(id: '1', name: 'Central Hub', code: 'WH-01'),
        WarehouseRef(id: '2', name: 'North Depot', code: 'WH-02'),
        WarehouseRef(id: '3', name: 'East Warehouse', code: 'WH-03'),
      ],
      permissions: [
        'DASHBOARD_READ',
        'PRODUCT_READ',
        'WAREHOUSE_READ',
        'INVENTORY_READ',
        'ACCOUNT_MANAGE',
        'PREFERENCE_MANAGE',
        'CUSTOMER_READ',
        'CUSTOMER_MANAGE',
        'SALE_READ',
        'SALE_MANAGE',
        'SHIPMENT_READ',
        'REPORT_SALES',
      ],
      mustChangePassword: false,
      lastPasswordChangedAt: '2026-10-14T09:00:00Z',
      version: 1,
    ),
    'firstlogin@scwms.dev': const UserProfile(
      id: '5',
      fullName: 'Lina Haddad',
      email: 'firstlogin@scwms.dev',
      role: UserRole.po,
      status: 'ACTIVE',
      warehouseIds: ['1'],
      warehouses: [WarehouseRef(id: '1', name: 'Central Hub', code: 'WH-01')],
      permissions: [
        'DASHBOARD_READ',
        'PRODUCT_READ',
        'WAREHOUSE_READ',
        'INVENTORY_READ',
        'ACCOUNT_MANAGE',
        'PREFERENCE_MANAGE',
        'PURCHASE_READ',
      ],
      mustChangePassword: true,
      lastPasswordChangedAt: '2026-10-14T09:00:00Z',
      version: 1,
    ),
  };

  @override
  Future<UserProfile?> restoreSession() async => _current;

  @override
  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final found = _accounts[normalized];
    if (found == null || password.isEmpty) {
      throw const ApiFailure(
        statusCode: 401,
        code: 'INVALID_CREDENTIALS',
        message: 'Invalid email or password',
      );
    }
    _current = found;
    return found;
  }

  @override
  Future<void> logout() async {
    _current = null;
  }

  @override
  Future<UserProfile> updateProfile({String? fullName, String? email}) async {
    final current = _current;
    if (current == null) {
      throw const ApiFailure(
        statusCode: 401,
        code: 'INVALID_SESSION',
        message: 'Login required',
      );
    }
    if (current.mustChangePassword) {
      throw const ApiFailure(
        statusCode: 403,
        code: 'PASSWORD_CHANGE_REQUIRED',
        message: 'Password change required before updating profile.',
      );
    }
    _current = current.copyWith(
      fullName: fullName?.trim(),
      email: email?.trim(),
      version: current.version + 1,
    );
    return _current!;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 12 || newPassword.length > 72) {
      throw const ApiFailure(
        statusCode: 400,
        code: 'VALIDATION_ERROR',
        message:
            'Password must be at least 12 characters and at most 72 UTF-8 bytes',
      );
    }
    _current = null;
  }

  @override
  Future<UserPreferences> getPreferences() async => _prefs;

  @override
  Future<UserPreferences> savePreferences(UserPreferences prefs) async {
    _prefs = prefs;
    return _prefs;
  }
}
