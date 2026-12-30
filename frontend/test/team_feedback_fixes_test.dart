import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/router/app_router.dart';
import 'package:scwms_frontend/app/theme/scwms_theme.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/network/dio_client.dart';
import 'package:scwms_frontend/core/utils/file_picker_stub.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_models.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_repository.dart';
import 'package:scwms_frontend/features/catalog/presentation/product_csv_import_dialog.dart';
import 'package:scwms_frontend/features/catalog/presentation/products_screen.dart';
import 'package:scwms_frontend/features/customers/data/customer_repository.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_repository.dart';
import 'package:scwms_frontend/features/inventory/data/inventory_repository.dart';
import 'package:scwms_frontend/features/inventory/presentation/stock_movements_screen.dart';
import 'package:scwms_frontend/features/procurement/data/purchase_repository.dart';
import 'package:scwms_frontend/features/procurement/presentation/purchase_orders_screen.dart';
import 'package:scwms_frontend/features/shipments/data/shipment_repository.dart';
import 'package:scwms_frontend/features/suppliers/data/supplier_repository.dart';
import 'package:scwms_frontend/features/warehouses/data/warehouse_repository.dart';
import 'package:scwms_frontend/main.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options);

  @override
  void close({bool force = false}) {}
}

class _ZeroValidCatalogRepo extends FixtureCatalogRepository {
  @override
  Future<CsvImportPreviewResult> previewProductsCsv({
    required String filename,
    required Uint8List bytes,
  }) async {
    return const CsvImportPreviewResult(
      totalCount: 1,
      validCount: 0,
      rejectedCount: 1,
      rows: [
        CsvImportPreviewRow(
          row: 2,
          sku: 'BAD',
          name: 'Broken Row',
          categoryId: '999',
          unitId: '1',
          salePrice: '-5',
          status: 'ACTIVE',
          valid: false,
        ),
      ],
      errors: [
        CsvImportRowError(
          row: 2,
          code: 'VALIDATION_ERROR',
          message: 'Invalid category or price',
        ),
      ],
    );
  }
}

void main() {
  group('Team Feedback — Dark Mode contrast fixes', () {
    testWidgets(
      'Products, Purchase Orders, and Stock Movements titles & quantities use light colors in Dark Mode',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'admin@scwms.dev', password: 'pw');
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            catalogRepositoryProvider.overrideWithValue(
              FixtureCatalogRepository(),
            ),
            purchaseRepositoryProvider.overrideWithValue(
              FixturePurchaseRepository(),
            ),
            warehouseRepositoryProvider.overrideWithValue(
              FixtureWarehouseRepository(),
            ),
            inventoryRepositoryProvider.overrideWithValue(
              FixtureInventoryRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ScwmsTheme.dark(),
              home: const Scaffold(body: ProductsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final prodTitle = tester.widget<Text>(find.text('Products').first);
        expect(prodTitle.style?.color, isNot(ScwmsColors.textPrimary));
        expect(prodTitle.style?.color, const Color(0xFFF8FAFC));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ScwmsTheme.dark(),
              home: const Scaffold(body: PurchaseOrdersScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final poTitle = tester.widget<Text>(find.text('Purchase Orders').first);
        expect(poTitle.style?.color, const Color(0xFFF8FAFC));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ScwmsTheme.dark(),
              home: const Scaffold(body: StockMovementsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final movTitle = tester.widget<Text>(
          find.text('Stock Movements').first,
        );
        expect(movTitle.style?.color, const Color(0xFFF8FAFC));

        final negQty = tester.widget<Text>(find.text('-18'));
        expect(negQty.style?.color, isNot(ScwmsColors.textPrimary));
        expect(negQty.style?.color, const Color(0xFFFCA5A5));

        final posQty = tester.widget<Text>(find.text('+30'));
        expect(posQty.style?.color, const Color(0xFF4ADE80));
      },
    );
  });

  group('Team Feedback — Product Bulk CSV Import (template, preview, confirm)', () {
    test(
      'RemoteCatalogRepository sends template GET and multipart preview/import POST with CSRF',
      () async {
        final paths = <String>[];
        final csrfHeaders = <String?>[];
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8070'));
        dio.httpClientAdapter = _StubAdapter((options) {
          paths.add('${options.method} ${options.path}');
          csrfHeaders.add(options.headers['X-CSRF-TOKEN']?.toString());
          if (options.path == '/api/v1/auth/csrf') {
            return ResponseBody.fromString(
              jsonEncode({'token': 'csrf-csv', 'headerName': 'X-CSRF-TOKEN'}),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          if (options.path == '/api/v1/products/import/template') {
            return ResponseBody.fromString(
              'sku,name,categoryId,unitId,salePrice,currency,lowStockThreshold,status,description\r\n',
              200,
              headers: {
                Headers.contentTypeHeader: ['text/csv;charset=UTF-8'],
              },
            );
          }
          if (options.path == '/api/v1/products/import/preview') {
            expect(options.data, isA<FormData>());
            return ResponseBody.fromString(
              jsonEncode({
                'totalCount': 2,
                'validCount': 1,
                'rejectedCount': 1,
                'rows': [
                  {
                    'row': 2,
                    'sku': 'ELC-101',
                    'name': 'USB Cable',
                    'categoryId': '1',
                    'unitId': '1',
                    'salePrice': '5.50',
                    'status': 'ACTIVE',
                    'valid': true,
                  },
                ],
                'errors': [
                  {
                    'row': 3,
                    'code': 'DUPLICATE_SKU',
                    'message': 'Duplicate SKU inside CSV file',
                  },
                ],
              }),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          if (options.path == '/api/v1/products/import') {
            expect(options.data, isA<FormData>());
            return ResponseBody.fromString(
              jsonEncode({
                'importedCount': 1,
                'rejectedCount': 1,
                'errors': [
                  {
                    'row': 3,
                    'code': 'DUPLICATE_SKU',
                    'message': 'Duplicate SKU inside CSV file',
                  },
                ],
              }),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          throw StateError('Unexpected call: ${options.path}');
        });

        final repo = RemoteCatalogRepository(ScwmsApiClient(dio: dio));
        final tpl = await repo.downloadProductsCsvTemplate();
        expect(tpl, contains('sku,name,categoryId'));

        final bytes = Uint8List.fromList(utf8.encode('sku,name\nELC-101,USB'));
        final preview = await repo.previewProductsCsv(
          filename: 'products.csv',
          bytes: bytes,
        );
        expect(preview.totalCount, 2);
        expect(preview.validCount, 1);
        expect(preview.rejectedCount, 1);
        expect(preview.errorsByRow[3]?.code, 'DUPLICATE_SKU');

        final committed = await repo.importProductsCsv(
          filename: 'products.csv',
          bytes: bytes,
        );
        expect(committed.importedCount, 1);
        expect(committed.rejectedCount, 1);
        expect(
          paths,
          containsAll([
            'GET /api/v1/products/import/template',
            'POST /api/v1/products/import/preview',
            'POST /api/v1/products/import',
          ]),
        );
        expect(csrfHeaders.where((h) => h == 'csrf-csv').length, 2);
      },
    );

    testWidgets(
      'ProductCsvImportDialog previews rows, disables Confirm when 0 valid, and commits when valid > 0',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final csvBytes = Uint8List.fromList(
          utf8.encode('sku,name,categoryId,unitId,salePrice,status\nCSV-101,Hub,1,1,35,ACTIVE'),
        );

        // 1. Valid > 0 flow
        final container = ProviderContainer(
          overrides: [
            catalogRepositoryProvider.overrideWithValue(
              FixtureCatalogRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ScwmsTheme.light(),
              home: Scaffold(
                body: ProductCsvImportDialog(
                  filePickerOverride:
                      () async => PickedCsvFile(
                        name: 'batch.csv',
                        bytes: csvBytes,
                      ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Choose CSV File'));
        await tester.pumpAndSettle();

        expect(find.text('Total Rows: 2'), findsOneWidget);
        expect(find.text('Valid: 1'), findsOneWidget);
        expect(find.text('Rejected: 1'), findsOneWidget);
        expect(find.text('Product SKU already exists'), findsOneWidget);

        await tester.tap(find.text('Confirm Import (1 Valid)'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Import finished: 1 product(s) created, 1 row(s) rejected.'),
          findsOneWidget,
        );

        // 2. Zero valid rows disables Confirm button
        final zeroContainer = ProviderContainer(
          overrides: [
            catalogRepositoryProvider.overrideWithValue(
              _ZeroValidCatalogRepo(),
            ),
          ],
        );
        addTearDown(zeroContainer.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: zeroContainer,
            child: MaterialApp(
              theme: ScwmsTheme.light(),
              home: Scaffold(
                body: ProductCsvImportDialog(
                  key: const ValueKey('zero-valid-dialog'),
                  filePickerOverride:
                      () async => PickedCsvFile(
                        name: 'bad.csv',
                        bytes: csvBytes,
                      ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Choose CSV File'));
        await tester.pumpAndSettle();

        expect(find.text('Valid: 0'), findsOneWidget);
        expect(find.textContaining('No valid rows to import'), findsOneWidget);
        final confirmBtn = tester.widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text('Confirm Import (0 Valid)'),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          ),
        );
        expect(confirmBtn.onPressed, isNull);
      },
    );
  });

  group('Team Feedback — Server-side Sorting on all 6 modules + Home icon', () {
    test(
      'All 6 remote repositories forward sort query parameter to backend',
      () async {
        final captured = <String, String?>{};
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8070'));
        dio.httpClientAdapter = _StubAdapter((options) {
          captured[options.path] = options.queryParameters['sort']?.toString();
          return ResponseBody.fromString(
            jsonEncode({
              'items': [],
              'page': 0,
              'size': 20,
              'totalElements': 0,
              'totalPages': 0,
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });
        final client = ScwmsApiClient(dio: dio);

        await RemoteSupplierRepository(client).listSuppliers(sort: 'name,asc');
        await RemoteCustomerRepository(client).listCustomers(sort: 'name,desc');
        await RemoteWarehouseRepository(
          client,
        ).listWarehouses(sort: 'code,asc');
        await RemoteShipmentRepository(
          client,
        ).listShipments(sort: 'dispatchedAt,desc');
        await RemotePurchaseRepository(
          client,
        ).listOrders(sort: 'expectedArrival,asc');
        await RemoteInventoryRepository(
          client,
        ).listMovements(sort: 'at,asc');

        expect(captured['/api/v1/suppliers'], 'name,asc');
        expect(captured['/api/v1/customers'], 'name,desc');
        expect(captured['/api/v1/warehouses'], 'code,asc');
        expect(captured['/api/v1/shipments'], 'dispatchedAt,desc');
        expect(captured['/api/v1/purchase-orders'], 'expectedArrival,asc');
        expect(captured['/api/v1/inventory/movements'], 'at,asc');
      },
    );

    testWidgets(
      'AppShell renders standard Home icon for Dashboard and PO sees Import CSV on Products',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'po@scwms.dev', password: 'pw');
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            dashboardRepositoryProvider.overrideWithValue(
              FixtureDashboardRepository(),
            ),
            catalogRepositoryProvider.overrideWithValue(
              FixtureCatalogRepository(),
            ),
            supplierRepositoryProvider.overrideWithValue(
              FixtureSupplierRepository(),
            ),
            warehouseRepositoryProvider.overrideWithValue(
              FixtureWarehouseRepository(),
            ),
            purchaseRepositoryProvider.overrideWithValue(
              FixturePurchaseRepository(),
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

        expect(find.byIcon(Icons.home_outlined), findsOneWidget);

        container.read(appRouterProvider).go('/products');
        await tester.pumpAndSettle();
        expect(find.text('Import CSV'), findsOneWidget);
      },
    );
  });
}
