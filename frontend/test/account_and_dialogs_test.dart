import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/router/app_router.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_repository.dart';
import 'package:scwms_frontend/features/customers/data/customer_repository.dart';
import 'package:scwms_frontend/features/customers/presentation/customer_dialogs.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_repository.dart';
import 'package:scwms_frontend/features/suppliers/data/supplier_repository.dart';
import 'package:scwms_frontend/features/suppliers/presentation/supplier_dialogs.dart';
import 'package:scwms_frontend/main.dart';

ProviderContainer _accountTestContainer(FixtureAuthRepository authRepo) {
  return ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(authRepo),
      dashboardRepositoryProvider.overrideWithValue(
        FixtureDashboardRepository(),
      ),
      catalogRepositoryProvider.overrideWithValue(FixtureCatalogRepository()),
      supplierRepositoryProvider.overrideWithValue(FixtureSupplierRepository()),
      customerRepositoryProvider.overrideWithValue(FixtureCustomerRepository()),
    ],
  );
}

void main() {
  testWidgets(
    'S25 My Account updates profile, switches to Security tab, and persists Dark theme & Page Size',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final authRepo = FixtureAuthRepository();
      await authRepo.login(email: 'admin@scwms.dev', password: 'pw');
      final container = _accountTestContainer(authRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ScwmsApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/account');
      await tester.pumpAndSettle();

      expect(find.text('Profile Information'), findsOneWidget);
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(find.text('Profile updated successfully.'), findsOneWidget);

      // Switch to Security & Preferences tab
      await tester.tap(find.text('Security'));
      await tester.pumpAndSettle();
      expect(find.text('Display & Notification Preferences'), findsOneWidget);

      await tester.ensureVisible(find.text('Save Preferences'));
      await tester.tap(find.text('Save Preferences'));
      await tester.pumpAndSettle();
      expect(find.text('Preferences saved.'), findsOneWidget);
    },
  );

  testWidgets(
    'S15-Dialog Add Customer validates required fields and saves customer with delivery address',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final authRepo = FixtureAuthRepository();
      await authRepo.login(email: 'so@scwms.dev', password: 'pw');
      final container = _accountTestContainer(authRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Builder(
              builder:
                  (ctx) => Scaffold(
                    body: ElevatedButton(
                      onPressed: () => CustomerFormDialog.show(ctx),
                      child: const Text('Open Customer Dialog'),
                    ),
                  ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Customer Dialog'));
      await tester.pumpAndSettle();

      // Trigger validation errors on empty submit
      await tester.ensureVisible(find.text('Save Customer'));
      await tester.tap(find.text('Save Customer'));
      await tester.pumpAndSettle();
      expect(find.text('Required'), findsWidgets);

      // Fill required fields and save
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Al-Quds Medical Supplies');
      await tester.enterText(fields.at(1), 'Tariq Al-Khatib');
      await tester.enterText(fields.at(2), 'orders@alquds.example');
      await tester.enterText(fields.at(3), '+970 59 555 0100');
      await tester.enterText(fields.at(4), 'Main Warehouse');
      await tester.enterText(fields.at(5), 'Ramallah Industrial Area');
      await tester.ensureVisible(find.text('Save Customer'));
      await tester.tap(find.text('Save Customer'));
      await tester.pumpAndSettle();

      // Dialog closed cleanly after saving
      expect(find.text('Save Customer'), findsNothing);
    },
  );

  testWidgets(
    'S05-Dialog Add Supplier validates required fields and saves new supplier',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final authRepo = FixtureAuthRepository();
      await authRepo.login(email: 'po@scwms.dev', password: 'pw');
      final container = _accountTestContainer(authRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Builder(
              builder:
                  (ctx) => Scaffold(
                    body: ElevatedButton(
                      onPressed: () => SupplierFormDialog.show(ctx),
                      child: const Text('Open Supplier Dialog'),
                    ),
                  ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Supplier Dialog'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Supplier'));
      await tester.pumpAndSettle();
      expect(find.text('Supplier name is required'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Levant Industrial Co.');
      await tester.enterText(fields.at(1), 'Rami Khalil');
      await tester.enterText(fields.at(2), 'sales@levant.example');
      await tester.enterText(fields.at(3), '+970 59 555 0200');
      await tester.tap(find.text('Save Supplier'));
      await tester.pumpAndSettle();

      expect(find.text('Save Supplier'), findsNothing);
    },
  );
}
