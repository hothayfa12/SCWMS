import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';

abstract class EmployeeRepository {
  Future<PaginatedResult<UserProfile>> listEmployees({
    int page = 0,
    int size = 20,
    String? q,
    String? role,
    String? status,
    String? sort,
  });

  Future<UserProfile> createEmployee({
    required String fullName,
    required String email,
    required String role,
    required String status,
    required String initialPassword,
    required List<String> warehouseIds,
  });

  Future<UserProfile> updateEmployee({
    required String id,
    required int expectedVersion,
    required String fullName,
    required String email,
    required String role,
    required String status,
    required List<String> warehouseIds,
  });

  Future<UserProfile> disableEmployee({
    required String id,
    required int expectedVersion,
    required String reason,
  });
}

class RemoteEmployeeRepository implements EmployeeRepository {
  RemoteEmployeeRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<UserProfile>> listEmployees({
    int page = 0,
    int size = 20,
    String? q,
    String? role,
    String? status,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/employees',
      queryParameters: {
        'page': page,
        'size': size,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (role != null && role.isNotEmpty) 'role': role,
        if (status != null && status.isNotEmpty) 'status': status,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, UserProfile.fromJson);
  }

  @override
  Future<UserProfile> createEmployee({
    required String fullName,
    required String email,
    required String role,
    required String status,
    required String initialPassword,
    required List<String> warehouseIds,
  }) async {
    final data = await _client.post(
      '/api/v1/employees',
      data: {
        'fullName': fullName.trim(),
        'email': email.trim(),
        'role': role,
        'status': status,
        'initialPassword': initialPassword,
        'warehouseIds': warehouseIds,
      },
    );
    return UserProfile.fromJson(data);
  }

  @override
  Future<UserProfile> updateEmployee({
    required String id,
    required int expectedVersion,
    required String fullName,
    required String email,
    required String role,
    required String status,
    required List<String> warehouseIds,
  }) async {
    final data = await _client.patch(
      '/api/v1/employees/$id',
      data: {
        'fullName': fullName.trim(),
        'email': email.trim(),
        'role': role,
        'status': status,
        'warehouseIds': warehouseIds,
        'expectedVersion': expectedVersion,
      },
    );
    return UserProfile.fromJson(data);
  }

  @override
  Future<UserProfile> disableEmployee({
    required String id,
    required int expectedVersion,
    required String reason,
  }) async {
    final data = await _client.post(
      '/api/v1/employees/$id/disable',
      data: {'reason': reason.trim(), 'expectedVersion': expectedVersion},
    );
    return UserProfile.fromJson(data);
  }
}

class FixtureEmployeeRepository implements EmployeeRepository {
  final List<UserProfile> _employees = [
    const UserProfile(
      id: '1',
      fullName: 'Ahmed Khalid',
      email: 'admin@scwms.local',
      role: UserRole.admin,
      status: 'ACTIVE',
      warehouseIds: [],
      warehouses: [],
      permissions: ['EMPLOYEE_MANAGE', 'AUDIT_VIEW'],
      mustChangePassword: false,
      version: 1,
    ),
    const UserProfile(
      id: '2',
      fullName: 'Omar Farooq',
      email: 'wo@scwms.local',
      role: UserRole.wo,
      status: 'ACTIVE',
      warehouseIds: ['1'],
      warehouses: [WarehouseRef(id: '1', code: 'WH-001', name: 'Central Hub')],
      permissions: ['INVENTORY_VIEW', 'SHIPMENT_MANAGE'],
      mustChangePassword: false,
      version: 1,
    ),
  ];

  @override
  Future<PaginatedResult<UserProfile>> listEmployees({
    int page = 0,
    int size = 20,
    String? q,
    String? role,
    String? status,
    String? sort,
  }) async {
    final needle = (q ?? '').trim().toLowerCase();
    final list =
        _employees.where((e) {
          if (role != null && role.isNotEmpty && e.role.apiValue != role) {
            return false;
          }
          if (status != null && status.isNotEmpty && e.status != status) {
            return false;
          }
          if (needle.isNotEmpty) {
            return e.fullName.toLowerCase().contains(needle) ||
                e.email.toLowerCase().contains(needle);
          }
          return true;
        }).toList();
    return PaginatedResult(
      items: list,
      page: page,
      size: size,
      totalElements: list.length,
      totalPages: 1,
    );
  }

  @override
  Future<UserProfile> createEmployee({
    required String fullName,
    required String email,
    required String role,
    required String status,
    required String initialPassword,
    required List<String> warehouseIds,
  }) async {
    if (initialPassword.length < 12) {
      throw const ApiFailure(
        statusCode: 400,
        code: 'VALIDATION_ERROR',
        message: 'Password must be at least 12 characters.',
      );
    }
    final created = UserProfile(
      id: '${_employees.length + 10}',
      fullName: fullName,
      email: email,
      role: UserRole.fromApi(role),
      status: status,
      warehouseIds: warehouseIds,
      warehouses:
          warehouseIds
              .map((w) => WarehouseRef(id: w, name: 'Warehouse #$w'))
              .toList(),
      permissions: const [],
      mustChangePassword: true,
      version: 0,
    );
    _employees.add(created);
    return created;
  }

  @override
  Future<UserProfile> updateEmployee({
    required String id,
    required int expectedVersion,
    required String fullName,
    required String email,
    required String role,
    required String status,
    required List<String> warehouseIds,
  }) async {
    final idx = _employees.indexWhere((e) => e.id == id);
    if (idx < 0) {
      throw const ApiFailure(
        statusCode: 404,
        code: 'NOT_FOUND',
        message: 'Employee not found.',
      );
    }
    final old = _employees[idx];
    final updated = UserProfile(
      id: old.id,
      fullName: fullName,
      email: email,
      role: UserRole.fromApi(role),
      status: status,
      warehouseIds: warehouseIds,
      warehouses:
          warehouseIds
              .map((w) => WarehouseRef(id: w, name: 'Warehouse #$w'))
              .toList(),
      permissions: old.permissions,
      mustChangePassword: old.mustChangePassword,
      version: old.version + 1,
    );
    _employees[idx] = updated;
    return updated;
  }

  @override
  Future<UserProfile> disableEmployee({
    required String id,
    required int expectedVersion,
    required String reason,
  }) async {
    final idx = _employees.indexWhere((e) => e.id == id);
    if (idx < 0) {
      throw const ApiFailure(
        statusCode: 404,
        code: 'NOT_FOUND',
        message: 'Employee not found.',
      );
    }
    final old = _employees[idx];
    final updated = UserProfile(
      id: old.id,
      fullName: old.fullName,
      email: old.email,
      role: old.role,
      status: 'INACTIVE',
      warehouseIds: old.warehouseIds,
      warehouses: old.warehouses,
      permissions: old.permissions,
      mustChangePassword: old.mustChangePassword,
      version: old.version + 1,
    );
    _employees[idx] = updated;
    return updated;
  }
}

final employeeRepositoryProvider = Provider<EmployeeRepository>((ref) {
  return RemoteEmployeeRepository(ref.watch(apiClientProvider));
});
