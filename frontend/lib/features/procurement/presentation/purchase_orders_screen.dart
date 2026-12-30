import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../core/network/paginated_result.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/confirm_and_pagination.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../warehouses/data/warehouse_repository.dart';
import '../data/purchase_models.dart';
import '../data/purchase_repository.dart';

/// S07 — Purchase Orders List Screen.
class PurchaseOrdersScreen extends ConsumerStatefulWidget {
  const PurchaseOrdersScreen({super.key});

  @override
  ConsumerState<PurchaseOrdersScreen> createState() =>
      _PurchaseOrdersScreenState();
}

class _PurchaseOrdersScreenState extends ConsumerState<PurchaseOrdersScreen> {
  final _searchCtrl = TextEditingController();
  String _warehouseId = '';
  String _status = '';
  String _sort = '';
  int _page = 0;
  bool _loading = true;
  ApiFailure? _error;

  PaginatedResult<PurchaseOrderDetail>? _data;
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
      final pRepo = ref.read(purchaseRepositoryProvider);
      final wRepo = ref.read(warehouseRepositoryProvider);
      final res = await Future.wait([
        pRepo.listOrders(
          page: _page,
          size: pageSize,
          q: _searchCtrl.text,
          warehouseId: _warehouseId,
          status: _status,
          sort: _sort.isEmpty ? null : _sort,
        ),
        wRepo.listWarehouses(size: 100),
      ]);
      if (!mounted) return;
      setState(() {
        _data = res[0] as PaginatedResult<PurchaseOrderDetail>;
        _warehouses = (res[1] as PaginatedResult<WarehouseItem>).items;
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
    final canCreate = user?.hasPermission('PURCHASE_MANAGE') ?? false;
    final showFinancials = user?.role != UserRole.wo;
    final items = _data?.items ?? const <PurchaseOrderDetail>[];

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
                    'Purchase Orders',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: ScwmsColors.textPrimaryOf(context),
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Create, track, and manage supplier purchase orders',
                    style: TextStyle(
                      fontSize: 14,
                      color: ScwmsColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
              if (canCreate)
                ElevatedButton(
                  onPressed: () => context.go('/purchase-orders/new'),
                  child: const Text('+ Create Purchase Order'),
                ),
            ],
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
                        width: 280,
                        child: TextField(
                          controller: _searchCtrl,
                          onSubmitted: (_) {
                            _page = 0;
                            _load();
                          },
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search, size: 18),
                            hintText: 'Search by PO number...',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 190,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _warehouseId,
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('All Warehouses'),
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
                        width: 200,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _status,
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All Statuses'),
                            ),
                            DropdownMenuItem(
                              value: 'DRAFT',
                              child: Text('Draft'),
                            ),
                            DropdownMenuItem(
                              value: 'PENDING_APPROVAL',
                              child: Text('Pending Approval'),
                            ),
                            DropdownMenuItem(
                              value: 'AWAITING_CONFIRMATION',
                              child: Text('Awaiting Confirmation'),
                            ),
                            DropdownMenuItem(
                              value: 'CONFIRMED',
                              child: Text('Confirmed'),
                            ),
                            DropdownMenuItem(
                              value: 'IN_TRANSIT',
                              child: Text('In Transit'),
                            ),
                            DropdownMenuItem(
                              value: 'PARTIALLY_RECEIVED',
                              child: Text('Partially Received'),
                            ),
                            DropdownMenuItem(
                              value: 'RECEIVED',
                              child: Text('Received'),
                            ),
                            DropdownMenuItem(
                              value: 'REJECTED',
                              child: Text('Rejected'),
                            ),
                            DropdownMenuItem(
                              value: 'CANCELLED',
                              child: Text('Cancelled'),
                            ),
                          ],
                          onChanged: (v) {
                            _status = v ?? '';
                            _page = 0;
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _sort,
                          decoration: const InputDecoration(labelText: 'Sort'),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('Newest First'),
                            ),
                            DropdownMenuItem(
                              value: 'orderNumber,asc',
                              child: Text('PO # (A-Z)'),
                            ),
                            DropdownMenuItem(
                              value: 'orderNumber,desc',
                              child: Text('PO # (Z-A)'),
                            ),
                            DropdownMenuItem(
                              value: 'orderDate,desc',
                              child: Text('Order Date (Newest)'),
                            ),
                            DropdownMenuItem(
                              value: 'orderDate,asc',
                              child: Text('Order Date (Oldest)'),
                            ),
                            DropdownMenuItem(
                              value: 'expectedArrival,asc',
                              child: Text('ETA (Earliest)'),
                            ),
                            DropdownMenuItem(
                              value: 'status,asc',
                              child: Text('Status (A-Z)'),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _sort = v ?? '';
                              _page = 0;
                            });
                            _load();
                          },
                        ),
                      ),
                      Text(
                        '${_data?.totalElements ?? items.length} orders',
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
                  const EmptyStateBox(message: 'No purchase orders found.')
                else
                  EnterpriseTableContainer(
                    minWidth: 0,
                    child: DataTable(
                      headingRowHeight: 46,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 58,
                      horizontalMargin: 20,
                      columnSpacing: 16,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: [
                        const DataColumn(label: Text('PO NUMBER')),
                        const DataColumn(label: Text('SUPPLIER')),
                        const DataColumn(label: Text('WAREHOUSE')),
                        const DataColumn(label: Text('ORDER DATE')),
                        const DataColumn(label: Text('STATUS')),
                        if (showFinancials)
                          const DataColumn(
                            label: Text('TOTAL (USD)'),
                            numeric: true,
                          ),
                        const DataColumn(label: Text('ACTIONS')),
                      ],
                      rows: [
                        for (final po in items)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  po.orderNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(Text(po.supplierName)),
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
                                  ScwmsFormatters.dateOnly(po.orderDate),
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(StatusBadge.fromStatus(po.status)),
                              if (showFinancials)
                                DataCell(
                                  Text(
                                    po.total == null
                                        ? '—'
                                        : ScwmsFormatters.currency(po.total),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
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
                const Divider(height: 1),
                PaginationBar(
                  page: _data?.page ?? 0,
                  totalPages: _data?.totalPages ?? 1,
                  totalElements: _data?.totalElements ?? items.length,
                  itemCount: items.length,
                  pageSize: _data?.size ?? 20,
                  entityLabel: 'purchase orders',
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
