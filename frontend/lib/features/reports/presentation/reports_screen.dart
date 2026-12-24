import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../core/utils/file_download_stub.dart'
    if (dart.library.js_interop) '../../../core/utils/file_download_web.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/confirm_and_pagination.dart';
import '../../../shared/widgets/kpi_card.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../warehouses/data/warehouse_repository.dart';
import '../data/report_repository.dart';

/// Pure helper formatting backend `/api/v1/reports/inventory` `totals.byUnit`
/// WITHOUT summing incompatible units (e.g. Pack + Piece are kept strictly separate).
({String displayValue, String subtitle, bool hasMultipleUnits})
formatInventoryMetricByUnit(
  Map<String, dynamic> totals,
  String key, {
  required String singleUnitFallbackSubtitle,
}) {
  final byUnit = totals['byUnit'];
  if (byUnit is List && byUnit.isNotEmpty) {
    final parts = <String>[];
    for (final item in byUnit) {
      if (item is Map) {
        final raw = (item[key] ?? '0').toString();
        final unitName = (item['unit'] ?? '').toString().trim();
        final qty = ScwmsFormatters.quantity(raw);
        parts.add(unitName.isNotEmpty ? '$qty $unitName' : qty);
      }
    }
    if (parts.length == 1) {
      return (
        displayValue: parts.first,
        subtitle: singleUnitFallbackSubtitle,
        hasMultipleUnits: false,
      );
    }
    if (parts.length > 1) {
      return (
        displayValue: parts.join(' · '),
        subtitle: 'Separate totals by unit (no cross-unit sum)',
        hasMultipleUnits: true,
      );
    }
  }
  return (
    displayValue: ScwmsFormatters.quantity((totals[key] ?? '0').toString()),
    subtitle: singleUnitFallbackSubtitle,
    hasMultipleUnits: false,
  );
}

/// S22 — Reports Screen (Inventory, Sales, Procurement + Real CSV Export).
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();

  String _activeType = 'inventory';
  String _warehouseId = '';
  String _status = '';
  int _page = 0;

  bool _loading = true;
  bool _exporting = false;
  ApiFailure? _error;
  ReportResponse? _report;
  List<WarehouseItem> _warehouses = const [];

  List<(String, String)> _allowedTabs(UserRole? role) {
    return switch (role) {
      UserRole.admin => const [
        ('inventory', 'Inventory'),
        ('sales', 'Sales'),
        ('procurement', 'Procurement'),
      ],
      UserRole.wo => const [('inventory', 'Inventory')],
      UserRole.so => const [('sales', 'Sales')],
      UserRole.po => const [('procurement', 'Procurement')],
      null => const [('inventory', 'Inventory')],
    };
  }

  @override
  void initState() {
    super.initState();
    final role = ref.read(authControllerProvider).user?.role;
    final tabs = _allowedTabs(role);
    _activeType = tabs.first.$1;
    _init();
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final wh = await ref
          .read(warehouseRepositoryProvider)
          .listWarehouses(size: 100);
      if (mounted) {
        setState(() => _warehouses = wh.items);
      }
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final pageSize =
        ref.read(authControllerProvider).preferences?.pageSize ?? 20;
    try {
      final res = await ref
          .read(reportRepositoryProvider)
          .fetchReport(
            _activeType,
            page: _page,
            size: pageSize,
            warehouseId: _warehouseId.isEmpty ? null : _warehouseId,
            from: _fromCtrl.text,
            to: _toCtrl.text,
            status: _status.isEmpty ? null : _status,
          );
      if (!mounted) return;
      setState(() {
        _report = res;
        _loading = false;
      });
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _exportCsv() async {
    setState(() {
      _exporting = true;
      _error = null;
    });
    try {
      final csv = await ref
          .read(reportRepositoryProvider)
          .exportCsv(
            _activeType,
            warehouseId: _warehouseId.isEmpty ? null : _warehouseId,
            from: _fromCtrl.text,
            to: _toCtrl.text,
            status: _status.isEmpty ? null : _status,
          );
      downloadCsvFile('scwms_${_activeType}_report.csv', csv);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exported scwms_${_activeType}_report.csv')),
      );
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  List<DropdownMenuItem<String>> _statusOptions() {
    if (_activeType == 'inventory') {
      return const [
        DropdownMenuItem(value: '', child: Text('All Statuses')),
        DropdownMenuItem(value: 'IN_STOCK', child: Text('In Stock')),
        DropdownMenuItem(value: 'LOW_STOCK', child: Text('Low Stock')),
        DropdownMenuItem(value: 'OUT_OF_STOCK', child: Text('Out of Stock')),
      ];
    }
    if (_activeType == 'sales') {
      return const [
        DropdownMenuItem(value: '', child: Text('All Statuses')),
        DropdownMenuItem(value: 'RESERVED', child: Text('Reserved')),
        DropdownMenuItem(value: 'PREPARING', child: Text('Preparing')),
        DropdownMenuItem(value: 'IN_TRANSIT', child: Text('In Transit')),
        DropdownMenuItem(value: 'COMPLETED', child: Text('Completed')),
      ];
    }
    return const [
      DropdownMenuItem(value: '', child: Text('All Statuses')),
      DropdownMenuItem(
        value: 'AWAITING_CONFIRMATION',
        child: Text('Awaiting Confirmation'),
      ),
      DropdownMenuItem(value: 'CONFIRMED', child: Text('Confirmed')),
      DropdownMenuItem(value: 'IN_TRANSIT', child: Text('In Transit')),
      DropdownMenuItem(
        value: 'PARTIALLY_RECEIVED',
        child: Text('Partially Received'),
      ),
      DropdownMenuItem(value: 'RECEIVED', child: Text('Received')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authControllerProvider).user?.role;
    final tabs = _allowedTabs(role);
    if (!tabs.any((t) => t.$1 == _activeType)) {
      _activeType = tabs.first.$1;
    }
    final rows = _report?.rows ?? const <Map<String, dynamic>>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reports',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Operational summaries and totals across inventory, sales, and procurement.',
                    style: TextStyle(
                      fontSize: 14,
                      color: ScwmsColors.textSecondary,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: _exporting ? null : _exportCsv,
                icon:
                    _exporting
                        ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.download_outlined, size: 18),
                label: const Text('Export CSV'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ScwmsColors.borderOf(context)),
              ),
            ),
            child: Wrap(
              spacing: 8,
              children: [
                for (final tab in tabs)
                  InkWell(
                    onTap: () {
                      if (_activeType == tab.$1) return;
                      setState(() {
                        _activeType = tab.$1;
                        _status = '';
                        _page = 0;
                      });
                      _load();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            width: 2,
                            color:
                                _activeType == tab.$1
                                    ? ScwmsColors.primary
                                    : Colors.transparent,
                          ),
                        ),
                      ),
                      child: Text(
                        tab.$2,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              _activeType == tab.$1
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                          color:
                              _activeType == tab.$1
                                  ? ScwmsColors.primary
                                  : ScwmsColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ScwmsColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ScwmsColors.borderOf(context)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String>(
                    value: _warehouseId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Warehouse'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('All Warehouses'),
                      ),
                      for (final w in _warehouses)
                        DropdownMenuItem(
                          value: w.id,
                          child: Text(w.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _warehouseId = v ?? ''),
                  ),
                ),
                if (_activeType != 'inventory') ...[
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: _fromCtrl,
                      decoration: const InputDecoration(
                        labelText: 'From',
                        hintText: 'YYYY-MM-DD',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: _toCtrl,
                      decoration: const InputDecoration(
                        labelText: 'To',
                        hintText: 'YYYY-MM-DD',
                      ),
                    ),
                  ),
                ],
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String>(
                    value: _status,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: _statusOptions(),
                    onChanged: (v) => setState(() => _status = v ?? ''),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    _page = 0;
                    _load();
                  },
                  child: const Text('Apply Filters'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            ErrorStateBanner(
              message: _error!.message,
              code: _error!.code,
              onRetry: _load,
            ),
            const SizedBox(height: 16),
          ],
          if (_report != null) ...[
            _buildKpis(_report!),
            const SizedBox(height: 16),
          ],
          Container(
            decoration: BoxDecoration(
              color: ScwmsColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ScwmsColors.borderOf(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Text(
                    _activeType == 'inventory'
                        ? 'Inventory Balance Summary'
                        : _activeType == 'sales'
                        ? 'Sales Orders Report'
                        : 'Procurement Report',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Divider(height: 1),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (rows.isEmpty)
                  const EmptyStateBox(
                    message: 'No report records match the selected filters.',
                  )
                else
                  EnterpriseTableContainer(
                    minWidth: 0,
                    child: _buildTable(rows),
                  ),
                const Divider(height: 1),
                PaginationBar(
                  page: _report?.page ?? 0,
                  totalPages: _report?.totalPages ?? 1,
                  totalElements: _report?.totalElements ?? rows.length,
                  itemCount: rows.length,
                  pageSize: _report?.size ?? 20,
                  entityLabel: 'rows',
                  onPageChanged: (p) {
                    setState(() => _page = p);
                    _load();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpis(ReportResponse r) {
    final t = r.totals;
    final usableFmt = formatInventoryMetricByUnit(
      t,
      'usablePhysical',
      singleUnitFallbackSubtitle: 'Excludes damaged units',
    );
    final reservedFmt = formatInventoryMetricByUnit(
      t,
      'reserved',
      singleUnitFallbackSubtitle: 'Held by open sales orders',
    );
    final availableFmt = formatInventoryMetricByUnit(
      t,
      'available',
      singleUnitFallbackSubtitle: 'Usable Physical - Reserved',
    );
    final byUnitList =
        (t['byUnit'] is List)
            ? (t['byUnit'] as List).whereType<Map>().toList()
            : const <Map>[];
    final cards =
        _activeType == 'inventory'
            ? [
              KpiCard(
                title: 'Reported SKUs',
                value: '${t['reportedSkus'] ?? r.totalElements}',
                subtitle: 'Across ${t['warehouseCount'] ?? 1} warehouse(s)',
              ),
              KpiCard(
                title: 'Usable Physical (By Unit)',
                value: usableFmt.displayValue,
                subtitle: usableFmt.subtitle,
              ),
              KpiCard(
                title: 'Reserved (By Unit)',
                value: reservedFmt.displayValue,
                subtitle: reservedFmt.subtitle,
              ),
              KpiCard(
                title: 'Available to Sell (By Unit)',
                value: availableFmt.displayValue,
                subtitle: availableFmt.subtitle,
              ),
            ]
            : [
              KpiCard(
                title: 'Total Orders',
                value: '${t['orderCount'] ?? r.totalElements}',
                subtitle:
                    _activeType == 'sales'
                        ? 'Excluding cancelled orders'
                        : 'Approved & active POs',
              ),
              KpiCard(
                title:
                    _activeType == 'sales'
                        ? 'Total Sales Value'
                        : 'Total Procurement Spend',
                value: ScwmsFormatters.currency((t['total'] ?? '0').toString()),
                subtitle: 'Currency: ${t['currency'] ?? 'USD'}',
              ),
            ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final cols =
                c.maxWidth >= 960 ? cards.length : (c.maxWidth >= 560 ? 2 : 1);
            final rows = <Widget>[];
            for (var i = 0; i < cards.length; i += cols) {
              final slice = cards.sublist(
                i,
                (i + cols) > cards.length ? cards.length : (i + cols),
              );
              rows.add(
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = 0; j < cols; j++) ...[
                        if (j > 0) const SizedBox(width: 14),
                        Expanded(
                          child:
                              j < slice.length
                                  ? slice[j]
                                  : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }
            return Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const SizedBox(height: 14),
                  rows[i],
                ],
              ],
            );
          },
        ),
        if (_activeType == 'inventory' && byUnitList.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Totals by Unit of Measure',
            footerNote:
                'Quantities with different units of measure are kept separate because no authoritative cross-unit conversion exists.',
            child: EnterpriseTableContainer(
              minWidth: 560,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(
                  ScwmsColors.tableHeaderOf(context),
                ),
                columns: const [
                  DataColumn(label: Text('Unit')),
                  DataColumn(label: Text('Usable Physical'), numeric: true),
                  DataColumn(label: Text('Reserved'), numeric: true),
                  DataColumn(label: Text('Available'), numeric: true),
                  DataColumn(label: Text('Incoming'), numeric: true),
                  DataColumn(label: Text('Damaged'), numeric: true),
                ],
                rows: [
                  for (final u in byUnitList)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            (u['unit'] ?? '—').toString(),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(
                          Text(
                            ScwmsFormatters.quantity(
                              (u['usablePhysical'] ?? '0').toString(),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            ScwmsFormatters.quantity(
                              (u['reserved'] ?? '0').toString(),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            ScwmsFormatters.quantity(
                              (u['available'] ?? '0').toString(),
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(
                          Text(
                            ScwmsFormatters.quantity(
                              (u['incoming'] ?? '0').toString(),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            ScwmsFormatters.quantity(
                              (u['damaged'] ?? '0').toString(),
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
      ],
    );
  }

  DataTable _buildTable(List<Map<String, dynamic>> rows) {
    if (_activeType == 'inventory') {
      return DataTable(
        headingRowHeight: 46,
        dataRowMinHeight: 50,
        dataRowMaxHeight: 56,
        horizontalMargin: 12,
        columnSpacing: 12,
        headingRowColor: WidgetStateProperty.all(
          ScwmsColors.tableHeaderOf(context),
        ),
        columns: const [
          DataColumn(label: Text('Warehouse')),
          DataColumn(label: Text('SKU')),
          DataColumn(label: Text('Product Name')),
          DataColumn(label: Text('Usable'), numeric: true),
          DataColumn(label: Text('Reserved'), numeric: true),
          DataColumn(label: Text('Available'), numeric: true),
          DataColumn(label: Text('Damaged'), numeric: true),
          DataColumn(label: Text('Status')),
        ],
        rows: [
          for (final r in rows)
            DataRow(
              cells: [
                DataCell(Text((r['warehouseName'] ?? '').toString())),
                DataCell(
                  Text(
                    (r['sku'] ?? '').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataCell(Text((r['productName'] ?? '').toString())),
                DataCell(
                  Text(
                    ScwmsFormatters.quantity(
                      (r['usablePhysical'] ?? '0').toString(),
                    ),
                  ),
                ),
                DataCell(
                  Text(
                    ScwmsFormatters.quantity((r['reserved'] ?? '0').toString()),
                  ),
                ),
                DataCell(
                  Text(
                    ScwmsFormatters.quantity(
                      (r['available'] ?? '0').toString(),
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataCell(
                  Text(
                    ScwmsFormatters.quantity((r['damaged'] ?? '0').toString()),
                  ),
                ),
                DataCell(
                  StatusBadge.fromStatus(
                    (r['stockStatus'] ?? 'IN_STOCK').toString(),
                  ),
                ),
              ],
            ),
        ],
      );
    }

    if (_activeType == 'procurement') {
      return DataTable(
        headingRowHeight: 46,
        dataRowMinHeight: 50,
        dataRowMaxHeight: 56,
        horizontalMargin: 12,
        columnSpacing: 12,
        headingRowColor: WidgetStateProperty.all(
          ScwmsColors.tableHeaderOf(context),
        ),
        columns: const [
          DataColumn(label: Text('PO Number')),
          DataColumn(label: Text('Supplier')),
          DataColumn(label: Text('Warehouse')),
          DataColumn(label: Text('Order Date')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('Payment')),
          DataColumn(label: Text('Total'), numeric: true),
        ],
        rows: [
          for (final r in rows)
            DataRow(
              cells: [
                DataCell(
                  Text(
                    (r['orderNumber'] ?? '').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataCell(
                  Text(
                    r['supplier'] is Map
                        ? (r['supplier']['name'] ?? '').toString()
                        : '',
                  ),
                ),
                DataCell(
                  Text(
                    r['warehouse'] is Map
                        ? (r['warehouse']['name'] ?? '').toString()
                        : '',
                  ),
                ),
                DataCell(Text((r['orderDate'] ?? '—').toString())),
                DataCell(
                  StatusBadge.fromStatus((r['status'] ?? '').toString()),
                ),
                DataCell(
                  StatusBadge.fromStatus((r['paymentStatus'] ?? '').toString()),
                ),
                DataCell(
                  Text(
                    ScwmsFormatters.currency((r['total'] ?? '0').toString()),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
        ],
      );
    }

    return DataTable(
      headingRowHeight: 46,
      dataRowMinHeight: 50,
      dataRowMaxHeight: 56,
      horizontalMargin: 12,
      columnSpacing: 12,
      headingRowColor: WidgetStateProperty.all(
        ScwmsColors.tableHeaderOf(context),
      ),
      columns: const [
        DataColumn(label: Text('SO Number')),
        DataColumn(label: Text('Customer')),
        DataColumn(label: Text('Warehouse')),
        DataColumn(label: Text('Created')),
        DataColumn(label: Text('Status')),
        DataColumn(label: Text('Total'), numeric: true),
      ],
      rows: [
        for (final r in rows)
          DataRow(
            cells: [
              DataCell(
                Text(
                  (r['orderNumber'] ?? '').toString(),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              DataCell(
                Text(
                  r['customer'] is Map
                      ? (r['customer']['name'] ?? '').toString()
                      : '',
                ),
              ),
              DataCell(
                Text(
                  r['warehouse'] is Map
                      ? (r['warehouse']['name'] ?? '').toString()
                      : '',
                ),
              ),
              DataCell(
                Text(
                  ScwmsFormatters.dateOnly((r['createdAt'] ?? '').toString()),
                ),
              ),
              DataCell(StatusBadge.fromStatus((r['status'] ?? '').toString())),
              DataCell(
                Text(
                  ScwmsFormatters.currency((r['total'] ?? '0').toString()),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
