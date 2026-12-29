import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/router/app_router.dart';
import 'package:scwms_frontend/app/theme/scwms_theme.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/auth/user_profile.dart';
import 'package:scwms_frontend/core/network/paginated_result.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_models.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_repository.dart';
import 'package:scwms_frontend/features/dashboard/presentation/dashboard_screen.dart';
import 'package:scwms_frontend/features/inventory/data/inventory_repository.dart';
import 'package:scwms_frontend/features/inventory/presentation/inventory_screen.dart';
import 'package:scwms_frontend/features/sales/data/sales_repository.dart';
import 'package:scwms_frontend/features/sales/presentation/sales_orders_screen.dart';
import 'package:scwms_frontend/features/warehouses/data/warehouse_repository.dart';
import 'package:scwms_frontend/main.dart';

class _MultiUnitWoDashboardRepo extends FixtureDashboardRepository {
  @override
  Future<DashboardPayload> fetchDashboard({
    required UserRole role,
    String period = 'MONTH',
    String? warehouseId,
  }) async {
    return const DashboardPayload(
      role: UserRole.wo,
      period: 'MONTH',
      metrics: [
        DashboardMetric(
          key: 'usablePhysicalStock:Pack',
          value: '9.000',
          label: 'Usable physical stock',
          unit: 'Pack',
        ),
        DashboardMetric(
          key: 'usablePhysicalStock:Piece',
          value: '24.000',
          label: 'Usable physical stock',
          unit: 'Piece',
        ),
        DashboardMetric(
          key: 'incomingAwaitingReceipt',
          value: 1,
          label: 'Incoming awaiting receipt',
        ),
        DashboardMetric(
          key: 'ordersToPrepare',
          value: 2,
          label: 'Orders to prepare',
        ),
        DashboardMetric(
          key: 'activeShipments',
          value: 1,
          label: 'Active shipments',
        ),
      ],
    );
  }
}

class _LongRowSalesRepo extends FixtureSalesRepository {
  @override
  Future<PaginatedResult<SalesOrderDetail>> listOrders({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? warehouseId,
    String? customerId,
    String? sort,
  }) async {
    return const PaginatedResult<SalesOrderDetail>(
      items: [
        SalesOrderDetail(
          id: '15',
          orderNumber: 'SO-2026-003BBAA9D8514E23',
          customerId: '6',
          customerName: '4-Role Audit Customer 7685E5',
          warehouseId: '1',
          warehouseName: 'Central Hub',
          createdAt: '2026-12-24T19:35:32Z',
          status: 'COMPLETED',
          currency: 'USD',
          total: '480.0000',
          reservedQuantity: '0',
          version: 4,
        ),
      ],
      page: 0,
      size: 20,
      totalElements: 1,
      totalPages: 1,
    );
  }
}

class _DamagedInventoryRepo extends FixtureInventoryRepository {
  @override
  Future<PaginatedResult<InventoryListItem>> listInventory({
    int page = 0,
    int size = 20,
    String? q,
    String? warehouseId,
    String? productId,
    String? stockStatus,
    String? sort,
  }) async {
    return const PaginatedResult<InventoryListItem>(
      items: [
        InventoryListItem(
          productId: '4',
          sku: 'WF4R-7685E5',
          productName: '4-Role Audit Scanner 7685E5',
          unit: 'Piece',
          warehouseId: '1',
          warehouseName: 'Central Hub',
          usablePhysical: '6',
          reserved: '0',
          available: '6',
          damaged: '2',
          incoming: '0',
          lowStockThreshold: '3',
          stockStatus: 'IN_STOCK',
        ),
        InventoryListItem(
          productId: '5',
          sku: 'SKU-ZERO-DMG',
          productName: 'Clean Item',
          unit: 'Piece',
          warehouseId: '1',
          warehouseName: 'Central Hub',
          usablePhysical: '12',
          reserved: '0',
          available: '12',
          damaged: '0',
          incoming: '0',
          lowStockThreshold: '2',
          stockStatus: 'IN_STOCK',
        ),
      ],
      page: 0,
      size: 20,
      totalElements: 2,
      totalPages: 1,
    );
  }
}

void main() {
  group('Fix 1 — Action-specific direct URL route authorization', () {
    Future<UserProfile> profileFor(String email) async {
      final repo = FixtureAuthRepository();
      return repo.login(email: email, password: 'pw');
    }

    test(
      'enforces action-specific permissions on create/edit/receive routes across all 4 roles',
      () async {
        final admin = await profileFor('admin@scwms.dev');
        final po = await profileFor('po@scwms.dev');
        final wo = await profileFor('wo@scwms.dev');
        final so = await profileFor('so@scwms.dev');

        // /purchase-orders/:id/receive -> WO (RECEIPT_POST) ONLY
        expect(wo.canAccessRoute('/purchase-orders/18/receive'), isTrue);
        expect(wo.canAccessRoute('/purchase-orders/18/receive/'), isTrue);
        expect(admin.canAccessRoute('/purchase-orders/18/receive'), isFalse);
        expect(po.canAccessRoute('/purchase-orders/18/receive'), isFalse);
        expect(so.canAccessRoute('/purchase-orders/18/receive'), isFalse);
        expect(
          admin.canAccessRoute('/purchase-orders/18/receive?tab=1'),
          isFalse,
        );

        // /sales-orders/new -> SO (SALE_MANAGE) ONLY
        expect(so.canAccessRoute('/sales-orders/new'), isTrue);
        expect(so.canAccessRoute('/sales-orders/new/'), isTrue);
        expect(admin.canAccessRoute('/sales-orders/new'), isFalse);
        expect(po.canAccessRoute('/sales-orders/new'), isFalse);
        expect(wo.canAccessRoute('/sales-orders/new'), isFalse);
        expect(wo.canAccessRoute('/sales-orders/new?warehouseId=1'), isFalse);

        // /purchase-orders/new & /purchase-orders/:id/edit -> PO (PURCHASE_MANAGE) ONLY
        expect(po.canAccessRoute('/purchase-orders/new'), isTrue);
        expect(po.canAccessRoute('/purchase-orders/18/edit'), isTrue);
        expect(admin.canAccessRoute('/purchase-orders/new'), isFalse);
        expect(admin.canAccessRoute('/purchase-orders/18/edit'), isFalse);
        expect(wo.canAccessRoute('/purchase-orders/new'), isFalse);
        expect(so.canAccessRoute('/purchase-orders/new'), isFalse);

        // Legitimate read-only access preserved
        expect(admin.canAccessRoute('/purchase-orders'), isTrue);
        expect(admin.canAccessRoute('/purchase-orders/18'), isTrue);
        expect(po.canAccessRoute('/purchase-orders/18'), isTrue);
        expect(wo.canAccessRoute('/purchase-orders/18'), isTrue);
        expect(admin.canAccessRoute('/sales-orders'), isTrue);
        expect(admin.canAccessRoute('/sales-orders/15'), isTrue);
        expect(wo.canAccessRoute('/sales-orders'), isTrue);
        expect(wo.canAccessRoute('/sales-orders/15'), isTrue);
        expect(so.canAccessRoute('/sales-orders/15'), isTrue);
      },
    );

    testWidgets(
      'GoRouter redirects ADMIN on /purchase-orders/18/receive and /sales-orders/new to Access Denied',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'admin@scwms.dev', password: 'pw');
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            dashboardRepositoryProvider.overrideWithValue(
              FixtureDashboardRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const ScwmsApp(),
          ),
        );
        await tester.pumpAndSettle();

        container.read(appRouterProvider).go('/purchase-orders/18/receive');
        await tester.pumpAndSettle();
        expect(find.text('Access Denied'), findsWidgets);

        container.read(appRouterProvider).go('/sales-orders/new');
        await tester.pumpAndSettle();
        expect(find.text('Access Denied'), findsWidgets);
      },
    );

    testWidgets(
      'GoRouter redirects WO on /sales-orders/new to Access Denied',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final woRepo = FixtureAuthRepository();
        await woRepo.login(email: 'wo@scwms.dev', password: 'pw');
        final woContainer = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(woRepo),
            dashboardRepositoryProvider.overrideWithValue(
              FixtureDashboardRepository(),
            ),
          ],
        );
        addTearDown(woContainer.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: woContainer,
            child: const ScwmsApp(),
          ),
        );
        await tester.pumpAndSettle();

        woContainer.read(appRouterProvider).go('/sales-orders/new');
        await tester.pumpAndSettle();
        expect(find.text('Access Denied'), findsWidgets);
      },
    );

    testWidgets(
      'GoRouter redirects PO on /purchase-orders/18/receive to Access Denied',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final poRepo = FixtureAuthRepository();
        await poRepo.login(email: 'po@scwms.dev', password: 'pw');
        final poContainer = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(poRepo),
            dashboardRepositoryProvider.overrideWithValue(
              FixtureDashboardRepository(),
            ),
          ],
        );
        addTearDown(poContainer.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: poContainer,
            child: const ScwmsApp(),
          ),
        );
        await tester.pumpAndSettle();

        poContainer.read(appRouterProvider).go('/purchase-orders/18/receive');
        await tester.pumpAndSettle();
        expect(find.text('Access Denied'), findsWidgets);
      },
    );
  });

  group('Fix 2 — Warehouse Dashboard multi-unit stock grouping', () {
    test(
      'formatWarehouseStockByUnit groups multiple units separately without summing',
      () {
        final multi = formatWarehouseStockByUnit(const [
          DashboardMetric(
            key: 'usablePhysicalStock:Pack',
            value: '9.000',
            label: 'Usable physical stock',
            unit: 'Pack',
          ),
          DashboardMetric(
            key: 'usablePhysicalStock:Piece',
            value: '24.000',
            label: 'Usable physical stock',
            unit: 'Piece',
          ),
        ], warehouseCount: 1);
        expect(multi.displayValue, '9 Pack · 24 Piece');
        expect(multi.hasMultipleUnits, isTrue);
        expect(multi.subtitle, contains('Grouped by unit'));

        final single = formatWarehouseStockByUnit(const [
          DashboardMetric(
            key: 'usablePhysicalStock:Box',
            value: '15',
            label: 'Usable physical stock',
            unit: 'Box',
          ),
        ], warehouseCount: 2);
        expect(single.displayValue, '15 Box');
        expect(single.hasMultipleUnits, isFalse);

        final empty = formatWarehouseStockByUnit(const [], warehouseCount: 1);
        expect(empty.displayValue, '0');
      },
    );

    testWidgets(
      'WO Dashboard displays all unit buckets (9 Pack · 24 Piece) without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'wo@scwms.dev', password: 'pw');
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            dashboardRepositoryProvider.overrideWithValue(
              _MultiUnitWoDashboardRepo(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(authControllerProvider.notifier).bootstrap();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ScwmsTheme.light(),
              darkTheme: ScwmsTheme.dark(),
              home: const Scaffold(body: DashboardScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('9 Pack · 24 Piece'), findsOneWidget);
        expect(find.text('33'), findsNothing);
      },
    );
  });

  group('Fix 3 — Dark Mode damaged quantity contrast', () {
    testWidgets('uses errorFg (#991B1B) in Light Mode', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final authRepo = FixtureAuthRepository();
      await authRepo.login(email: 'wo@scwms.dev', password: 'pw');
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          inventoryRepositoryProvider.overrideWithValue(
            _DamagedInventoryRepo(),
          ),
          warehouseRepositoryProvider.overrideWithValue(
            FixtureWarehouseRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authControllerProvider.notifier).bootstrap();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ScwmsTheme.light(),
            home: const Scaffold(body: InventoryScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(
        find.byKey(const ValueKey('damaged_qty_WF4R-7685E5')),
      );
      expect(text.style?.color, ScwmsColors.errorFg);
    });

    testWidgets(
      'uses high-contrast light red token (#FCA5A5) in Dark Mode',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'wo@scwms.dev', password: 'pw');
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            inventoryRepositoryProvider.overrideWithValue(
              _DamagedInventoryRepo(),
            ),
            warehouseRepositoryProvider.overrideWithValue(
              FixtureWarehouseRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(authControllerProvider.notifier).bootstrap();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ScwmsTheme.dark(),
              home: const Scaffold(body: InventoryScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final text = tester.widget<Text>(
          find.byKey(const ValueKey('damaged_qty_WF4R-7685E5')),
        );
        expect(text.style?.color, const Color(0xFFFCA5A5));
        expect(text.style?.color, isNot(ScwmsColors.errorFg));
      },
    );
  });

  group('Fix 4 — Sales Orders table Status column layout', () {
    testWidgets(
      'keeps Status badge and View action cleanly visible at 1440px and overflow-free on tablet/mobile',
      (tester) async {
        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'so@scwms.dev', password: 'pw');

        for (final size in const [
          Size(1440, 900),
          Size(1024, 900),
          Size(390, 844),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final container = ProviderContainer(
            overrides: [
              authRepositoryProvider.overrideWithValue(authRepo),
              salesRepositoryProvider.overrideWithValue(_LongRowSalesRepo()),
              warehouseRepositoryProvider.overrideWithValue(
                FixtureWarehouseRepository(),
              ),
            ],
          );
          await container.read(authControllerProvider.notifier).bootstrap();

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: ScwmsTheme.light(),
                home: const Scaffold(body: SalesOrdersScreen()),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Completed'), findsOneWidget);
          expect(find.text('View'), findsOneWidget);

          if (size.width == 1440) {
            final statusRect = tester.getRect(find.text('Completed'));
            final viewRect = tester.getRect(find.text('View'));
            expect(statusRect.right, lessThanOrEqualTo(1440));
            expect(viewRect.right, lessThanOrEqualTo(1440));
          }

          container.dispose();
        }
        tester.view.resetPhysicalSize();
      },
    );
  });
}
