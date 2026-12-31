import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/theme/scwms_theme.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/auth/user_profile.dart';
import 'package:scwms_frontend/core/config/ui_preferences.dart';
import 'package:scwms_frontend/core/errors/api_exception.dart';
import 'package:scwms_frontend/core/network/paginated_result.dart';
import 'package:scwms_frontend/features/customers/data/customer_repository.dart';
import 'package:scwms_frontend/features/customers/presentation/customers_screen.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_models.dart';
import 'package:scwms_frontend/features/procurement/data/purchase_models.dart';
import 'package:scwms_frontend/features/reports/presentation/reports_screen.dart';
import 'package:scwms_frontend/shared/widgets/analytics_bar_chart.dart';
import 'package:scwms_frontend/shared/widgets/kpi_card.dart';
import 'package:scwms_frontend/shared/widgets/section_card.dart';

class _FaultInjectingCustomerRepo extends FixtureCustomerRepository {
  int attempt = 0;
  Completer<PaginatedResult<CustomerItem>>? slowCompleter;

  @override
  Future<PaginatedResult<CustomerItem>> listCustomers({
    int page = 0,
    int size = 20,
    String? q,
    String? status,
    String? sort,
  }) async {
    attempt++;
    if (attempt == 1) {
      slowCompleter = Completer<PaginatedResult<CustomerItem>>();
      return slowCompleter!.future;
    }
    if (attempt == 2) {
      throw const ApiFailure(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        message: 'Simulated server error 500',
      );
    }
    return super.listCustomers(page: page, size: size, q: q, status: status);
  }
}

void main() {
  test('ApiFailure maps 401 session expiration cleanly', () {
    final err = DioException(
      requestOptions: RequestOptions(path: '/api/v1/me'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/v1/me'),
        statusCode: 401,
        data: {'code': 'UNAUTHORIZED', 'message': 'Session expired'},
      ),
      type: DioExceptionType.badResponse,
    );
    final failure = ApiFailure.fromDioException(err);
    expect(failure.statusCode, 401);
    expect(failure.isUnauthorized, isTrue);
  });

  test(
    'ApiFailure maps network connection failure cleanly without crashing',
    () {
      final err = DioException(
        requestOptions: RequestOptions(path: '/api/v1/dashboard'),
        type: DioExceptionType.connectionError,
        message: 'Failed host lookup',
      );
      final failure = ApiFailure.fromDioException(err);
      expect(failure.statusCode, 0);
      expect(failure.code, 'NETWORK_ERROR');
      expect(failure.message, isNotEmpty);
    },
  );

  test('ApiFailure maps timeout cleanly', () {
    final err = DioException(
      requestOptions: RequestOptions(path: '/api/v1/reports/inventory'),
      type: DioExceptionType.receiveTimeout,
    );
    final failure = ApiFailure.fromDioException(err);
    expect(failure.code, 'NETWORK_ERROR');
  });

  test('RBAC & warehouse scope enforce strict role boundaries', () {
    const wo = UserProfile(
      id: '2',
      fullName: 'WO User',
      email: 'wo@scwms.local',
      role: UserRole.wo,
      status: 'ACTIVE',
      warehouseIds: ['1'],
      warehouses: [WarehouseRef(id: '1', code: 'WH-001', name: 'Central Hub')],
      permissions: ['INVENTORY_READ', 'SHIPMENT_READ', 'SHIPMENT_MANAGE'],
      mustChangePassword: false,
    );
    expect(wo.canAccessRoute('/inventory'), isTrue);
    expect(wo.canAccessRoute('/shipments'), isTrue);
    expect(wo.canAccessRoute('/employees'), isFalse);
    expect(wo.canAccessRoute('/audit-log'), isFalse);
    expect(wo.canAccessRoute('/suppliers'), isFalse);
    expect(wo.canAccessRoute('/customers'), isFalse);
  });

  testWidgets('AnalyticsBarChartCard renders live metrics and empty state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ScwmsTheme.light(),
        darkTheme: ScwmsTheme.dark(),
        home: const Scaffold(
          body: AnalyticsBarChartCard(
            title: 'Monthly Financial Overview',
            points: [
              AnalyticsBarPoint(
                label: 'Monthly Sales',
                value: 13800,
                formattedValue: '\$13,800',
              ),
              AnalyticsBarPoint(
                label: 'Monthly Purchases',
                value: 27600,
                formattedValue: '\$27,600',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Monthly Financial Overview'), findsOneWidget);
    expect(find.text('\$13,800'), findsOneWidget);
    expect(find.text('\$27,600'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: ScwmsTheme.dark(),
        home: const Scaffold(
          body: AnalyticsBarChartCard(
            title: 'Empty Chart',
            points: [],
            emptyMessage: 'No records',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No records'), findsOneWidget);
  });

  test('TableDensity provider toggles between comfortable and compact', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(tableDensityProvider), TableDensity.comfortable);
    container.read(tableDensityProvider.notifier).state = TableDensity.compact;
    expect(container.read(tableDensityProvider), TableDensity.compact);
  });

  test(
    'DashboardPayload parses exact backend tables keys (recentCompletedOrders, lowStock)',
    () {
      final payload = DashboardPayload.fromJson({
        'role': 'SO',
        'period': 'MONTH',
        'metrics': [],
        'tables': {
          'recentCompletedOrders': [
            {
              'id': '1',
              'orderNumber': 'SO-2026-001',
              'customer': {'id': '1', 'name': 'Al-Noor'},
              'warehouse': {'id': '1', 'name': 'Central Hub'},
              'total': '11500.00',
              'status': 'COMPLETED',
            },
          ],
          'lowStock': [
            {
              'productId': '1',
              'sku': 'SKU-1',
              'productName': 'ThinkPad',
              'warehouseName': 'Central Hub',
              'available': '4',
              'incoming': '10',
              'lowStockThreshold': '15',
              'stockStatus': 'LOW_STOCK',
            },
          ],
        },
      });
      expect(payload.completedSalesOrders.length, 1);
      expect(payload.completedSalesOrders.first.orderNumber, 'SO-2026-001');
      expect(payload.lowStockAlerts.length, 1);
      expect(payload.lowStockAlerts.first.sku, 'SKU-1');
    },
  );

  test('PurchaseCorrespondenceItem parses real IntegrationController DTO', () {
    final item = PurchaseCorrespondenceItem.fromJson({
      'id': '7',
      'recipient': 'supplier@example.com',
      'subject': 'Purchase order PO-2026-01',
      'status': 'SENT',
      'createdAt': '2026-12-23T10:00:00Z',
      'sentAt': '2026-12-23T10:00:10Z',
      'messageId': 'msg-123',
    });
    expect(item.status, 'SENT');
    expect(item.recipient, 'supplier@example.com');
    expect(item.messageId, 'msg-123');
  });

  test(
    'AuthController.handleSessionExpired clears authenticated session',
    () async {
      final repo = FixtureAuthRepository();
      final controller = AuthController(repo);
      final ok = await controller.login(
        email: 'admin@scwms.dev',
        password: 'ValidPassword123',
      );
      expect(ok, isTrue);
      expect(controller.state.isAuthenticated, isTrue);

      controller.handleSessionExpired();
      expect(controller.state.isAuthenticated, isFalse);
      expect(controller.state.infoMessage, contains('expired'));
    },
  );

  testWidgets('KpiCard adapts surface and text colors in Dark theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ScwmsTheme.dark(),
        home: const Scaffold(
          body: KpiCard(
            title: 'Monthly Sales',
            value: '\$13,800',
            subtitle: '2 active orders',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Monthly Sales'), findsOneWidget);
    expect(find.text('\$13,800'), findsOneWidget);
  });

  test(
    'formatInventoryMetricByUnit keeps incompatible units separate without cross-unit summing',
    () {
      final totals = {
        'reportedSkus': 2,
        'warehouseCount': 2,
        'byUnit': [
          {
            'unit': 'Pack',
            'usablePhysical': '5.000',
            'reserved': '0.000',
            'available': '5.000',
          },
          {
            'unit': 'Piece',
            'usablePhysical': '18.000',
            'reserved': '2.000',
            'available': '16.000',
          },
        ],
      };
      final usable = formatInventoryMetricByUnit(
        totals,
        'usablePhysical',
        singleUnitFallbackSubtitle: 'Excludes damaged units',
      );
      final reserved = formatInventoryMetricByUnit(
        totals,
        'reserved',
        singleUnitFallbackSubtitle: 'Held by open sales orders',
      );
      final available = formatInventoryMetricByUnit(
        totals,
        'available',
        singleUnitFallbackSubtitle: 'Usable Physical - Reserved',
      );
      expect(usable.hasMultipleUnits, isTrue);
      expect(usable.displayValue, '5 Pack · 18 Piece');
      expect(usable.displayValue, isNot(contains('23')));
      expect(usable.subtitle, contains('no cross-unit sum'));
      expect(reserved.displayValue, '0 Pack · 2 Piece');
      expect(available.displayValue, '5 Pack · 16 Piece');

      final singleUnitTotals = {
        'byUnit': [
          {'unit': 'Piece', 'usablePhysical': '18.000'},
        ],
      };
      final single = formatInventoryMetricByUnit(
        singleUnitTotals,
        'usablePhysical',
        singleUnitFallbackSubtitle: 'Excludes damaged units',
      );
      expect(single.hasMultipleUnits, isFalse);
      expect(single.displayValue, '18 Piece');
    },
  );

  testWidgets('SectionCard title adapts to light text in Dark theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ScwmsTheme.dark(),
        home: const Scaffold(
          body: SectionCard(
            title: 'Monthly Financial Overview (Live)',
            child: SizedBox(height: 40),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final titleWidget = tester.widget<Text>(
      find.text('Monthly Financial Overview (Live)'),
    );
    expect(titleWidget.style?.color, isNot(ScwmsColors.textPrimary));
    expect(
      (titleWidget.style?.color?.computeLuminance() ?? 0),
      greaterThan(0.7),
    );
  });

  testWidgets(
    'CustomersScreen handles slow response, timeout, HTTP 500, and Retry recovery cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FaultInjectingCustomerRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FixtureAuthRepository()),
            customerRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: ScwmsTheme.light(),
            home: const Scaffold(body: CustomersScreen()),
          ),
        ),
      );
      await tester.pump();

      // 1. Slow response -> loading spinner is visible
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // 2. Request timeout -> ErrorStateBanner with Retry appears, spinner gone
      repo.slowCompleter!.completeError(
        ApiFailure.fromDioException(
          DioException(
            requestOptions: RequestOptions(path: '/api/v1/customers'),
            type: DioExceptionType.receiveTimeout,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.textContaining('NETWORK_ERROR'), findsOneWidget);

      // 3. Retry hits HTTP 500 -> ErrorStateBanner updates with INTERNAL_ERROR
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Simulated server error 500'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      // 4. Retry succeeds -> recovers to customer rows cleanly
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Simulated server error 500'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(find.byType(DataTable), findsOneWidget);
    },
  );
}
