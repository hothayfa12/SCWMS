import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../shared/widgets/analytics_bar_chart.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/kpi_card.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/dashboard_models.dart';
import '../data/dashboard_repository.dart';

/// Unified role-dispatched Dashboard screen implementing:
/// - S02 (Administrator)
/// - S02-PO (Procurement Officer)
/// - S02-WO (Warehouse Officer)
/// - S02-SO (Sales Officer)
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    if (user == null) return const SizedBox.shrink();

    final asyncDash = ref.watch(dashboardDataProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DashboardHeader(user: user),
          const SizedBox(height: 24),
          asyncDash.when(
            loading:
                () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child: Center(child: CircularProgressIndicator()),
                ),
            error: (err, _) {
              final failure = err is ApiFailure ? err : null;
              return ErrorStateBanner(
                message:
                    failure?.message ??
                    'Unable to load dashboard data from the server.',
                code: failure?.code,
                onRetry: () => ref.invalidate(dashboardDataProvider),
              );
            },
            data: (data) {
              return switch (user.role) {
                UserRole.admin => _AdminDashboardBody(data: data),
                UserRole.po => _PoDashboardBody(data: data),
                UserRole.wo => _WoDashboardBody(data: data, user: user),
                UserRole.so => _SoDashboardBody(data: data),
              };
            },
          ),
        ],
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final (subtitle, ctaLabel, ctaRoute) = switch (user.role) {
      UserRole.admin => (
        'Operational overview across all warehouses',
        'View Reports',
        '/reports',
      ),
      UserRole.po => (
        'Procurement operations, suppliers, and purchase orders',
        '+ Create Purchase Order',
        '/purchase-orders/new',
      ),
      UserRole.wo => (
        'Assigned Warehouses: ${user.assignedWarehousesLabel}',
        'View Shipments',
        '/shipments',
      ),
      UserRole.so => (
        'Customer orders, stock reservations, and delivery tracking',
        '+ Create Sales Order',
        '/sales-orders/new',
      ),
    };

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dashboard',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: ScwmsColors.textPrimaryOf(context),
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 14,
                color: ScwmsColors.textSecondary,
              ),
            ),
          ],
        ),
        ElevatedButton(
          onPressed: () => context.go(ctaRoute),
          child: Text(ctaLabel),
        ),
      ],
    );
  }
}

class _ResponsiveKpiRow extends StatelessWidget {
  const _ResponsiveKpiRow({required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols =
            w >= 1060 ? cards.length : (w >= 720 ? 3 : (w >= 460 ? 2 : 1));
        const gap = 16.0;
        final rows = <Widget>[];
        for (int i = 0; i < cards.length; i += cols) {
          final slice = cards.sublist(
            i,
            (i + cols) > cards.length ? cards.length : (i + cols),
          );
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int j = 0; j < cols; j++) ...[
                    if (j > 0) const SizedBox(width: gap),
                    Expanded(
                      child:
                          j < slice.length ? slice[j] : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int r = 0; r < rows.length; r++) ...[
              if (r > 0) const SizedBox(height: gap),
              rows[r],
            ],
          ],
        );
      },
    );
  }
}

class _SplitTwoColumn extends StatelessWidget {
  const _SplitTwoColumn({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 960) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 24), right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 22, child: left),
            const SizedBox(width: 24),
            Expanded(flex: 10, child: right),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// S02 — ADMINISTRATOR DASHBOARD
// ---------------------------------------------------------------------------

class _AdminDashboardBody extends StatelessWidget {
  const _AdminDashboardBody({required this.data});

  final DashboardPayload data;

  @override
  Widget build(BuildContext context) {
    final salesVal = data.metricByKey('monthlySales')?.value;
    final salesCount = data.metricByKey('salesOrderCount')?.value ?? 0;
    final purchasesVal = data.metricByKey('monthlyPurchases')?.value;
    final activeWh = data.metricByKey('activeWarehouses')?.value ?? 0;
    final pendingCount =
        data.metricByKey('pendingApprovals')?.value ??
        data.pendingApprovals.length;
    final outOfStockCount =
        data.lowStockAlerts
            .where((a) => a.stockStatus.toUpperCase() == 'OUT_OF_STOCK')
            .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResponsiveKpiRow(
          cards: [
            KpiCard(
              title: 'Monthly Sales',
              value: ScwmsFormatters.currency(salesVal, showDecimals: false),
              subtitle: '$salesCount active orders',
            ),
            KpiCard(
              title: 'Monthly Purchases',
              value: ScwmsFormatters.currency(
                purchasesVal,
                showDecimals: false,
              ),
              subtitle: 'Approved purchase value',
            ),
            KpiCard(
              title: 'Active Warehouses',
              value: '$activeWh',
              subtitle: 'Operational locations',
            ),
            KpiCard(
              title: 'Low-Stock Products',
              value: '${data.lowStockAlerts.length}',
              subtitle: '$outOfStockCount out of stock',
              icon: Icons.warning_amber_outlined,
              iconColor: ScwmsColors.warning,
              subtitleColor: ScwmsColors.warning,
            ),
            KpiCard(
              title: 'Pending Approvals',
              value: '$pendingCount',
              subtitle: 'Awaiting admin review',
              icon: Icons.assignment_outlined,
              iconColor: ScwmsColors.warning,
              subtitleColor: ScwmsColors.warning,
            ),
          ],
        ),
        const SizedBox(height: 24),
        _SplitTwoColumn(
          left: AnalyticsBarChartCard(
            title: 'Monthly Financial Overview (Live)',
            subtitle: 'Calculated from active Sales & Approved Purchase Orders',
            points: [
              AnalyticsBarPoint(
                label: 'Monthly Sales',
                value: double.tryParse('${salesVal ?? 0}') ?? 0,
                formattedValue: ScwmsFormatters.currency(
                  salesVal,
                  showDecimals: false,
                ),
                color: ScwmsColors.primary,
              ),
              AnalyticsBarPoint(
                label: 'Monthly Purchases',
                value: double.tryParse('${purchasesVal ?? 0}') ?? 0,
                formattedValue: ScwmsFormatters.currency(
                  purchasesVal,
                  showDecimals: false,
                ),
                color: ScwmsColors.info,
              ),
            ],
          ),
          right: AnalyticsBarChartCard(
            title: 'Operational Queue Snapshot',
            subtitle: 'Live counts across active warehouses',
            points: [
              AnalyticsBarPoint(
                label: 'Active Sales Orders',
                value: double.tryParse('$salesCount') ?? 0,
                formattedValue: '$salesCount',
                color: ScwmsColors.success,
              ),
              AnalyticsBarPoint(
                label: 'Pending PO Approvals',
                value: double.tryParse('$pendingCount') ?? 0,
                formattedValue: '$pendingCount',
                color: ScwmsColors.warning,
              ),
              AnalyticsBarPoint(
                label: 'Low-Stock Alerts',
                value: data.lowStockAlerts.length.toDouble(),
                formattedValue: '${data.lowStockAlerts.length}',
                color: ScwmsColors.error,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _SplitTwoColumn(
          left: SectionCard(
            title: 'Pending Approvals',
            badge: StatusBadge(
              label: '$pendingCount pending',
              tone: BadgeTone.amber,
            ),
            actionLabel: 'View all purchase orders',
            onAction: () => context.go('/purchase-orders'),
            child:
                data.pendingApprovals.isEmpty
                    ? const EmptyStateBox(
                      message: 'No purchase orders awaiting approval.',
                    )
                    : EnterpriseTableContainer(
                      minWidth: 0,
                      child: DataTable(
                        headingRowHeight: 44,
                        dataRowMinHeight: 54,
                        dataRowMaxHeight: 62,
                        horizontalMargin: 16,
                        columnSpacing: 12,
                        headingRowColor: WidgetStateProperty.all(
                          ScwmsColors.tableHeaderOf(context),
                        ),
                        columns: const [
                          DataColumn(label: _Th('PO NUMBER')),
                          DataColumn(label: _Th('SUPPLIER')),
                          DataColumn(label: _Th('WAREHOUSE')),
                          DataColumn(label: _Th('REQUESTED BY')),
                          DataColumn(label: _Th('TOTAL (USD)'), numeric: true),
                          DataColumn(label: _Th('STATUS')),
                          DataColumn(label: _Th('ACTION')),
                        ],
                        rows: [
                          for (final po in data.pendingApprovals)
                            DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    po.orderNumber,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 118,
                                    ),
                                    child: Text(
                                      po.supplierName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    po.warehouseName,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: ScwmsColors.textSecondary,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    po.requestedBy,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: ScwmsColors.textSecondary,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    ScwmsFormatters.currency(po.total),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                DataCell(StatusBadge.fromStatus(po.status)),
                                DataCell(
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      minimumSize: Size.zero,
                                    ),
                                    onPressed:
                                        () => context.go(
                                          '/purchase-orders/${po.id}',
                                        ),
                                    child: const Text('Review'),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
          ),
          right: SectionCard(
            title: 'Low Stock Alerts',
            actionLabel: 'View inventory',
            onAction: () => context.go('/inventory'),
            child:
                data.lowStockAlerts.isEmpty
                    ? const EmptyStateBox(
                      message: 'All stock levels are healthy.',
                    )
                    : Column(
                      children: [
                        for (
                          int i = 0;
                          i < data.lowStockAlerts.length;
                          i++
                        ) ...[
                          if (i > 0) const Divider(height: 1),
                          _LowStockTile(row: data.lowStockAlerts[i]),
                        ],
                      ],
                    ),
          ),
        ),
        const SizedBox(height: 24),
        SectionCard(
          title: 'Recent Activity',
          actionLabel: 'View audit log',
          onAction: () => context.go('/audit-log'),
          child:
              data.recentActivity.isEmpty
                  ? const EmptyStateBox(message: 'No recent audit activity.')
                  : EnterpriseTableContainer(
                    minWidth: 820,
                    child: DataTable(
                      headingRowHeight: 44,
                      dataRowMinHeight: 50,
                      dataRowMaxHeight: 56,
                      horizontalMargin: 20,
                      columnSpacing: 20,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: const [
                        DataColumn(label: _Th('TIMESTAMP')),
                        DataColumn(label: _Th('ACTOR')),
                        DataColumn(label: _Th('ACTION')),
                        DataColumn(label: _Th('REFERENCE')),
                        DataColumn(label: _Th('WAREHOUSE')),
                      ],
                      rows: [
                        for (final ev in data.recentActivity)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  ScwmsFormatters.dateTime(ev.timestamp),
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ev.actorName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              DataCell(Text(ev.action)),
                              DataCell(
                                Text(
                                  ev.referenceNumber,
                                  style: const TextStyle(
                                    color: ScwmsColors.primary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ev.warehouseName,
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// S02-PO — PROCUREMENT OFFICER DASHBOARD
// ---------------------------------------------------------------------------

class _PoDashboardBody extends StatelessWidget {
  const _PoDashboardBody({required this.data});

  final DashboardPayload data;

  @override
  Widget build(BuildContext context) {
    final activeSuppliers = data.metricByKey('activeSuppliers')?.value ?? 0;
    final openPos =
        data.metricByKey('openPurchaseOrders')?.value ??
        data.openPurchaseOrders.length;
    final openVal = data.metricByKey('openPurchaseValue')?.value ?? 0;
    final pending = data.metricByKey('pendingApprovals')?.value ?? 0;
    final overdue = data.metricByKey('overdueDeliveries')?.value ?? 0;
    final outOfStock =
        data.lowStockAlerts
            .where((a) => a.stockStatus.toUpperCase() == 'OUT_OF_STOCK')
            .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResponsiveKpiRow(
          cards: [
            KpiCard(
              title: 'Active Suppliers',
              value: '$activeSuppliers',
              subtitle: 'Approved vendor records',
              icon: Icons.local_shipping_outlined,
              iconColor: ScwmsColors.primary,
            ),
            KpiCard(
              title: 'Open Purchase Orders',
              value: '$openPos',
              subtitle:
                  'Total value ${ScwmsFormatters.currency(openVal, showDecimals: false)}',
              icon: Icons.shopping_cart_outlined,
              iconColor: ScwmsColors.primary,
            ),
            KpiCard(
              title: 'Pending Approvals',
              value: '$pending',
              subtitle: 'Awaiting admin review',
              icon: Icons.assignment_outlined,
              iconColor: ScwmsColors.warning,
              subtitleColor: ScwmsColors.warning,
            ),
            KpiCard(
              title: 'Overdue Deliveries',
              value: '$overdue',
              subtitle: 'Past expected ETA',
              icon: Icons.warning_amber_outlined,
              iconColor: ScwmsColors.error,
              subtitleColor: ScwmsColors.error,
            ),
            KpiCard(
              title: 'Low-Stock Products',
              value: '${data.lowStockAlerts.length}',
              subtitle: '$outOfStock out of stock',
              icon: Icons.inventory_2_outlined,
              iconColor: ScwmsColors.warning,
              subtitleColor: ScwmsColors.warning,
            ),
          ],
        ),
        const SizedBox(height: 24),
        AnalyticsBarChartCard(
          title: 'Procurement Pipeline Overview (Live)',
          subtitle:
              'Real-time counts from active purchase orders & stock alerts',
          points: [
            AnalyticsBarPoint(
              label: 'Open Purchase Orders',
              value: double.tryParse('$openPos') ?? 0,
              formattedValue: '$openPos',
              color: ScwmsColors.primary,
            ),
            AnalyticsBarPoint(
              label: 'Pending Approvals',
              value: double.tryParse('$pending') ?? 0,
              formattedValue: '$pending',
              color: ScwmsColors.warning,
            ),
            AnalyticsBarPoint(
              label: 'Overdue Deliveries',
              value: double.tryParse('$overdue') ?? 0,
              formattedValue: '$overdue',
              color: ScwmsColors.error,
            ),
            AnalyticsBarPoint(
              label: 'Low-Stock SKUs',
              value: data.lowStockAlerts.length.toDouble(),
              formattedValue: '${data.lowStockAlerts.length}',
              color: ScwmsColors.info,
            ),
          ],
        ),
        const SizedBox(height: 24),
        _SplitTwoColumn(
          left: SectionCard(
            title: 'Open Purchase Orders',
            actionLabel: 'View all purchase orders',
            onAction: () => context.go('/purchase-orders'),
            child:
                data.openPurchaseOrders.isEmpty
                    ? const EmptyStateBox(message: 'No open purchase orders.')
                    : EnterpriseTableContainer(
                      minWidth: 0,
                      child: DataTable(
                        headingRowHeight: 44,
                        dataRowMinHeight: 52,
                        dataRowMaxHeight: 60,
                        horizontalMargin: 16,
                        columnSpacing: 12,
                        headingRowColor: WidgetStateProperty.all(
                          ScwmsColors.tableHeaderOf(context),
                        ),
                        columns: const [
                          DataColumn(label: _Th('PO Number')),
                          DataColumn(label: _Th('Supplier')),
                          DataColumn(label: _Th('Warehouse')),
                          DataColumn(label: _Th('Expected ETA')),
                          DataColumn(label: _Th('Total (USD)'), numeric: true),
                          DataColumn(label: _Th('Status')),
                          DataColumn(label: _Th('Action')),
                        ],
                        rows: [
                          for (final po in data.openPurchaseOrders)
                            DataRow(
                              cells: [
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 112,
                                    ),
                                    child: Text(
                                      po.orderNumber,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 108,
                                    ),
                                    child: Text(
                                      po.supplierName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    po.warehouseName,
                                    style: const TextStyle(
                                      color: ScwmsColors.textSecondary,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    ScwmsFormatters.dateOnly(
                                      po.expectedArrival,
                                    ),
                                    style: const TextStyle(
                                      color: ScwmsColors.textSecondary,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    ScwmsFormatters.currency(po.total),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                DataCell(StatusBadge.fromStatus(po.status)),
                                DataCell(
                                  TextButton(
                                    onPressed:
                                        () => context.go(
                                          '/purchase-orders/${po.id}',
                                        ),
                                    child: const Text('View'),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
          ),
          right: SectionCard(
            title: 'Overdue & Upcoming Deliveries',
            actionLabel: 'View schedule',
            onAction: () => context.go('/purchase-orders'),
            footerNote:
                'Note: ETA expiry triggers an alert only; stock increases after warehouse receipt.',
            child:
                data.deliveries.isEmpty
                    ? const EmptyStateBox(message: 'No scheduled deliveries.')
                    : Column(
                      children: [
                        for (int i = 0; i < data.deliveries.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${data.deliveries[i].orderNumber} · ${data.deliveries[i].supplierName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${data.deliveries[i].warehouseName} · ETA: ${ScwmsFormatters.dateOnly(data.deliveries[i].expectedArrival)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: ScwmsColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                StatusBadge.fromStatus(
                                  data.deliveries[i].isOverdue
                                      ? 'OVERDUE'
                                      : data.deliveries[i].status,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
          ),
        ),
        const SizedBox(height: 24),
        SectionCard(
          title: 'Low-Stock Products Requiring Replenishment',
          actionLabel: 'View inventory',
          onAction: () => context.go('/inventory'),
          child:
              data.lowStockAlerts.isEmpty
                  ? const EmptyStateBox(message: 'No low-stock products.')
                  : EnterpriseTableContainer(
                    minWidth: 860,
                    child: DataTable(
                      headingRowHeight: 44,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 56,
                      horizontalMargin: 20,
                      columnSpacing: 16,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: const [
                        DataColumn(label: _Th('SKU')),
                        DataColumn(label: _Th('Product Name')),
                        DataColumn(label: _Th('Warehouse')),
                        DataColumn(label: _Th('Available'), numeric: true),
                        DataColumn(label: _Th('Incoming'), numeric: true),
                        DataColumn(label: _Th('Min Threshold'), numeric: true),
                        DataColumn(label: _Th('Status')),
                        DataColumn(label: _Th('Action')),
                      ],
                      rows: [
                        for (final r in data.lowStockAlerts)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  r.sku,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              DataCell(Text(r.productName)),
                              DataCell(
                                Text(
                                  r.warehouseName,
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ScwmsFormatters.quantity(r.available),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(ScwmsFormatters.quantity(r.incoming)),
                              ),
                              DataCell(
                                Text(ScwmsFormatters.quantity(r.threshold)),
                              ),
                              DataCell(StatusBadge.fromStatus(r.stockStatus)),
                              DataCell(
                                TextButton(
                                  onPressed:
                                      () => context.go('/purchase-orders/new'),
                                  child: const Text('Create PO'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// S02-WO — WAREHOUSE OFFICER DASHBOARD
// ---------------------------------------------------------------------------

/// Pure formatter grouping backend `usablePhysicalStock:<unit>` metrics
/// strictly by unit of measure without summing incompatible units.
({String displayValue, String subtitle, bool hasMultipleUnits})
formatWarehouseStockByUnit(
  List<DashboardMetric> metrics, {
  required int warehouseCount,
}) {
  final stockMetrics =
      metrics.where((m) => m.key.startsWith('usablePhysicalStock')).toList();
  final whLabel =
      warehouseCount == 1
          ? '1 assigned warehouse'
          : '$warehouseCount assigned warehouses';
  if (stockMetrics.isEmpty) {
    return (
      displayValue: '0',
      subtitle: 'Across $whLabel',
      hasMultipleUnits: false,
    );
  }
  final parts = <String>[];
  for (final m in stockMetrics) {
    final qty = ScwmsFormatters.quantity(m.value);
    var unit = (m.unit ?? '').trim();
    if (unit.isEmpty && m.key.contains(':')) {
      unit = m.key.substring(m.key.indexOf(':') + 1).trim();
    }
    parts.add(unit.isNotEmpty ? '$qty $unit' : qty);
  }
  if (parts.length == 1) {
    return (
      displayValue: parts.first,
      subtitle: 'Across $whLabel',
      hasMultipleUnits: false,
    );
  }
  return (
    displayValue: parts.join(' · '),
    subtitle: 'Grouped by unit across $whLabel',
    hasMultipleUnits: true,
  );
}

class _WoDashboardBody extends StatelessWidget {
  const _WoDashboardBody({required this.data, required this.user});

  final DashboardPayload data;
  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final stockSummary = formatWarehouseStockByUnit(
      data.metrics,
      warehouseCount: user.warehouses.length,
    );
    final incoming =
        data.metricByKey('incomingAwaitingReceipt')?.value ??
        data.incomingAwaitingReceipt.length;
    final toPrepare =
        data.metricByKey('ordersToPrepare')?.value ??
        data.ordersToPrepare.length;
    final activeSh =
        data.metricByKey('activeShipments')?.value ??
        data.activeShipments.length;
    final outOfStock =
        data.lowStockAlerts
            .where((a) => a.stockStatus.toUpperCase() == 'OUT_OF_STOCK')
            .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResponsiveKpiRow(
          cards: [
            KpiCard(
              key: const Key('wo_usable_stock_kpi'),
              title: 'Usable Physical Stock',
              value: stockSummary.displayValue,
              subtitle: stockSummary.subtitle,
              icon: Icons.inventory_2_outlined,
              valueFontSize: stockSummary.hasMultipleUnits ? 20 : 28,
              valueMaxLines: stockSummary.hasMultipleUnits ? 2 : 1,
            ),
            KpiCard(
              title: 'Low-Stock SKUs',
              value: '${data.lowStockAlerts.length}',
              subtitle: '$outOfStock out of stock',
              icon: Icons.warning_amber_outlined,
              iconColor: ScwmsColors.warning,
              subtitleColor: ScwmsColors.warning,
            ),
            KpiCard(
              title: 'Incoming Awaiting Receipt',
              value: '$incoming',
              subtitle: 'Purchase orders to inspect',
              icon: Icons.local_shipping_outlined,
            ),
            KpiCard(
              title: 'Orders to Prepare',
              value: '$toPrepare',
              subtitle: 'Reserved & ready to pack',
              icon: Icons.inventory_outlined,
            ),
            KpiCard(
              title: 'Active Shipments',
              value: '$activeSh',
              subtitle: 'Preparing & in transit',
              icon: Icons.local_mall_outlined,
              iconColor: ScwmsColors.primary,
              subtitleColor: ScwmsColors.primary,
            ),
          ],
        ),
        const SizedBox(height: 24),
        AnalyticsBarChartCard(
          title: 'Warehouse Operations Workload (Live)',
          subtitle:
              'Assigned warehouse receiving, preparation & shipment queues',
          points: [
            AnalyticsBarPoint(
              label: 'Incoming Awaiting Receipt',
              value: double.tryParse('$incoming') ?? 0,
              formattedValue: '$incoming',
              color: ScwmsColors.info,
            ),
            AnalyticsBarPoint(
              label: 'Orders to Prepare',
              value: double.tryParse('$toPrepare') ?? 0,
              formattedValue: '$toPrepare',
              color: ScwmsColors.warning,
            ),
            AnalyticsBarPoint(
              label: 'Active Shipments',
              value: double.tryParse('$activeSh') ?? 0,
              formattedValue: '$activeSh',
              color: ScwmsColors.primary,
            ),
            AnalyticsBarPoint(
              label: 'Low-Stock Alerts',
              value: data.lowStockAlerts.length.toDouble(),
              formattedValue: '${data.lowStockAlerts.length}',
              color: ScwmsColors.error,
            ),
          ],
        ),
        const SizedBox(height: 24),
        _SplitTwoColumn(
          left: SectionCard(
            title: 'Incoming Goods Awaiting Receipt',
            actionLabel: 'View purchase orders',
            onAction: () => context.go('/purchase-orders'),
            child:
                data.incomingAwaitingReceipt.isEmpty
                    ? const EmptyStateBox(
                      message: 'No incoming goods awaiting receipt.',
                    )
                    : EnterpriseTableContainer(
                      minWidth: 0,
                      child: DataTable(
                        headingRowHeight: 44,
                        dataRowMinHeight: 52,
                        dataRowMaxHeight: 60,
                        horizontalMargin: 16,
                        columnSpacing: 12,
                        headingRowColor: WidgetStateProperty.all(
                          ScwmsColors.tableHeaderOf(context),
                        ),
                        columns: const [
                          DataColumn(label: _Th('PO Number')),
                          DataColumn(label: _Th('Supplier')),
                          DataColumn(label: _Th('Warehouse')),
                          DataColumn(label: _Th('ETA')),
                          DataColumn(label: _Th('Status')),
                          DataColumn(label: _Th('Action')),
                        ],
                        rows: [
                          for (final po in data.incomingAwaitingReceipt)
                            DataRow(
                              cells: [
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 112,
                                    ),
                                    child: Text(
                                      po.orderNumber,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 108,
                                    ),
                                    child: Text(
                                      po.supplierName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    po.warehouseName,
                                    style: const TextStyle(
                                      color: ScwmsColors.textSecondary,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    ScwmsFormatters.dateOnly(
                                      po.expectedArrival,
                                    ),
                                    style: const TextStyle(
                                      color: ScwmsColors.textSecondary,
                                    ),
                                  ),
                                ),
                                DataCell(StatusBadge.fromStatus(po.status)),
                                DataCell(
                                  TextButton(
                                    onPressed:
                                        () => context.go(
                                          '/purchase-orders/${po.id}/receive',
                                        ),
                                    child: const Text('Receive'),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
          ),
          right: SectionCard(
            title: 'Orders Awaiting Preparation',
            actionLabel: 'View sales orders',
            onAction: () => context.go('/sales-orders'),
            child:
                data.ordersToPrepare.isEmpty
                    ? const EmptyStateBox(
                      message: 'No reserved orders awaiting preparation.',
                    )
                    : Column(
                      children: [
                        for (
                          int i = 0;
                          i < data.ordersToPrepare.length;
                          i++
                        ) ...[
                          if (i > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${data.ordersToPrepare[i].orderNumber} · ${data.ordersToPrepare[i].customerName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${data.ordersToPrepare[i].warehouseName} · ${ScwmsFormatters.quantity(data.ordersToPrepare[i].reservedQty)} units reserved',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: ScwmsColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed:
                                      () => context.go(
                                        '/sales-orders/${data.ordersToPrepare[i].id}',
                                      ),
                                  child: const Text('Prepare'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
          ),
        ),
        const SizedBox(height: 24),
        SectionCard(
          title: 'Active Shipments',
          actionLabel: 'View all shipments',
          onAction: () => context.go('/shipments'),
          child:
              data.activeShipments.isEmpty
                  ? const EmptyStateBox(message: 'No active shipments.')
                  : EnterpriseTableContainer(
                    minWidth: 860,
                    child: DataTable(
                      headingRowHeight: 44,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 56,
                      horizontalMargin: 20,
                      columnSpacing: 16,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: const [
                        DataColumn(label: _Th('Shipment #')),
                        DataColumn(label: _Th('Sales Order #')),
                        DataColumn(label: _Th('Warehouse')),
                        DataColumn(label: _Th('Customer')),
                        DataColumn(label: _Th('Dispatch Date')),
                        DataColumn(label: _Th('Status')),
                        DataColumn(label: _Th('Action')),
                      ],
                      rows: [
                        for (final sh in data.activeShipments)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  sh.shipmentNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  sh.salesOrderNumber,
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  sh.warehouseName,
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(Text(sh.customerName)),
                              DataCell(
                                Text(
                                  sh.dispatchedAt == null
                                      ? 'Pending'
                                      : ScwmsFormatters.dateOnly(
                                        sh.dispatchedAt,
                                      ),
                                  style: TextStyle(
                                    color: ScwmsColors.textSecondary,
                                    fontStyle:
                                        sh.dispatchedAt == null
                                            ? FontStyle.italic
                                            : FontStyle.normal,
                                  ),
                                ),
                              ),
                              DataCell(StatusBadge.fromStatus(sh.status)),
                              DataCell(
                                TextButton(
                                  onPressed:
                                      () => context.go('/shipments/${sh.id}'),
                                  child: const Text('View'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// S02-SO — SALES OFFICER DASHBOARD
// ---------------------------------------------------------------------------

class _SoDashboardBody extends StatelessWidget {
  const _SoDashboardBody({required this.data});

  final DashboardPayload data;

  @override
  Widget build(BuildContext context) {
    final monthlySales = data.metricByKey('monthlySales')?.value;
    final salesCount = data.metricByKey('salesOrderCount')?.value ?? 0;
    final activeCustomers = data.metricByKey('activeCustomers')?.value ?? 0;
    final openOrders =
        data.metricByKey('openSalesOrders')?.value ??
        data.openSalesOrders.length;
    final completedOrders =
        data.metricByKey('completedOrders')?.value ??
        data.completedSalesOrders.length;
    final awaitingDelivery =
        data.metricByKey('shipmentsAwaitingDelivery')?.value ??
        data.activeShipments.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResponsiveKpiRow(
          cards: [
            KpiCard(
              title: 'Monthly Sales',
              value: ScwmsFormatters.currency(
                monthlySales,
                showDecimals: false,
              ),
              subtitle: '$salesCount orders this month',
              icon: Icons.payments_outlined,
              iconColor: ScwmsColors.primary,
            ),
            KpiCard(
              title: 'Active Customers',
              value: '$activeCustomers',
              subtitle: 'Registered accounts',
              icon: Icons.people_outline,
            ),
            KpiCard(
              title: 'Open Sales Orders',
              value: '$openOrders',
              subtitle: 'Stock reserved',
              icon: Icons.receipt_long_outlined,
            ),
            KpiCard(
              title: 'Completed Orders (MTD)',
              value: '$completedOrders',
              subtitle: 'Delivered & closed',
              icon: Icons.check_circle_outline,
              iconColor: ScwmsColors.success,
              subtitleColor: ScwmsColors.success,
            ),
            KpiCard(
              title: 'Shipments Awaiting Delivery',
              value: '$awaitingDelivery',
              subtitle: 'In transit to customers',
              icon: Icons.local_shipping_outlined,
              iconColor: ScwmsColors.info,
              subtitleColor: ScwmsColors.info,
            ),
          ],
        ),
        const SizedBox(height: 24),
        AnalyticsBarChartCard(
          title: 'Sales & Fulfillment Overview (Live)',
          subtitle: 'Live customer order and shipment pipeline counts',
          points: [
            AnalyticsBarPoint(
              label: 'Open Sales Orders',
              value: double.tryParse('$openOrders') ?? 0,
              formattedValue: '$openOrders',
              color: ScwmsColors.primary,
            ),
            AnalyticsBarPoint(
              label: 'Completed Orders (MTD)',
              value: double.tryParse('$completedOrders') ?? 0,
              formattedValue: '$completedOrders',
              color: ScwmsColors.success,
            ),
            AnalyticsBarPoint(
              label: 'Shipments Awaiting Delivery',
              value: double.tryParse('$awaitingDelivery') ?? 0,
              formattedValue: '$awaitingDelivery',
              color: ScwmsColors.info,
            ),
          ],
        ),
        const SizedBox(height: 24),
        _SplitTwoColumn(
          left: SectionCard(
            title: 'Open Sales Orders',
            actionLabel: 'View all sales orders',
            onAction: () => context.go('/sales-orders'),
            child:
                data.openSalesOrders.isEmpty
                    ? const EmptyStateBox(message: 'No open sales orders.')
                    : EnterpriseTableContainer(
                      minWidth: 0,
                      child: DataTable(
                        headingRowHeight: 44,
                        dataRowMinHeight: 52,
                        dataRowMaxHeight: 60,
                        horizontalMargin: 12,
                        columnSpacing: 10,
                        headingRowColor: WidgetStateProperty.all(
                          ScwmsColors.tableHeaderOf(context),
                        ),
                        columns: const [
                          DataColumn(label: _Th('Order #')),
                          DataColumn(label: _Th('Customer')),
                          DataColumn(label: _Th('Warehouse')),
                          DataColumn(label: _Th('Reserved'), numeric: true),
                          DataColumn(label: _Th('Total (USD)'), numeric: true),
                          DataColumn(label: _Th('Status')),
                          DataColumn(label: _Th('Action')),
                        ],
                        rows: [
                          for (final so in data.openSalesOrders)
                            DataRow(
                              cells: [
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 135,
                                    ),
                                    child: Text(
                                      so.orderNumber,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 130,
                                    ),
                                    child: Text(
                                      so.customerName,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 100,
                                    ),
                                    child: Text(
                                      so.warehouseName,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: ScwmsColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    ScwmsFormatters.quantity(so.reservedQty),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    ScwmsFormatters.currency(so.total),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                DataCell(StatusBadge.fromStatus(so.status)),
                                DataCell(
                                  TextButton(
                                    onPressed:
                                        () => context.go(
                                          '/sales-orders/${so.id}',
                                        ),
                                    child: const Text('View'),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
          ),
          right: SectionCard(
            title: 'Shipments Awaiting Delivery',
            actionLabel: 'View shipments',
            onAction: () => context.go('/shipments'),
            child:
                data.activeShipments.isEmpty
                    ? const EmptyStateBox(
                      message: 'No shipments awaiting delivery.',
                    )
                    : Column(
                      children: [
                        for (
                          int i = 0;
                          i < data.activeShipments.length;
                          i++
                        ) ...[
                          if (i > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${data.activeShipments[i].shipmentNumber} · ${data.activeShipments[i].customerName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${data.activeShipments[i].salesOrderNumber} · ${data.activeShipments[i].dispatchedAt != null ? 'Dispatched: ${ScwmsFormatters.dateOnly(data.activeShipments[i].dispatchedAt)}' : 'Preparing'}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: ScwmsColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                StatusBadge.fromStatus(
                                  data.activeShipments[i].status,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
          ),
        ),
        const SizedBox(height: 24),
        SectionCard(
          title: 'Recent Completed Orders',
          actionLabel: 'View sales history',
          onAction: () => context.go('/sales-orders'),
          child:
              data.completedSalesOrders.isEmpty
                  ? const EmptyStateBox(message: 'No completed sales orders.')
                  : EnterpriseTableContainer(
                    minWidth: 860,
                    child: DataTable(
                      headingRowHeight: 44,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 56,
                      horizontalMargin: 20,
                      columnSpacing: 16,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: const [
                        DataColumn(label: _Th('Order #')),
                        DataColumn(label: _Th('Customer')),
                        DataColumn(label: _Th('Warehouse')),
                        DataColumn(label: _Th('Delivered Date')),
                        DataColumn(label: _Th('Total (USD)'), numeric: true),
                        DataColumn(label: _Th('Status')),
                        DataColumn(label: _Th('Action')),
                      ],
                      rows: [
                        for (final so in data.completedSalesOrders)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  so.orderNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(Text(so.customerName)),
                              DataCell(
                                Text(
                                  so.warehouseName,
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ScwmsFormatters.dateOnly(so.deliveredDate),
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ScwmsFormatters.currency(so.total),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(StatusBadge.fromStatus(so.status)),
                              DataCell(
                                TextButton(
                                  onPressed:
                                      () =>
                                          context.go('/sales-orders/${so.id}'),
                                  child: const Text('View'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
        ),
      ],
    );
  }
}

class _LowStockTile extends StatelessWidget {
  const _LowStockTile({required this.row});

  final DashboardLowStockRow row;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: ScwmsColors.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${row.sku} · ${row.warehouseName}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: ScwmsColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Available: ${ScwmsFormatters.quantity(row.available)} / Min: ${ScwmsFormatters.quantity(row.threshold)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: ScwmsColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          StatusBadge.fromStatus(row.stockStatus),
        ],
      ),
    );
  }
}

class _Th extends StatelessWidget {
  const _Th(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: ScwmsColors.textSecondary,
        letterSpacing: 0.3,
      ),
    );
  }
}
