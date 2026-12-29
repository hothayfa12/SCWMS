import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:scwms_frontend/app/theme/scwms_theme.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/auth/user_profile.dart';
import 'package:scwms_frontend/core/errors/api_exception.dart';
import 'package:scwms_frontend/features/audit/data/audit_repository.dart';
import 'package:scwms_frontend/features/audit/presentation/audit_log_screen.dart';
import 'package:scwms_frontend/features/employees/data/employee_repository.dart';
import 'package:scwms_frontend/features/employees/presentation/employees_screen.dart';
import 'package:scwms_frontend/features/reports/data/report_repository.dart';
import 'package:scwms_frontend/features/reports/presentation/reports_screen.dart';
import 'package:scwms_frontend/features/warehouses/data/warehouse_repository.dart';

const _adminUser = UserProfile(
  id: '1',
  fullName: 'Ahmed Khalid',
  email: 'admin@scwms.local',
  role: UserRole.admin,
  status: 'ACTIVE',
  mustChangePassword: false,
  warehouseIds: [],
  warehouses: [],
  permissions: ['EMPLOYEE_MANAGE', 'AUDIT_VIEW', 'REPORT_VIEW'],
);

const _soUser = UserProfile(
  id: '3',
  fullName: 'Omar Hassan',
  email: 'so@scwms.local',
  role: UserRole.so,
  status: 'ACTIVE',
  mustChangePassword: false,
  warehouseIds: ['1'],
  warehouses: [WarehouseRef(id: '1', code: 'WH-01', name: 'Central Hub')],
  permissions: ['REPORT_VIEW'],
);

class _FakeAuth extends AuthController {
  _FakeAuth(UserProfile user) : super(FixtureAuthRepository()) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }
}

Widget _wrap({required Widget child, UserProfile user = _adminUser}) {
  return ProviderScope(
    key: ValueKey('${user.role}_${child.runtimeType}'),
    overrides: [
      authControllerProvider.overrideWith((_) => _FakeAuth(user)),
      reportRepositoryProvider.overrideWithValue(FixtureReportRepository()),
      employeeRepositoryProvider.overrideWithValue(FixtureEmployeeRepository()),
      auditRepositoryProvider.overrideWithValue(FixtureAuditRepository()),
      warehouseRepositoryProvider.overrideWithValue(
        FixtureWarehouseRepository(),
      ),
    ],
    child: MaterialApp(theme: ScwmsTheme.light(), home: Scaffold(body: child)),
  );
}

void main() {
  testWidgets('S22 Reports shows all 3 tabs for ADMIN and only Sales for SO', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(child: const ReportsScreen(), user: _adminUser),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Sales'), findsOneWidget);
    expect(find.text('Procurement'), findsOneWidget);
    expect(find.text('Export CSV'), findsOneWidget);
    expect(find.text('SKU-1042'), findsOneWidget);

    await tester.pumpWidget(_wrap(child: const ReportsScreen(), user: _soUser));
    await tester.pumpAndSettle();

    expect(find.text('Sales'), findsOneWidget);
    expect(find.text('Inventory'), findsNothing);
    expect(find.text('Procurement'), findsNothing);
    expect(find.text('SO-2026-0412'), findsOneWidget);
  });

  testWidgets('S23 Employees renders list and opens S23-Dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(child: const EmployeesScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Employees'), findsOneWidget);
    expect(find.text('+ Add Employee'), findsOneWidget);
    expect(find.text('Ahmed Khalid'), findsOneWidget);
    expect(find.text('Omar Farooq'), findsOneWidget);

    await tester.tap(find.text('+ Add Employee'));
    await tester.pumpAndSettle();
    expect(find.text('Add Employee'), findsOneWidget);
    expect(find.text('Save Employee'), findsOneWidget);
  });

  testWidgets('S24 Audit Log renders read-only audit records for ADMIN', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(child: const AuditLogScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Audit Log'), findsOneWidget);
    expect(find.text('PO-2026-0142'), findsOneWidget);
    expect(find.text('SH-2026-0412'), findsOneWidget);
  });

  test('FixtureEmployeeRepository enforces 12-char password policy', () async {
    final repo = FixtureEmployeeRepository();
    await expectLater(
      repo.createEmployee(
        fullName: 'Test User',
        email: 'test@scwms.local',
        role: 'WO',
        status: 'ACTIVE',
        initialPassword: 'short',
        warehouseIds: const ['1'],
      ),
      throwsA(
        isA<ApiFailure>().having((e) => e.code, 'code', 'VALIDATION_ERROR'),
      ),
    );
  });
}
