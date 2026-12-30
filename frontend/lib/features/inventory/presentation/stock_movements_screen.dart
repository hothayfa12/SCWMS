import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// S14 — Stock Movements Audit Trail Screen (ADMIN & WO scoped).
class StockMovementsScreen extends ConsumerStatefulWidget {
  const StockMovementsScreen({super.key});

  @override
  ConsumerState<StockMovementsScreen> createState() =>
      _StockMovementsScreenState();
}

class _StockMovementsScreenState extends ConsumerState<StockMovementsScreen> {
  final _refCtrl = TextEditingController();
  String _warehouseId = '';
  String _type = '';
  String _sort = '';
  int _page = 0;
  bool _loading = true;
  ApiFailure? _error;

  PaginatedResult<StockMovementItem>? _data;
  List<WarehouseItem> _warehouses = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _refCtrl.dispose();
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
            .listMovements(
              page: _page,
              size: pageSize,
              warehouseId: _warehouseId,
              type: _type,
              reference: _refCtrl.text,
              sort: _sort.isEmpty ? null : _sort,
            ),
        ref.read(warehouseRepositoryProvider).listWarehouses(size: 100),
      ]);
      if (!mounted) return;
      setState(() {
        _data = results[0] as PaginatedResult<StockMovementItem>;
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

  StatusBadge _movementBadge(String type) {
    return switch (type.toUpperCase()) {
      'PURCHASE_RECEIPT' || 'RECEIPT' => const StatusBadge(
        label: 'Goods Receipt',
        tone: BadgeTone.green,
      ),
      'RESERVE' => const StatusBadge(
        label: 'Reservation',
        tone: BadgeTone.purple,
      ),
      'RELEASE' => const StatusBadge(
        label: 'Reservation Release',
        tone: BadgeTone.neutral,
      ),
      'SALE_DISPATCH' ||
      'DISPATCH' => const StatusBadge(label: 'Dispatch', tone: BadgeTone.blue),
      'DAMAGED' => const StatusBadge(label: 'Damaged', tone: BadgeTone.red),
      _ => StatusBadge.fromStatus(type),
    };
  }

  @override
  Widget build(BuildContext context) {
    final items = _data?.items ?? const <StockMovementItem>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Stock Movements',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: ScwmsColors.textPrimaryOf(context),
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Documented audit trail of all inventory balance changes (read-only)',
            style: TextStyle(
              fontSize: 14,
              color: ScwmsColors.textSecondaryOf(context),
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
                        width: 240,
                        child: TextField(
                          controller: _refCtrl,
                          onSubmitted: (_) {
                            _page = 0;
                            _load();
                          },
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search, size: 18),
                            hintText: 'Ref: PO-... or SO-...',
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
                        width: 190,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _type,
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All Types'),
                            ),
                            DropdownMenuItem(
                              value: 'PURCHASE_RECEIPT',
                              child: Text('Goods Receipt'),
                            ),
                            DropdownMenuItem(
                              value: 'RESERVE',
                              child: Text('Reservation'),
                            ),
                            DropdownMenuItem(
                              value: 'RELEASE',
                              child: Text('Reservation Release'),
                            ),
                            DropdownMenuItem(
                              value: 'SALE_DISPATCH',
                              child: Text('Dispatch'),
                            ),
                            DropdownMenuItem(
                              value: 'DAMAGED',
                              child: Text('Damaged'),
                            ),
                          ],
                          onChanged: (v) {
                            _type = v ?? '';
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
                          decoration: const InputDecoration(labelText: 'Sort'),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('Newest First'),
                            ),
                            DropdownMenuItem(
                              value: 'at,asc',
                              child: Text('Oldest First'),
                            ),
                            DropdownMenuItem(
                              value: 'type,asc',
                              child: Text('Type (A-Z)'),
                            ),
                            DropdownMenuItem(
                              value: 'type,desc',
                              child: Text('Type (Z-A)'),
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
                        '${_data?.totalElements ?? items.length} ${(_data?.totalElements ?? items.length) == 1 ? 'movement' : 'movements'}',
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
                  const EmptyStateBox(message: 'No stock movements found.')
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
                      columns: const [
                        DataColumn(label: Text('Timestamp')),
                        DataColumn(label: Text('Product (SKU)')),
                        DataColumn(label: Text('Warehouse')),
                        DataColumn(label: Text('Movement Type')),
                        DataColumn(label: Text('Quantity'), numeric: true),
                        DataColumn(label: Text('Source Reference')),
                        DataColumn(label: Text('Performed By')),
                      ],
                      rows: [
                        for (final m in items)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  ScwmsFormatters.dateTime(m.timestamp),
                                  style: TextStyle(
                                    color: ScwmsColors.textSecondaryOf(context),
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '${m.productName} (${m.productSku})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              DataCell(Text(m.warehouseName)),
                              DataCell(_movementBadge(m.type)),
                              DataCell(
                                Text(
                                  m.quantity,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color:
                                        m.quantity.startsWith('+')
                                            ? (ScwmsColors.isDark(context)
                                                ? const Color(0xFF4ADE80)
                                                : ScwmsColors.success)
                                            : (m.quantity.startsWith('-')
                                                ? ScwmsColors.errorTextOf(
                                                  context,
                                                )
                                                : ScwmsColors.textPrimaryOf(
                                                  context,
                                                )),
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  m.referenceNumber,
                                  style: const TextStyle(
                                    color: ScwmsColors.primary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              DataCell(Text(m.performedBy)),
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
                  entityLabel: 'movements',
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
