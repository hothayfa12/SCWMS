import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/router/app_router.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/errors/api_exception.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_repository.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_repository.dart';
import 'package:scwms_frontend/features/inventory/data/inventory_repository.dart';
import 'package:scwms_frontend/features/procurement/data/purchase_models.dart';
import 'package:scwms_frontend/features/procurement/data/purchase_repository.dart';
import 'package:scwms_frontend/features/suppliers/data/supplier_repository.dart';
import 'package:scwms_frontend/features/warehouses/data/warehouse_repository.dart';
import 'package:scwms_frontend/main.dart';

ProviderContainer _phase4Container(FixtureAuthRepository authRepo) {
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
      purchaseRepositoryProvider.overrideWithValue(FixturePurchaseRepository()),
      inventoryRepositoryProvider.overrideWithValue(
        FixtureInventoryRepository(),
      ),
    ],
  );
}

void main() {
  test(
    'FixturePurchaseRepository enforces version conflict and idempotency',
    () async {
      final repo = FixturePurchaseRepository();
      // Stale expectedVersion must throw 409 VERSION_CONFLICT
      await expectLater(
        repo.approveOrder('142', 999),
        throwsA(
          isA<ApiFailure>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.code, 'code', 'VERSION_CONFLICT'),
        ),
      );

      // Valid approval increments version & moves to AWAITING_CONFIRMATION
      final approved = await repo.approveOrder('142', 2);
      expect(approved.status, 'AWAITING_CONFIRMATION');
      expect(approved.version, 3);

      // Duplicate receive with same idempotency key does not fail or double-apply
      final key = 'idem-receipt-1';
      final r1 = await repo.receiveGoods(
        orderId: '136',
        expectedVersion: 4,
        items: const [
          ReceiptLineInput(
            purchaseOrderItemId: '1004',
            acceptedQty: '28',
            damagedQty: '2',
          ),
        ],
        idempotencyKey: key,
      );
      expect(r1.status, 'RECEIVED');
      final r2 = await repo.receiveGoods(
        orderId: '136',
        expectedVersion: 4,
        items: const [
          ReceiptLineInput(
            purchaseOrderItemId: '1004',
            acceptedQty: '28',
            damagedQty: '2',
          ),
        ],
        idempotencyKey: key,
      );
      expect(r2.status, 'RECEIVED');
    },
  );

  testWidgets(
    'ADMIN views S07, S09, opens S09-Dialog; WO views S12, S13, S14',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final authRepo = FixtureAuthRepository();
      await authRepo.login(email: 'admin@scwms.dev', password: 'pw');
      final container = _phase4Container(authRepo);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ScwmsApp(),
        ),
      );
      await tester.pumpAndSettle();

      // S07 Purchase Orders List
      container.read(appRouterProvider).go('/purchase-orders');
      await tester.pumpAndSettle();
      expect(find.text('PO-2026-0142'), findsOneWidget);

      // S09 Purchase Order Details
      container.read(appRouterProvider).go('/purchase-orders/142');
      await tester.pumpAndSettle();
      expect(find.text('Approve Order'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);

      // Open S09-Dialog
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm Rejection'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // ADMIN cannot directly access WO-only S12 Receive Goods route
      container.read(appRouterProvider).go('/purchase-orders/136/receive');
      await tester.pumpAndSettle();
      expect(find.text('Access Denied'), findsWidgets);

      // Switch to WO to verify S12 Receive Goods, S13 Inventory, S14 Stock Movements
      await container
          .read(authControllerProvider.notifier)
          .login(email: 'wo@scwms.dev', password: 'pw');
      await tester.pumpAndSettle();

      // S12 Receive Goods (WO-authorized)
      container.read(appRouterProvider).go('/purchase-orders/136/receive');
      await tester.pumpAndSettle();
      expect(find.text('Confirm Actual Receipt'), findsOneWidget);

      // S13 Inventory
      container.read(appRouterProvider).go('/inventory');
      await tester.pumpAndSettle();
      expect(find.text('ThinkPad E16 Laptop'), findsOneWidget);

      // S14 Stock Movements
      container.read(appRouterProvider).go('/inventory/movements');
      await tester.pumpAndSettle();
      expect(find.text('Goods Receipt'), findsOneWidget);
    },
  );
}
