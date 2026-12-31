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
import '../data/shipment_repository.dart';

/// S20 — Shipments List Screen.
class ShipmentsScreen extends ConsumerStatefulWidget {
  const ShipmentsScreen({super.key});

  @override
  ConsumerState<ShipmentsScreen> createState() => _ShipmentsScreenState();
}

class _ShipmentsScreenState extends ConsumerState<ShipmentsScreen> {
  final _searchCtrl = TextEditingController();
  String _status = '';
  String _sort = '';
  int _page = 0;
  bool _loading = true;
  ApiFailure? _error;
  PaginatedResult<ShipmentDetail>? _data;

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
          .read(shipmentRepositoryProvider)
          .listShipments(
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
    final items = _data?.items ?? const <ShipmentDetail>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Shipments',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                'Prepare, dispatch, and confirm delivery of outbound customer shipments.',
                style: TextStyle(
                  fontSize: 14,
                  color: ScwmsColors.textSecondary,
                ),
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
                            hintText: 'Search by shipment number...',
                            prefixIcon: Icon(Icons.search, size: 18),
                          ),
                          onSubmitted: (_) {
                            _page = 0;
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 220,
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
                              value: 'PENDING_PREPARATION',
                              child: Text('Pending Preparation'),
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
                              value: 'DELIVERED',
                              child: Text('Delivered'),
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
                        width: 205,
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
                              value: 'shipmentNumber,asc',
                              child: Text('Shipment # (A-Z)'),
                            ),
                            DropdownMenuItem(
                              value: 'shipmentNumber,desc',
                              child: Text('Shipment # (Z-A)'),
                            ),
                            DropdownMenuItem(
                              value: 'status,asc',
                              child: Text('Status (A-Z)'),
                            ),
                            DropdownMenuItem(
                              value: 'dispatchedAt,desc',
                              child: Text('Dispatched (Newest)'),
                            ),
                            DropdownMenuItem(
                              value: 'deliveredAt,desc',
                              child: Text('Delivered (Newest)'),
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
                  const EmptyStateBox(message: 'No shipments found.')
                else
                  EnterpriseTableContainer(
                    minWidth: 0,
                    child: DataTable(
                      headingRowHeight: 46,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 58,
                      horizontalMargin: 12,
                      columnSpacing: 12,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: const [
                        DataColumn(label: Text('SHIPMENT #')),
                        DataColumn(label: Text('SALES ORDER')),
                        DataColumn(label: Text('CUSTOMER')),
                        DataColumn(label: Text('WAREHOUSE')),
                        DataColumn(label: Text('STATUS')),
                        DataColumn(label: Text('DISPATCHED')),
                        DataColumn(label: Text('ACTIONS')),
                      ],
                      rows: [
                        for (final s in items)
                          DataRow(
                            cells: [
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 190,
                                  ),
                                  child: Text(
                                    s.shipmentNumber,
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
                                    maxWidth: 190,
                                  ),
                                  child: Text(
                                    s.orderNumber,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 160,
                                  ),
                                  child: Text(
                                    s.customerName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(Text(s.warehouseName)),
                              DataCell(StatusBadge.fromStatus(s.status)),
                              DataCell(
                                Text(
                                  s.dispatchedAt == null
                                      ? '—'
                                      : ScwmsFormatters.dateOnly(
                                        s.dispatchedAt!,
                                      ),
                                ),
                              ),
                              DataCell(
                                TextButton(
                                  onPressed:
                                      () => context.go('/shipments/${s.id}'),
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
                  entityLabel: 'shipments',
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
