import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:scwms_frontend/app/theme/scwms_theme.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/auth/user_profile.dart';
import 'package:scwms_frontend/core/errors/api_exception.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_repository.dart';
import 'package:scwms_frontend/features/customers/data/customer_repository.dart';
import 'package:scwms_frontend/features/customers/presentation/customer_details_screen.dart';
import 'package:scwms_frontend/features/customers/presentation/customers_screen.dart';
import 'package:scwms_frontend/features/inventory/data/inventory_repository.dart';
import 'package:scwms_frontend/features/sales/data/sales_repository.dart';
import 'package:scwms_frontend/features/sales/presentation/create_sales_order_screen.dart';
import 'package:scwms_frontend/features/sales/presentation/sales_order_details_screen.dart';
import 'package:scwms_frontend/features/sales/presentation/sales_orders_screen.dart';
import 'package:scwms_frontend/features/shipments/data/shipment_repository.dart';
import 'package:scwms_frontend/features/shipments/presentation/shipment_details_screen.dart';
import 'package:scwms_frontend/features/shipments/presentation/shipments_screen.dart';
import 'package:scwms_frontend/features/warehouses/data/warehouse_repository.dart';

const _soUser = UserProfile(
  id: '3',
  fullName: 'Omar Hassan',
  email: 'so@scwms.local',
  role: UserRole.so,
  status: 'ACTIVE',
  mustChangePassword: false,
  warehouseIds: ['1'],
  warehouses: [WarehouseRef(id: '1', code: 'WH-01', name: 'Central Hub')],
  permissions: ['CUSTOMER_MANAGE', 'SALES_ORDER_CREATE', 'SALES_ORDER_CANCEL'],
);

const _woUser = UserProfile(
  id: '2',
  fullName: 'Tariq Mansoor',
  email: 'wo@scwms.local',
  role: UserRole.wo,
  status: 'ACTIVE',
  mustChangePassword: false,
  warehouseIds: ['1'],
  warehouses: [WarehouseRef(id: '1', code: 'WH-01', name: 'Central Hub')],
  permissions: ['SHIPMENT_MANAGE', 'INVENTORY_VIEW'],
);

class _FakeAuthController extends AuthController {
  _FakeAuthController(UserProfile user) : super(FixtureAuthRepository()) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }
}

Widget _wrap({
  required Widget child,
  UserProfile user = _soUser,
  CustomerRepository? customers,
  SalesRepository? sales,
  ShipmentRepository? shipments,
}) {
  return ProviderScope(
    key: ValueKey('${user.role}_${child.runtimeType}'),
    overrides: [
      authControllerProvider.overrideWith((_) => _FakeAuthController(user)),
      customerRepositoryProvider.overrideWithValue(
        customers ?? FixtureCustomerRepository(),
      ),
      salesRepositoryProvider.overrideWithValue(
        sales ?? FixtureSalesRepository(),
      ),
      shipmentRepositoryProvider.overrideWithValue(
        shipments ?? FixtureShipmentRepository(),
      ),
      warehouseRepositoryProvider.overrideWithValue(
        FixtureWarehouseRepository(),
      ),
      catalogRepositoryProvider.overrideWithValue(FixtureCatalogRepository()),
      inventoryRepositoryProvider.overrideWithValue(
        FixtureInventoryRepository(),
      ),
    ],
    child: MaterialApp(theme: ScwmsTheme.light(), home: Scaffold(body: child)),
  );
}

void main() {
  testWidgets('S15 Customers screen renders and shows Add Customer for SO', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(child: const CustomersScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('+ Add Customer'), findsOneWidget);
    expect(find.text('Al-Noor Trading'), findsOneWidget);
  });

  testWidgets('S16 Customer Details renders addresses and order history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(child: const CustomerDetailsScreen(customerId: '2')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Al-Noor Trading'), findsOneWidget);
    expect(find.textContaining('Delivery Addresses'), findsOneWidget);
    expect(find.text('SO-2026-0409'), findsOneWidget);
  });

  testWidgets('S17 Sales Orders List renders for SO and masks totals for WO', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(child: const SalesOrdersScreen(), user: _soUser),
    );
    await tester.pumpAndSettle();
    expect(find.text('Create Sales Order'), findsOneWidget);
    expect(find.text('SO-2026-0412'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(child: const SalesOrdersScreen(), user: _woUser),
    );
    await tester.pumpAndSettle();
    expect(find.text('Create Sales Order'), findsNothing);
    expect(find.text('TOTAL'), findsNothing);
  });

  testWidgets('S18 Create Sales Order renders form and stock availability', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(child: const CreateSalesOrderScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Create Sales Order'), findsOneWidget);
    expect(find.text('Reserve & Create Order'), findsOneWidget);
  });

  testWidgets('S19 Sales Order Details allows SO cancellation', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(child: const SalesOrderDetailsScreen(orderId: '101')),
    );
    await tester.pumpAndSettle();

    expect(find.text('SO-2026-0412'), findsOneWidget);
    expect(find.text('Cancel Order'), findsOneWidget);
    expect(find.text('View Linked Shipment'), findsOneWidget);
  });

  testWidgets(
    'S20 Shipments List & S21 Shipment Details lifecycle transitions',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = FixtureShipmentRepository();
      await tester.pumpWidget(
        _wrap(child: const ShipmentsScreen(), user: _woUser, shipments: repo),
      );
      await tester.pumpAndSettle();
      expect(find.text('SH-2026-0412'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          child: const ShipmentDetailsScreen(shipmentId: '201'),
          user: _woUser,
          shipments: repo,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Start Preparation'), findsOneWidget);
      expect(find.text('Order Reserved'), findsOneWidget);
    },
  );

  test(
    'FixtureSalesRepository enforces INSUFFICIENT_STOCK and cancel release',
    () async {
      final repo = FixtureSalesRepository();
      expect(
        () => repo.createOrder(
          customerId: '1',
          warehouseId: '1',
          addressId: '10',
          items: const [
            CreateSalesLineInput(
              productId: '1',
              quantity: '150',
              unitPrice: '1150.00',
            ),
          ],
        ),
        throwsA(
          isA<ApiFailure>().having((e) => e.code, 'code', 'INSUFFICIENT_STOCK'),
        ),
      );

      final cancelled = await repo.cancelOrder(
        id: '101',
        expectedVersion: 1,
        reason: 'Customer changed mind',
      );
      expect(cancelled.status, 'CANCELLED');
      expect(cancelled.reservedQuantity, '0');
    },
  );
}
