import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/router/app_router.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_repository.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_repository.dart';
import 'package:scwms_frontend/features/suppliers/data/supplier_repository.dart';
import 'package:scwms_frontend/features/warehouses/data/warehouse_repository.dart';
import 'package:scwms_frontend/main.dart';

ProviderContainer _phase3Container(FixtureAuthRepository authRepo) {
  return ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(authRepo),
      dashboardRepositoryProvider.overrideWithValue(
        FixtureDashboardRepository(),
      ),
      catalogRepositoryProvider.overrideWithValue(FixtureCatalogRepository()),
      supplierRepositoryProvider.overrideWithValue(FixtureSupplierRepository()),
      warehouseRepositoryProvider.overrideWithValue(
        FixtureWarehouseRepository(),
      ),
    ],
  );
}

void main() {
  testWidgets(
    'PO navigates S03 Products -> S04 Details and S05 Suppliers -> S06 Details',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final authRepo = FixtureAuthRepository();
      await authRepo.login(email: 'po@scwms.dev', password: 'pw');
      final container = _phase3Container(authRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ScwmsApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to S03 Products
      container.read(appRouterProvider).go('/products');
      await tester.pumpAndSettle();
      expect(find.text('+ Add Product'), findsOneWidget);
      expect(find.text('ThinkPad E16 Laptop'), findsOneWidget);

      // Open S03-Dialog
      await tester.tap(find.text('+ Add Product'));
      await tester.pumpAndSettle();
      expect(find.text('Add New Product'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Navigate to S04 Product Details
      container.read(appRouterProvider).go('/products/1');
      await tester.pumpAndSettle();
      expect(find.text('Inventory Availability Summary'), findsOneWidget);
      expect(find.text('Available to Sell'), findsOneWidget);

      // Navigate to S05 Suppliers
      container.read(appRouterProvider).go('/suppliers');
      await tester.pumpAndSettle();
      expect(find.text('+ Add Supplier'), findsOneWidget);
      expect(find.text('TechSource Distribution'), findsOneWidget);

      // Navigate to S06 Supplier Details
      container.read(appRouterProvider).go('/suppliers/1');
      await tester.pumpAndSettle();
      expect(find.text('Supplied Products & Pricing'), findsOneWidget);
      expect(find.text('Recent Purchase History'), findsOneWidget);
    },
  );

  testWidgets(
    'ADMIN navigates S10 Warehouses -> S11 Details and opens S11-Dialog',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final authRepo = FixtureAuthRepository();
      await authRepo.login(email: 'admin@scwms.dev', password: 'pw');
      final container = _phase3Container(authRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ScwmsApp(),
        ),
      );
      await tester.pumpAndSettle();

      // S10 Warehouses
      container.read(appRouterProvider).go('/warehouses');
      await tester.pumpAndSettle();
      expect(find.text('+ Add Warehouse'), findsOneWidget);
      expect(find.text('Central Hub'), findsOneWidget);

      // S11 Warehouse Details
      container.read(appRouterProvider).go('/warehouses/1');
      await tester.pumpAndSettle();
      expect(find.text('Warehouse Information'), findsOneWidget);
      expect(find.text('Incoming Purchase Orders'), findsOneWidget);
      expect(find.text('Assigned Employees'), findsOneWidget);

      // S11-Dialog Assign Employee
      await tester.tap(find.text('+ Assign Employee').first);
      await tester.pumpAndSettle();
      expect(find.text('Assign Employee to Central Hub'), findsOneWidget);
      expect(find.text('Save Assignment'), findsOneWidget);
    },
  );
}
