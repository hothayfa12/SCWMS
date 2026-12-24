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
import '../data/sales_repository.dart';

/// S17 — Sales Orders List Screen.
class SalesOrdersScreen extends ConsumerStatefulWidget {
  const SalesOrdersScreen({super.key});

  @override
  ConsumerState<SalesOrdersScreen> createState() => _SalesOrdersScreenState();
}

class _SalesOrdersScreenState extends ConsumerState<SalesOrdersScreen> {
  final _searchCtrl = TextEditingController();
  String _status = '';
  String _sort = '';
  int _page = 0;
  bool _loading = true;
  ApiFailure? _error;
  PaginatedResult<SalesOrderDetail>? _data;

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
      final res = await ref
          .read(salesRepositoryProvider)
          .listOrders(
            page: _page,
            size: pageSize,
            q: _searchCtrl.text,
            status: _status.isEmpty ? null : _status,
            sort: _sort.isEmpty ? null : _sort,
          );
      if (!mounted) return;
      setState(() {
        _data = res;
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
    final canCreate =
        user?.role == UserRole.so ||
        (user?.hasPermission('SALES_ORDER_CREATE') ?? false);
    final showFinancial = user?.role != UserRole.wo;
    final items = _data?.items ?? const <SalesOrderDetail>[];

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
                    'Sales Orders',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Track customer orders, active stock reservations, and fulfillment progress.',
                    style: TextStyle(
                      fontSize: 14,
                      color: ScwmsColors.textSecondary,
                    ),
                  ),
                ],
              ),
              if (canCreate)
                ElevatedButton.icon(
                  onPressed: () => context.go('/sales-orders/new'),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Create Sales Order'),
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
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 280,
                        child: TextField(
                          controller: _searchCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Search by SO number...',
                            prefixIcon: Icon(Icons.search, size: 18),
                          ),
                          onSubmitted: (_) {
                            _page = 0;
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<String>(
                          value: _status,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All Statuses'),
                            ),
                            DropdownMenuItem(
                              value: 'RESERVED',
                              child: Text('Reserved'),
                            ),
                            DropdownMenuItem(
                              value: 'PREPARING',
                              child: Text('Preparing'),
                            ),
                            DropdownMenuItem(
                              value: 'IN_TRANSIT',
                              child: Text('In Transit'),
                            ),
                            DropdownMenuItem(
                              value: 'COMPLETED',
                              child: Text('Completed'),
                            ),
                            DropdownMenuItem(
                              value: 'CANCELLED',
                              child: Text('Cancelled'),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _status = v ?? '';
                              _page = 0;
                            });
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 185,
                        child: DropdownButtonFormField<String>(
                          value: _sort,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Sort'),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('Newest First'),
                            ),
                            DropdownMenuItem(
                              value: 'createdAt,asc',
                              child: Text('Oldest First'),
                            ),
                            DropdownMenuItem(
                              value: 'total,desc',
                              child: Text('Total (High-Low)'),
                            ),
                            DropdownMenuItem(
                              value: 'total,asc',
                              child: Text('Total (Low-High)'),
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
                      OutlinedButton.icon(
                        onPressed: () {
                          _page = 0;
                          _load();
                        },
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Apply'),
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
                  const EmptyStateBox(message: 'No sales orders found.')
                else
                  EnterpriseTableContainer(
                    minWidth: 0,
                    child: DataTable(
                      headingRowHeight: 46,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 58,
                      horizontalMargin: 12,
                      columnSpacing: 10,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: [
                        const DataColumn(label: Text('SO NUMBER')),
                        const DataColumn(label: Text('CUSTOMER')),
                        const DataColumn(label: Text('WAREHOUSE')),
                        const DataColumn(label: Text('CREATED')),
                        const DataColumn(label: Text('RES.'), numeric: true),
                        if (showFinancial)
                          const DataColumn(label: Text('TOTAL'), numeric: true),
                        const DataColumn(label: Text('STATUS')),
                        const DataColumn(label: Text('ACTIONS')),
                      ],
                      rows: [
                        for (final so in items)
                          DataRow(
                            cells: [
                              DataCell(
                                Tooltip(
                                  message: so.orderNumber,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 124,
                                    ),
                                    child: Text(
                                      so.orderNumber,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              DataCell(
                                Tooltip(
                                  message: so.customerName,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 124,
                                    ),
                                    child: Text(
                                      so.customerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ),
                              ),
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 92,
                                  ),
                                  child: Text(
                                    so.warehouseName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ScwmsFormatters.dateOnly(so.createdAt),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              DataCell(
                                Text(
                                  ScwmsFormatters.quantity(so.reservedQuantity),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              if (showFinancial)
                                DataCell(
                                  Text(
                                    so.total == null
                                        ? '—'
                                        : ScwmsFormatters.currency(so.total),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              DataCell(StatusBadge.fromStatus(so.status)),
                              DataCell(
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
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
                const Divider(height: 1),
                PaginationBar(
                  page: _data?.page ?? 0,
                  totalPages: _data?.totalPages ?? 1,
                  totalElements: _data?.totalElements ?? items.length,
                  itemCount: items.length,
                  pageSize: _data?.size ?? 20,
                  entityLabel: 'sales orders',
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
}
