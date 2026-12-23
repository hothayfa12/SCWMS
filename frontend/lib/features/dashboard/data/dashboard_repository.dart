import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import 'dashboard_models.dart';

abstract class DashboardRepository {
  Future<DashboardPayload> fetchDashboard({
    required UserRole role,
    String period = 'MONTH',
    String? warehouseId,
  });
}

class RemoteDashboardRepository implements DashboardRepository {
  RemoteDashboardRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<DashboardPayload> fetchDashboard({
    required UserRole role,
    String period = 'MONTH',
    String? warehouseId,
  }) async {
    final data = await _client.get(
      '/api/v1/dashboard',
      queryParameters: {
        'period': period,
        if (warehouseId != null && warehouseId.isNotEmpty)
          'warehouseId': warehouseId,
      },
    );
    return DashboardPayload.fromJson(data);
  }
}

/// Isolated development fixture repository (enabled ONLY via USE_FIXTURES=true).
class FixtureDashboardRepository implements DashboardRepository {
  @override
  Future<DashboardPayload> fetchDashboard({
    required UserRole role,
    String period = 'MONTH',
    String? warehouseId,
  }) async {
    return switch (role) {
      UserRole.admin => const DashboardPayload(
        role: UserRole.admin,
        period: 'MONTH',
        metrics: [
          DashboardMetric(
            key: 'monthlySales',
            value: '148250.0000',
            label: 'Monthly Sales',
            currency: 'USD',
          ),
          DashboardMetric(
            key: 'salesOrderCount',
            value: 34,
            label: 'Sales orders',
          ),
          DashboardMetric(
            key: 'monthlyPurchases',
            value: '82400.0000',
            label: 'Monthly Purchases',
            currency: 'USD',
          ),
          DashboardMetric(
            key: 'activeWarehouses',
            value: 4,
            label: 'Active Warehouses',
          ),
          DashboardMetric(
            key: 'pendingApprovals',
            value: 4,
            label: 'Pending Approvals',
          ),
        ],
        pendingApprovals: [
          DashboardPurchaseRow(
            id: '142',
            orderNumber: 'PO-2026-0142',
            supplierName: 'TechSource Distribution',
            warehouseName: 'Central Hub',
            requestedBy: 'Sami Mansour',
            total: '24500.00',
            status: 'PENDING_APPROVAL',
          ),
          DashboardPurchaseRow(
            id: '141',
            orderNumber: 'PO-2026-0141',
            supplierName: 'Horizon Hardware',
            warehouseName: 'North Depot',
            requestedBy: 'Sami Mansour',
            total: '18200.00',
            status: 'PENDING_APPROVAL',
          ),
          DashboardPurchaseRow(
            id: '139',
            orderNumber: 'PO-2026-0139',
            supplierName: 'Apex Packaging',
            warehouseName: 'East Warehouse',
            requestedBy: 'Lina Haddad',
            total: '6750.00',
            status: 'PENDING_APPROVAL',
          ),
          DashboardPurchaseRow(
            id: '138',
            orderNumber: 'PO-2026-0138',
            supplierName: 'Global Office Co.',
            warehouseName: 'Central Hub',
            requestedBy: 'Lina Haddad',
            total: '11900.00',
            status: 'PENDING_APPROVAL',
          ),
        ],
        lowStockAlerts: [
          DashboardLowStockRow(
            productId: '1',
            sku: 'SKU-1042',
            productName: 'ThinkPad E16 Laptop',
            warehouseName: 'Central Hub',
            available: '0',
            incoming: '25',
            threshold: '15',
            stockStatus: 'OUT_OF_STOCK',
          ),
          DashboardLowStockRow(
            productId: '2',
            sku: 'SKU-2088',
            productName: 'USB-C Docking Station',
            warehouseName: 'North Depot',
            available: '0',
            incoming: '0',
            threshold: '20',
            stockStatus: 'OUT_OF_STOCK',
          ),
          DashboardLowStockRow(
            productId: '3',
            sku: 'SKU-3105',
            productName: 'Thermal Label Printer',
            warehouseName: 'East Warehouse',
            available: '4',
            incoming: '10',
            threshold: '10',
            stockStatus: 'LOW_STOCK',
          ),
          DashboardLowStockRow(
            productId: '4',
            sku: 'SKU-1120',
            productName: '27" IPS Monitor',
            warehouseName: 'Central Hub',
            available: '6',
            incoming: '12',
            threshold: '15',
            stockStatus: 'LOW_STOCK',
          ),
        ],
        recentActivity: [
          DashboardActivityRow(
            timestamp: '2026-12-05T11:42:00Z',
            actorName: 'Sami Mansour (PO)',
            action: 'Submitted purchase order for approval',
            referenceNumber: 'PO-2026-0142',
            warehouseName: 'Central Hub',
          ),
          DashboardActivityRow(
            timestamp: '2026-12-05T10:18:00Z',
            actorName: 'Omar Farooq (WO)',
            action: 'Confirmed goods receipt (30 accepted, 0 damaged)',
            referenceNumber: 'PO-2026-0134',
            warehouseName: 'North Depot',
          ),
          DashboardActivityRow(
            timestamp: '2026-12-05T09:35:00Z',
            actorName: 'Nadia Kareem (SO)',
            action: 'Created sales order & reserved stock',
            referenceNumber: 'SO-2026-0319',
            warehouseName: 'Central Hub',
          ),
        ],
      ),
      UserRole.po => const DashboardPayload(
        role: UserRole.po,
        period: 'MONTH',
        metrics: [
          DashboardMetric(
            key: 'activeSuppliers',
            value: 24,
            label: 'Active Suppliers',
          ),
          DashboardMetric(
            key: 'openPurchaseOrders',
            value: 9,
            label: 'Open Purchase Orders',
          ),
          DashboardMetric(
            key: 'openPurchaseValue',
            value: '114800.0000',
            label: 'Open Purchase Value',
            currency: 'USD',
          ),
          DashboardMetric(
            key: 'pendingApprovals',
            value: 4,
            label: 'Pending Approvals',
          ),
          DashboardMetric(
            key: 'overdueDeliveries',
            value: 2,
            label: 'Overdue Deliveries',
          ),
        ],
        openPurchaseOrders: [
          DashboardPurchaseRow(
            id: '142',
            orderNumber: 'PO-2026-0142',
            supplierName: 'TechSource Distribution',
            warehouseName: 'Central Hub',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-12',
            total: '24500.00',
            status: 'PENDING_APPROVAL',
          ),
          DashboardPurchaseRow(
            id: '140',
            orderNumber: 'PO-2026-0140',
            supplierName: 'Horizon Hardware',
            warehouseName: 'North Depot',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-09',
            total: '16400.00',
            status: 'AWAITING_CONFIRMATION',
          ),
          DashboardPurchaseRow(
            id: '136',
            orderNumber: 'PO-2026-0136',
            supplierName: 'Global Office Co.',
            warehouseName: 'Central Hub',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-07',
            total: '12800.00',
            status: 'CONFIRMED_IN_TRANSIT',
          ),
          DashboardPurchaseRow(
            id: '133',
            orderNumber: 'PO-2026-0133',
            supplierName: 'Apex Packaging',
            warehouseName: 'East Warehouse',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-03',
            total: '9200.00',
            status: 'PARTIALLY_RECEIVED',
          ),
        ],
        deliveries: [
          DashboardPurchaseRow(
            id: '131',
            orderNumber: 'PO-2026-0131',
            supplierName: 'TechSource Distribution',
            warehouseName: 'Central Hub',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-02',
            total: '15000.00',
            status: 'OVERDUE',
            isOverdue: true,
          ),
          DashboardPurchaseRow(
            id: '133',
            orderNumber: 'PO-2026-0133',
            supplierName: 'Apex Packaging',
            warehouseName: 'East Warehouse',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-03',
            total: '9200.00',
            status: 'OVERDUE',
            isOverdue: true,
          ),
          DashboardPurchaseRow(
            id: '136',
            orderNumber: 'PO-2026-0136',
            supplierName: 'Global Office Co.',
            warehouseName: 'Central Hub',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-07',
            total: '12800.00',
            status: 'IN_TRANSIT',
          ),
          DashboardPurchaseRow(
            id: '140',
            orderNumber: 'PO-2026-0140',
            supplierName: 'Horizon Hardware',
            warehouseName: 'North Depot',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-09',
            total: '16400.00',
            status: 'AWAITING_CONFIRMATION',
          ),
        ],
        lowStockAlerts: [
          DashboardLowStockRow(
            productId: '1',
            sku: 'SKU-1042',
            productName: 'ThinkPad E16 Laptop',
            warehouseName: 'Central Hub',
            available: '0',
            incoming: '25',
            threshold: '15',
            stockStatus: 'OUT_OF_STOCK',
          ),
          DashboardLowStockRow(
            productId: '2',
            sku: 'SKU-2088',
            productName: 'USB-C Docking Station',
            warehouseName: 'North Depot',
            available: '0',
            incoming: '0',
            threshold: '20',
            stockStatus: 'OUT_OF_STOCK',
          ),
        ],
      ),
      UserRole.wo => const DashboardPayload(
        role: UserRole.wo,
        period: 'MONTH',
        metrics: [
          DashboardMetric(
            key: 'usablePhysicalStock:Piece',
            value: '14280',
            label: 'Usable Physical Stock',
            unit: 'Piece',
          ),
          DashboardMetric(
            key: 'incomingAwaitingReceipt',
            value: 3,
            label: 'Incoming Awaiting Receipt',
          ),
          DashboardMetric(
            key: 'ordersToPrepare',
            value: 6,
            label: 'Orders to Prepare',
          ),
          DashboardMetric(
            key: 'activeShipments',
            value: 4,
            label: 'Active Shipments',
          ),
        ],
        incomingAwaitingReceipt: [
          DashboardPurchaseRow(
            id: '136',
            orderNumber: 'PO-2026-0136',
            supplierName: 'Global Office Co.',
            warehouseName: 'Central Hub',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-07',
            total: '12800.00',
            status: 'IN_TRANSIT',
          ),
          DashboardPurchaseRow(
            id: '133',
            orderNumber: 'PO-2026-0133',
            supplierName: 'Apex Packaging',
            warehouseName: 'Central Hub',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-03',
            total: '9200.00',
            status: 'PARTIALLY_RECEIVED',
          ),
          DashboardPurchaseRow(
            id: '131',
            orderNumber: 'PO-2026-0131',
            supplierName: 'TechSource Distribution',
            warehouseName: 'North Depot',
            requestedBy: 'Sami Mansour',
            expectedArrival: '2026-12-02',
            total: '15000.00',
            status: 'CONFIRMED',
          ),
        ],
        ordersToPrepare: [
          DashboardSalesRow(
            id: '319',
            orderNumber: 'SO-2026-0319',
            customerName: 'Horizon Tech',
            warehouseName: 'Central Hub',
            reservedQty: '18',
            total: '14200.00',
            status: 'RESERVED',
          ),
          DashboardSalesRow(
            id: '318',
            orderNumber: 'SO-2026-0318',
            customerName: 'Al-Noor Trading',
            warehouseName: 'North Depot',
            reservedQty: '12',
            total: '9600.00',
            status: 'RESERVED',
          ),
          DashboardSalesRow(
            id: '316',
            orderNumber: 'SO-2026-0316',
            customerName: 'Meridian Retail',
            warehouseName: 'Central Hub',
            reservedQty: '30',
            total: '18500.00',
            status: 'RESERVED',
          ),
          DashboardSalesRow(
            id: '315',
            orderNumber: 'SO-2026-0315',
            customerName: 'Delta Corp',
            warehouseName: 'North Depot',
            reservedQty: '8',
            total: '6400.00',
            status: 'RESERVED',
          ),
        ],
        activeShipments: [
          DashboardShipmentRow(
            id: '208',
            shipmentNumber: 'SHP-2026-0208',
            salesOrderNumber: 'SO-2026-0314',
            warehouseName: 'Central Hub',
            customerName: 'Horizon Tech',
            status: 'PREPARING',
          ),
          DashboardShipmentRow(
            id: '207',
            shipmentNumber: 'SHP-2026-0207',
            salesOrderNumber: 'SO-2026-0312',
            warehouseName: 'North Depot',
            customerName: 'Crescent Logistics',
            status: 'PREPARING',
          ),
          DashboardShipmentRow(
            id: '205',
            shipmentNumber: 'SHP-2026-0205',
            salesOrderNumber: 'SO-2026-0309',
            warehouseName: 'Central Hub',
            customerName: 'Atlas Office Supplies',
            status: 'IN_TRANSIT',
            dispatchedAt: '2026-12-04',
          ),
        ],
        lowStockAlerts: [
          DashboardLowStockRow(
            productId: '1',
            sku: 'SKU-1042',
            productName: 'ThinkPad E16 Laptop',
            warehouseName: 'Central Hub',
            available: '0',
            incoming: '25',
            threshold: '15',
            stockStatus: 'OUT_OF_STOCK',
          ),
          DashboardLowStockRow(
            productId: '2',
            sku: 'SKU-2088',
            productName: 'USB-C Docking Station',
            warehouseName: 'North Depot',
            available: '0',
            incoming: '0',
            threshold: '20',
            stockStatus: 'OUT_OF_STOCK',
          ),
        ],
      ),
      UserRole.so => const DashboardPayload(
        role: UserRole.so,
        period: 'MONTH',
        metrics: [
          DashboardMetric(
            key: 'monthlySales',
            value: '148250.0000',
            label: 'Monthly Sales',
            currency: 'USD',
          ),
          DashboardMetric(
            key: 'salesOrderCount',
            value: 34,
            label: 'Sales orders',
          ),
          DashboardMetric(
            key: 'activeCustomers',
            value: 42,
            label: 'Active Customers',
          ),
          DashboardMetric(
            key: 'openSalesOrders',
            value: 11,
            label: 'Open Sales Orders',
          ),
          DashboardMetric(
            key: 'completedOrders',
            value: 23,
            label: 'Completed Orders (MTD)',
          ),
          DashboardMetric(
            key: 'shipmentsAwaitingDelivery',
            value: 5,
            label: 'Shipments Awaiting Delivery',
          ),
        ],
        openSalesOrders: [
          DashboardSalesRow(
            id: '319',
            orderNumber: 'SO-2026-0319',
            customerName: 'Horizon Tech',
            warehouseName: 'Central Hub',
            reservedQty: '18',
            total: '14200.00',
            status: 'RESERVED',
          ),
          DashboardSalesRow(
            id: '318',
            orderNumber: 'SO-2026-0318',
            customerName: 'Al-Noor Trading',
            warehouseName: 'North Depot',
            reservedQty: '12',
            total: '9600.00',
            status: 'RESERVED',
          ),
          DashboardSalesRow(
            id: '314',
            orderNumber: 'SO-2026-0314',
            customerName: 'Horizon Tech',
            warehouseName: 'Central Hub',
            reservedQty: '24',
            total: '19800.00',
            status: 'PREPARING',
          ),
          DashboardSalesRow(
            id: '309',
            orderNumber: 'SO-2026-0309',
            customerName: 'Atlas Office Supplies',
            warehouseName: 'Central Hub',
            reservedQty: '15',
            total: '11450.00',
            status: 'IN_TRANSIT',
          ),
        ],
        activeShipments: [
          DashboardShipmentRow(
            id: '205',
            shipmentNumber: 'SHP-2026-0205',
            salesOrderNumber: 'SO-2026-0309',
            warehouseName: 'Central Hub',
            customerName: 'Atlas Office Supplies',
            status: 'IN_TRANSIT',
            dispatchedAt: '2026-12-04',
          ),
          DashboardShipmentRow(
            id: '204',
            shipmentNumber: 'SHP-2026-0204',
            salesOrderNumber: 'SO-2026-0306',
            warehouseName: 'Central Hub',
            customerName: 'Summit Enterprises',
            status: 'IN_TRANSIT',
            dispatchedAt: '2026-12-04',
          ),
          DashboardShipmentRow(
            id: '202',
            shipmentNumber: 'SHP-2026-0202',
            salesOrderNumber: 'SO-2026-0303',
            warehouseName: 'North Depot',
            customerName: 'Meridian Retail',
            status: 'IN_TRANSIT',
            dispatchedAt: '2026-12-03',
          ),
          DashboardShipmentRow(
            id: '208',
            shipmentNumber: 'SHP-2026-0208',
            salesOrderNumber: 'SO-2026-0314',
            warehouseName: 'Central Hub',
            customerName: 'Horizon Tech',
            status: 'PREPARING',
          ),
        ],
        completedSalesOrders: [
          DashboardSalesRow(
            id: '301',
            orderNumber: 'SO-2026-0301',
            customerName: 'Delta Corp',
            warehouseName: 'Central Hub',
            reservedQty: '10',
            total: '12300.00',
            status: 'COMPLETED',
            deliveredDate: '2026-12-03',
          ),
          DashboardSalesRow(
            id: '299',
            orderNumber: 'SO-2026-0299',
            customerName: 'Prime Logistics',
            warehouseName: 'East Warehouse',
            reservedQty: '8',
            total: '8450.00',
            status: 'COMPLETED',
            deliveredDate: '2026-12-02',
          ),
        ],
      ),
    };
  }
}

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  if (AppConfig.useFixtures) {
    return FixtureDashboardRepository();
  }
  return RemoteDashboardRepository(ref.watch(apiClientProvider));
});

final dashboardDataProvider = FutureProvider.autoDispose<DashboardPayload>((
  ref,
) async {
  final auth = ref.watch(authControllerProvider);
  final user = auth.user;
  if (user == null) {
    throw StateError('Unauthenticated');
  }
  return ref.watch(dashboardRepositoryProvider).fetchDashboard(role: user.role);
});
