import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/theme/scwms_theme.dart';
import 'package:scwms_frontend/core/auth/user_profile.dart';
import 'package:scwms_frontend/core/config/ui_preferences.dart';
import 'package:scwms_frontend/core/errors/api_exception.dart';
import 'package:scwms_frontend/shared/widgets/analytics_bar_chart.dart';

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
}
