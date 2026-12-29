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
import 'package:scwms_frontend/features/catalog/data/catalog_models.dart';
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

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options);

  @override
  void close({bool force = false}) {}
}

class _EurOfferSupplierRepo extends FixtureSupplierRepository {
  @override
  Future<List<ProductSupplierOffer>> listSupplierOffers(
    String supplierId,
  ) async {
    return const [
      ProductSupplierOffer(
        id: '77',
        supplierId: '1',
        supplierName: 'TechSource Distribution',
        productId: '1',
        productSku: 'SKU-1042',
        productName: 'ThinkPad E16 Laptop',
        unitPrice: '100.00',
        currency: 'EUR',
        leadTimeDays: 14,
      ),
    ];
  }
}

class _FxAwarePurchaseRepo extends FixturePurchaseRepository {
  _FxAwarePurchaseRepo({this.failFx = false});

  final bool failFx;
  List<CreatePurchaseLineInput>? lastCreatedItems;

  @override
  Future<ExchangeRateQuote> getExchangeRate({
    required String base,
    String quote = 'USD',
  }) async {
    if (failFx && base.toUpperCase() != 'USD') {
      throw const ApiFailure(
        statusCode: 503,
        code: 'EXCHANGE_RATE_UNAVAILABLE',
        message: 'Exchange rate provider unavailable',
      );
    }
    return super.getExchangeRate(base: base, quote: quote);
  }

  @override
  Future<PurchaseOrderDetail> createOrder({
    required String supplierId,
    required String warehouseId,
    required String orderDate,
    required List<CreatePurchaseLineInput> items,
    String? notes,
  }) async {
    lastCreatedItems = items;
    return super.createOrder(
      supplierId: supplierId,
      warehouseId: warehouseId,
      orderDate: orderDate,
      items: items,
      notes: notes,
    );
  }

  @override
  Future<PurchaseOrderDetail> getOrder(String id) async {
    if (id == '999') {
      return const PurchaseOrderDetail(
        id: '999',
        orderNumber: 'PO-2026-0999',
        supplierId: '2',
        supplierName: 'EuroSupply GmbH',
        warehouseId: '1',
        warehouseName: 'Central Hub',
        createdByName: 'Lina Procurement',
        orderDate: '2026-12-29',
        status: 'DRAFT',
        currency: 'USD',
        total: '164.8100',
        version: 1,
        paymentStatus: 'UNPAID',
        allowedActions: ['EDIT', 'SUBMIT', 'CANCEL'],
        items: [
          PurchaseOrderLine(
            id: '9001',
            productId: '1',
            productSku: 'ELC-001',
            productName: 'USB-C Charger 65W',
            orderedQty: '10',
            unitPrice: '16.4812',
            lineTotal: '164.8100',
            offerCurrency: 'EUR',
            offerUnitPrice: '15.1900',
            exchangeRate: '1.0850000000',
            exchangeRateAt: '2026-12-29T00:00:00Z',
            exchangeRateSource: 'Frankfurter',
            acceptedQty: '0',
            damagedQty: '0',
            remainingQty: '10',
          ),
        ],
      );
    }
    return super.getOrder(id);
  }
}

void main() {
  group('Exchange Rate API & PurchaseOrderLine contract', () {
    test(
      'RemotePurchaseRepository.getExchangeRate calls GET /api/v1/exchange-rates',
      () async {
        String? capturedPath;
        Map<String, dynamic>? capturedQuery;
        final adapter = _StubAdapter((options) {
          capturedPath = options.path;
          capturedQuery = Map<String, dynamic>.from(options.queryParameters);
          return ResponseBody.fromString(
            jsonEncode({
              'base': 'EUR',
              'quote': 'USD',
              'rate': '1.0842',
              'date': '2026-12-29',
              'source': 'Frankfurter',
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8070'));
        dio.httpClientAdapter = adapter;
        final repo = RemotePurchaseRepository(ScwmsApiClient(dio: dio));

        final quote = await repo.getExchangeRate(base: 'eur', quote: 'usd');

        expect(capturedPath, '/api/v1/exchange-rates');
        expect(capturedQuery, {'base': 'EUR', 'quote': 'USD'});
        expect(quote.base, 'EUR');
        expect(quote.quote, 'USD');
        expect(quote.rate, '1.0842');
        expect(quote.rateValue, closeTo(1.0842, 0.00001));
        expect(quote.date, '2026-12-29');
        expect(quote.source, 'Frankfurter');
      },
    );

    test(
      'CreatePurchaseLineInput sends supplierProductId without unitPrice when offer-linked',
      () {
        const linked = CreatePurchaseLineInput(
          productId: '1',
          quantity: '5',
          unitPrice: '16.4812',
          supplierProductId: '77',
        );
        expect(linked.toJson(), {
          'productId': '1',
          'quantity': '5',
          'supplierProductId': '77',
        });

        const manual = CreatePurchaseLineInput(
          productId: '1',
          quantity: '5',
          unitPrice: '20.00',
        );
        expect(manual.toJson(), {
          'productId': '1',
          'quantity': '5',
          'unitPrice': '20.00',
        });
      },
    );

    test(
      'PurchaseOrderLine parses FX metadata and respects WO financial masking',
      () {
        final full = PurchaseOrderLine.fromJson({
          'id': '1',
          'product': {'id': '1', 'code': 'ELC-001', 'name': 'USB-C'},
          'orderedQty': '10',
          'unitPrice': '16.4812',
          'lineTotal': '164.8100',
          'offerCurrency': 'EUR',
          'offerUnitPrice': '15.1900',
          'exchangeRate': '1.0850000000',
          'exchangeRateAt': '2026-12-29T00:00:00Z',
          'exchangeRateSource': 'Frankfurter',
          'acceptedQty': '0',
          'damagedQty': '0',
          'remainingQty': '10',
        });
        expect(full.hasExchangeRateInfo, isTrue);
        expect(full.offerCurrency, 'EUR');
        expect(full.offerUnitPrice, '15.1900');
        expect(full.exchangeRate, '1.0850000000');
        expect(full.exchangeRateSource, 'Frankfurter');

        final maskedForWo = PurchaseOrderLine.fromJson({
          'id': '1',
          'product': {'id': '1', 'code': 'ELC-001', 'name': 'USB-C'},
          'orderedQty': '10',
          'unitPrice': null,
          'lineTotal': null,
          'offerCurrency': null,
          'offerUnitPrice': null,
          'exchangeRate': null,
          'acceptedQty': '0',
          'damagedQty': '0',
          'remainingQty': '10',
        });
        expect(maskedForWo.hasExchangeRateInfo, isFalse);
      },
    );
  });

  group('S08 & S09 Exchange Rate UI', () {
    testWidgets(
      'S08 displays live Frankfurter exchange rate, auto-converts EUR supplier offer, and submits supplierProductId',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'po@scwms.dev', password: 'pw');
        final purchaseRepo = _FxAwarePurchaseRepo();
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
              _EurOfferSupplierRepo(),
            ),
            warehouseRepositoryProvider.overrideWithValue(
              FixtureWarehouseRepository(),
            ),
            purchaseRepositoryProvider.overrideWithValue(purchaseRepo),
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

        container.read(appRouterProvider).go('/purchase-orders/new');
        await tester.pumpAndSettle();

        expect(find.text('Live Exchange Rate'), findsOneWidget);
        expect(find.text('1 EUR = 1.0850 USD'), findsOneWidget);
        expect(find.text('Frankfurter · 2026-12-29'), findsOneWidget);
        expect(
          find.textContaining('Supplier offer: 100.00 EUR × 1.0850'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Save Draft'));
        await tester.tap(find.text('Save Draft'));
        await tester.pumpAndSettle();

        expect(purchaseRepo.lastCreatedItems, isNotNull);
        expect(purchaseRepo.lastCreatedItems!.first.supplierProductId, '77');
      },
    );

    testWidgets(
      'S08 handles 503 EXCHANGE_RATE_UNAVAILABLE gracefully without blocking manual USD pricing',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final authRepo = FixtureAuthRepository();
        await authRepo.login(email: 'po@scwms.dev', password: 'pw');
        final purchaseRepo = _FxAwarePurchaseRepo(failFx: true);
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
              _EurOfferSupplierRepo(),
            ),
            warehouseRepositoryProvider.overrideWithValue(
              FixtureWarehouseRepository(),
            ),
            purchaseRepositoryProvider.overrideWithValue(purchaseRepo),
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

        container.read(appRouterProvider).go('/purchase-orders/new');
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Exchange rate unavailable'),
          findsOneWidget,
        );
        expect(find.text('Save Draft'), findsOneWidget);
      },
    );

    testWidgets(
      'S09 displays saved Exchange Rate for PO and hides it for WO',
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
              _FxAwarePurchaseRepo(),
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

        container.read(appRouterProvider).go('/purchase-orders/999');
        await tester.pumpAndSettle();

        expect(find.text('Exchange Rate'), findsOneWidget);
        expect(find.text('1 EUR = 1.0850 USD (Frankfurter)'), findsOneWidget);
        expect(find.text('Offer & FX Rate'), findsOneWidget);
        expect(find.text('15.1900 EUR'), findsOneWidget);
        expect(find.text('× 1.0850 (Frankfurter)'), findsOneWidget);

        // Switch to WO — exchange rate and financial columns must be hidden
        await container
            .read(authControllerProvider.notifier)
            .login(email: 'wo@scwms.dev', password: 'pw');
        await tester.pumpAndSettle();
        container.read(appRouterProvider).go('/purchase-orders/999');
        await tester.pumpAndSettle();

        expect(find.text('Exchange Rate'), findsNothing);
        expect(find.text('Offer & FX Rate'), findsNothing);
        expect(find.text('15.1900 EUR'), findsNothing);
      },
    );
  });
}
