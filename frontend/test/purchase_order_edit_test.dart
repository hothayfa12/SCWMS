import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/router/app_router.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/errors/api_exception.dart';
import 'package:scwms_frontend/core/network/dio_client.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_repository.dart';
import 'package:scwms_frontend/features/dashboard/data/dashboard_repository.dart';
import 'package:scwms_frontend/features/procurement/data/purchase_models.dart';
import 'package:scwms_frontend/features/procurement/data/purchase_repository.dart';
import 'package:scwms_frontend/features/suppliers/data/supplier_repository.dart';
import 'package:scwms_frontend/features/warehouses/data/warehouse_repository.dart';
import 'package:scwms_frontend/main.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _ConflictOnUpdatePurchaseRepo extends FixturePurchaseRepository {
  @override
  Future<PurchaseOrderDetail> updateOrder({
    required String id,
    required int expectedVersion,
    required String supplierId,
    required String warehouseId,
    required String orderDate,
    required List<CreatePurchaseLineInput> items,
    String? notes,
  }) async {
    throw const ApiFailure(
      statusCode: 409,
      code: 'VERSION_CONFLICT',
      message: 'Reload the resource and retry',
    );
  }
}

ProviderContainer _poEditContainer(
  FixtureAuthRepository authRepo,
  PurchaseRepository purchaseRepo,
) {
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
      purchaseRepositoryProvider.overrideWithValue(purchaseRepo),
    ],
  );
}

void main() {
  group('FE-01 RemotePurchaseRepository.updateOrder contract', () {
    test(
      'sends PATCH /api/v1/purchase-orders/{id} with expectedVersion, USD, notes, and items',
      () async {
        Map<String, dynamic>? capturedBody;
        final adapter = _StubAdapter((options) {
          if (options.path == '/api/v1/auth/csrf') {
            return ResponseBody.fromString(
              jsonEncode({'token': 'csrf-1', 'headerName': 'X-CSRF-TOKEN'}),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          if (options.method == 'PATCH' &&
              options.path == '/api/v1/purchase-orders/9') {
            capturedBody = Map<String, dynamic>.from(options.data as Map);
            return ResponseBody.fromString(
              jsonEncode({
                'id': '9',
                'orderNumber': 'PO-2026-0009',
                'supplier': {'id': '1', 'name': 'TechSource'},
                'warehouse': {'id': '1', 'name': 'Central Hub'},
                'createdBy': {'id': '2', 'name': 'Sami Mansour'},
                'orderDate': '2026-12-24',
                'status': 'DRAFT',
                'currency': 'USD',
                'total': '1500.0000',
                'version': 4,
                'notes': 'Revised pricing',
                'paymentStatus': 'UNPAID',
                'allowedActions': ['EDIT', 'SUBMIT', 'CANCEL'],
                'items': [
                  {
                    'id': '91',
                    'product': {
                      'id': '1',
                      'code': 'SKU-1042',
                      'name': 'ThinkPad E16',
                    },
                    'orderedQty': '5.000',
                    'unitPrice': '300.0000',
                    'lineTotal': '1500.0000',
                    'acceptedQty': '0.000',
                    'damagedQty': '0.000',
                    'remainingQty': '5.000',
                  },
                ],
              }),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          throw StateError('Unexpected call: ${options.method} ${options.path}');
        });

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8070'));
        dio.httpClientAdapter = adapter;
        final client = ScwmsApiClient(dio: dio);
        final repo = RemotePurchaseRepository(client);

        final updated = await repo.updateOrder(
          id: '9',
          expectedVersion: 3,
          supplierId: '1',
          warehouseId: '1',
          orderDate: '2026-12-24',
          items: const [
            CreatePurchaseLineInput(
              productId: '1',
              quantity: '5',
              unitPrice: '300.00',
            ),
          ],
          notes: 'Revised pricing',
        );

        expect(capturedBody, isNotNull);
        expect(capturedBody!['expectedVersion'], 3);
        expect(capturedBody!['supplierId'], '1');
        expect(capturedBody!['warehouseId'], '1');
        expect(capturedBody!['orderDate'], '2026-12-24');
        expect(capturedBody!['currency'], 'USD');
        expect(capturedBody!['notes'], 'Revised pricing');
        expect((capturedBody!['items'] as List).length, 1);
        expect(updated.status, 'DRAFT');
        expect(updated.version, 4);
        expect(updated.total, '1500.0000');
      },
    );

    test(
      'Fixture workflow: rejected -> revise -> edit -> submit -> approve -> edit resets to DRAFT',
      () async {
        final repo = FixturePurchaseRepository();

        // 1. Reject pending PO #142
        final rejected = await repo.rejectOrder('142', 2, 'Price too high');
        expect(rejected.status, 'REJECTED');

        // 2. Revise back to DRAFT
        final revised = await repo.reviseOrder('142', rejected.version);
        expect(revised.status, 'DRAFT');
        expect(revised.can('EDIT'), isTrue);

        // 3. Edit lines & price
        final edited = await repo.updateOrder(
          id: '142',
          expectedVersion: revised.version,
          supplierId: '1',
          warehouseId: '1',
          orderDate: '2026-12-24',
          items: const [
            CreatePurchaseLineInput(
              productId: '1',
              quantity: '10',
              unitPrice: '800.00',
            ),
          ],
          notes: 'Discounted price negotiated',
        );
        expect(edited.status, 'DRAFT');
        expect(edited.total, '8000.00');
        expect(edited.notes, 'Discounted price negotiated');

        // 4. Submit & Approve
        final submitted = await repo.submitOrder('142', edited.version);
        expect(submitted.status, 'PENDING_APPROVAL');
        final approved = await repo.approveOrder('142', submitted.version);
        expect(approved.status, 'AWAITING_CONFIRMATION');
        expect(approved.can('EDIT'), isTrue);

        // 5. Editing an approved order resets to DRAFT & requires re-approval
        final resetToDraft = await repo.updateOrder(
          id: '142',
          expectedVersion: approved.version,
          supplierId: '1',
          warehouseId: '1',
          orderDate: '2026-12-24',
          items: const [
            CreatePurchaseLineInput(
              productId: '1',
              quantity: '12',
              unitPrice: '800.00',
            ),
          ],
          notes: 'Quantity increased after approval',
        );
        expect(resetToDraft.status, 'DRAFT');
        expect(resetToDraft.total, '9600.00');
        expect(resetToDraft.can('SUBMIT'), isTrue);
        expect(resetToDraft.can('CONFIRM_SUPPLIER'), isFalse);

        // 6. Stale version throws 409 VERSION_CONFLICT
        await expectLater(
          repo.updateOrder(
            id: '142',
            expectedVersion: approved.version, // stale
            supplierId: '1',
            warehouseId: '1',
            orderDate: '2026-12-24',
            items: const [
              CreatePurchaseLineInput(
                productId: '1',
                quantity: '1',
                unitPrice: '10.00',
              ),
            ],
          ),
          throwsA(
            isA<ApiFailure>()
                .having((e) => e.statusCode, 'statusCode', 409)
                .having((e) => e.code, 'code', 'VERSION_CONFLICT'),
          ),
        );
      },
    );
  });

  group('FE-01 Role-based edit protection & S08/S09 UI flow', () {
    test('blocks /purchase-orders/:id/edit for ADMIN, WO, and SO', () async {
      final fixture = FixtureAuthRepository();
      final admin = await fixture.login(
        email: 'admin@scwms.dev',
        password: 'pw',
      );
      final po = await fixture.login(email: 'po@scwms.dev', password: 'pw');
      final wo = await fixture.login(email: 'wo@scwms.dev', password: 'pw');
      final so = await fixture.login(email: 'so@scwms.dev', password: 'pw');

      expect(po.canAccessRoute('/purchase-orders/130/edit'), isTrue);
      expect(po.canAccessRoute('/purchase-orders/new'), isTrue);

      expect(admin.canAccessRoute('/purchase-orders/130/edit'), isFalse);
      expect(admin.canAccessRoute('/purchase-orders/new'), isFalse);
      expect(wo.canAccessRoute('/purchase-orders/130/edit'), isFalse);
      expect(so.canAccessRoute('/purchase-orders/130/edit'), isFalse);
    });

    testWidgets(
      'PO opens Edit Order from S09 on approved PO #140, sees re-approval warning, saves & resets to DRAFT',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'po@scwms.dev', password: 'pw');
        final purchaseRepo = FixturePurchaseRepository();
        final container = _poEditContainer(authRepo, purchaseRepo);
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const ScwmsApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to approved PO #140 (AWAITING_CONFIRMATION)
        container.read(appRouterProvider).go('/purchase-orders/140');
        await tester.pumpAndSettle();
        expect(find.text('Edit Order'), findsOneWidget);

        // Tap Edit Order -> S08 in Edit mode
        await tester.tap(find.text('Edit Order'));
        await tester.pumpAndSettle();

        expect(
          find.text('Edit Purchase Order — PO-2026-0140'),
          findsOneWidget,
        );
        expect(
          find.textContaining('reset it to DRAFT'),
          findsOneWidget,
        );
        expect(find.text('Save Changes'), findsOneWidget);

        // Save Changes resets order back to DRAFT on S09
        await tester.ensureVisible(find.text('Save Changes'));
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        expect(find.text('PO-2026-0140'), findsOneWidget);
        expect(find.text('Submit for Approval'), findsOneWidget);
        expect(find.text('Confirm Supplier & ETA'), findsNothing);
      },
    );

    testWidgets(
      'S08 Edit mode surfaces 409 VERSION_CONFLICT with Reload Order action',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'po@scwms.dev', password: 'pw');
        final container = _poEditContainer(
          authRepo,
          _ConflictOnUpdatePurchaseRepo(),
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const ScwmsApp(),
          ),
        );
        await tester.pumpAndSettle();

        container.read(appRouterProvider).go('/purchase-orders/130/edit');
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Save Changes'));
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Conflict (VERSION_CONFLICT)'),
          findsOneWidget,
        );
        expect(find.text('Reload Order'), findsOneWidget);
      },
    );

    testWidgets(
      'ADMIN navigating directly to /purchase-orders/130/edit is redirected to Access Denied',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'admin@scwms.dev', password: 'pw');
        final container = _poEditContainer(
          authRepo,
          FixturePurchaseRepository(),
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const ScwmsApp(),
          ),
        );
        await tester.pumpAndSettle();

        container.read(appRouterProvider).go('/purchase-orders/130/edit');
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Your role does not have permission to access this screen.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
