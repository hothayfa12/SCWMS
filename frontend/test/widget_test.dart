import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_repository.dart';
import 'package:scwms_frontend/main.dart';

ProviderContainer _createTestContainer({
  required FixtureAuthRepository authRepo,
}) {
  return ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(authRepo),
      dashboardRepositoryProvider.overrideWithValue(
        FixtureDashboardRepository(),
      ),
    ],
  );
}

void main() {
  testWidgets('S01 Login renders and authenticates into S02 Admin Dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final authRepo = FixtureAuthRepository();
    final container = _createTestContainer(authRepo: authRepo);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ScwmsApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('SCWMS'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'admin@scwms.dev');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'ValidPassword123',
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(
      find.text('Operational overview across all warehouses'),
      findsOneWidget,
    );
    expect(find.text('Pending Approvals'), findsWidgets);
    expect(find.text('Low Stock Alerts'), findsOneWidget);
    expect(find.text('Recent Activity'), findsOneWidget);
  });

  testWidgets(
    'Forced password change redirects user before accessing dashboard',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final authRepo = FixtureAuthRepository();
      await authRepo.login(email: 'firstlogin@scwms.dev', password: 'pw');
      final container = _createTestContainer(authRepo: authRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ScwmsApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Change Password'), findsOneWidget);
      expect(find.text('Update Password'), findsOneWidget);
      expect(find.text('Pending Approvals'), findsNothing);
    },
  );

  testWidgets('AppShell collapses sidebar at 900px and uses Drawer at 600px', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.devicePixelRatio = 1.0;

    final authRepo = FixtureAuthRepository();
    await authRepo.login(email: 'wo@scwms.dev', password: 'pw');
    final container = _createTestContainer(authRepo: authRepo);
    addTearDown(container.dispose);

    // 768..1023px => collapsed icon rail (no menu button, section labels hidden)
    tester.view.physicalSize = const Size(900, 900);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ScwmsApp()),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.menu), findsNothing);
    expect(find.text('OVERVIEW'), findsNothing);
    expect(find.text('Incoming Goods Awaiting Receipt'), findsOneWidget);

    // <768px => drawer navigation with menu icon in header
    tester.view.physicalSize = const Size(600, 900);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.menu), findsOneWidget);
  });
}
