import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../core/network/paginated_result.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/confirm_and_pagination.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../warehouses/data/warehouse_repository.dart';
import '../data/inventory_repository.dart';

/// S13 — Inventory List Screen (Read-only stock balances).
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  final _searchCtrl = TextEditingController();
  String _warehouseId = '';
  String _stockStatus = '';
  String _sort = 'sku,asc';
  int _page = 0;
  bool _loading = true;
  ApiFailure? _error;

  PaginatedResult<InventoryListItem>? _data;
  List<WarehouseItem> _warehouses = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final pageSize =
        ref.read(authControllerProvider).preferences?.pageSize ?? 20;
    try {
      final results = await Future.wait([
        ref
            .read(inventoryRepositoryProvider)
            .listInventory(
              page: _page,
              size: pageSize,
              q: _searchCtrl.text,
              warehouseId: _warehouseId,
              stockStatus: _stockStatus,
              sort: _sort,
            ),
        ref.read(warehouseRepositoryProvider).listWarehouses(size: 100),
      ]);
      if (!mounted) return;
      setState(() {
        _data = results[0] as PaginatedResult<InventoryListItem>;
        _warehouses = (results[1] as PaginatedResult<WarehouseItem>).items;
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final canViewMovements = user?.hasPermission('MOVEMENT_READ') ?? false;
    final items = _data?.items ?? const <InventoryListItem>[];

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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Inventory',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: ScwmsColors.textPrimaryOf(context),
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Scope: ${user?.assignedWarehousesLabel ?? 'All'} · Read-only stock balances (changes require documented movements)',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: ScwmsColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
              if (canViewMovements)
                OutlinedButton(
                  onPressed: () => context.go('/inventory/movements'),
                  child: const Text('View Stock Movements →'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color:
                  ScwmsColors.isDark(context)
                      ? ScwmsColors.primary.withValues(alpha: 0.14)
                      : ScwmsColors.infoBg.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: ScwmsColors.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 18,
                  color: ScwmsColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Available to Sell = Usable Physical − Reserved. Damaged/blocked units are excluded; incoming purchase order stock cannot be sold before accepted receipt.',
                    style: TextStyle(
                      fontSize: 13,
                      color: ScwmsColors.textPrimaryOf(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            ErrorStateBanner(
              message: _error!.message,
              code: _error!.code,
              onRetry: _load,
            ),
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
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 260,
                        child: TextField(
                          controller: _searchCtrl,
                          onSubmitted: (_) {
                            _page = 0;
                            _load();
                          },
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search, size: 18),
                            hintText: 'Search SKU or product...',
                            suffixIcon: IconButton(
                              tooltip: 'Search inventory',
                              icon: const Icon(Icons.arrow_forward, size: 18),
                              onPressed: () {
                                _page = 0;
                                _load();
                              },
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 230,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _warehouseId,
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('All Assigned Warehouses'),
                            ),
                            for (final w in _warehouses)
                              DropdownMenuItem(
                                value: w.id,
                                child: Text(
                                  w.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) {
                            _warehouseId = v ?? '';
                            _page = 0;
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _stockStatus,
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All Statuses'),
                            ),
                            DropdownMenuItem(
                              value: 'IN_STOCK',
                              child: Text('In Stock'),
                            ),
                            DropdownMenuItem(
                              value: 'LOW_STOCK',
                              child: Text('Low Stock'),
                            ),
                            DropdownMenuItem(
                              value: 'OUT_OF_STOCK',
                              child: Text('Out of Stock'),
                            ),
                          ],
                          onChanged: (v) {
                            _stockStatus = v ?? '';
                            _page = 0;
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 175,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _sort,
                          items: const [
                            DropdownMenuItem(
                              value: 'sku,asc',
                              child: Text('Sort: SKU (A–Z)'),
                            ),
                            DropdownMenuItem(
                              value: 'available,asc',
                              child: Text('Available (Low–High)'),
                            ),
                            DropdownMenuItem(
                              value: 'available,desc',
                              child: Text('Available (High–Low)'),
                            ),
                            DropdownMenuItem(
                              value: 'usablePhysical,desc',
                              child: Text('Usable (High–Low)'),
                            ),
                          ],
                          onChanged: (v) {
                            _sort = v ?? 'sku,asc';
                            _page = 0;
                            _load();
                          },
                        ),
                      ),
                      Text(
                        '${_data?.totalElements ?? items.length} inventory records',
                        style: TextStyle(
                          fontSize: 13,
                          color: ScwmsColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (items.isEmpty)
                  const EmptyStateBox(message: 'No inventory records found.')
                else
                  EnterpriseTableContainer(
                    minWidth: 0,
                    child: DataTable(
                      headingRowHeight: 46,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 58,
                      horizontalMargin: 16,
                      columnSpacing: 14,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: const [
                        DataColumn(label: Text('SKU')),
                        DataColumn(label: Text('Product Name')),
                        DataColumn(label: Text('Warehouse')),
                        DataColumn(label: Text('Usable'), numeric: true),
                        DataColumn(label: Text('Reserved'), numeric: true),
                        DataColumn(label: Text('Available'), numeric: true),
                        DataColumn(label: Text('Damaged'), numeric: true),
                        DataColumn(label: Text('Incoming'), numeric: true),
                        DataColumn(label: Text('Status')),
                      ],
                      rows: [
                        for (final r in items)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  r.sku,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(Text(r.productName)),
                              DataCell(
                                Text(
                                  r.warehouseName,
                                  style: TextStyle(
                                    color: ScwmsColors.textSecondaryOf(context),
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ScwmsFormatters.quantity(r.usablePhysical),
                                ),
                              ),
                              DataCell(
                                Text(ScwmsFormatters.quantity(r.reserved)),
                              ),
                              DataCell(
                                Text(
                                  ScwmsFormatters.quantity(r.available),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color:
                                        r.stockStatus == 'OUT_OF_STOCK'
                                            ? ScwmsColors.errorTextOf(context)
                                            : (r.stockStatus == 'LOW_STOCK'
                                                ? ScwmsColors.warning
                                                : ScwmsColors.success),
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ScwmsFormatters.quantity(r.damaged),
                                  key: ValueKey('damaged_qty_${r.sku}'),
                                  style: TextStyle(
                                    fontWeight:
                                        (double.tryParse(r.damaged) ?? 0) > 0
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                    color:
                                        (double.tryParse(r.damaged) ?? 0) > 0
                                            ? ScwmsColors.errorTextOf(context)
                                            : ScwmsColors.textSecondaryOf(
                                              context,
                                            ),
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(ScwmsFormatters.quantity(r.incoming)),
                              ),
                              DataCell(StatusBadge.fromStatus(r.stockStatus)),
                            ],
                          ),
                      ],
                    ),
                  ),
                const Divider(height: 1),
                PaginationBar(
                  page: _data?.page ?? 0,
                  totalPages: _data?.totalPages ?? 1,
                  totalElements: _data?.totalElements ?? items.length,
                  itemCount: items.length,
                  pageSize: _data?.size ?? 20,
                  entityLabel: 'inventory records',
                  onPageChanged: (next) {
                    _page = next;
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
}
