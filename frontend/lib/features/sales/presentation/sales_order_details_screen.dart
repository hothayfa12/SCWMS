import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/sales_repository.dart';

/// S19 — Sales Order Details Screen.
class SalesOrderDetailsScreen extends ConsumerStatefulWidget {
  const SalesOrderDetailsScreen({super.key, required this.orderId});

  final String orderId;

  @override
  ConsumerState<SalesOrderDetailsScreen> createState() =>
      _SalesOrderDetailsScreenState();
}

class _SalesOrderDetailsScreenState
    extends ConsumerState<SalesOrderDetailsScreen> {
  bool _loading = true;
  bool _acting = false;
  ApiFailure? _error;
  SalesOrderDetail? _order;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final order = await ref
          .read(salesRepositoryProvider)
          .getOrder(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = order;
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

  Future<void> _cancelOrder() async {
    final o = _order;
    if (o == null) return;
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String? localErr;
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: Text('Cancel ${o.orderNumber}'),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Cancelling this sales order will immediately release all reserved stock back to available inventory and cancel its pending shipment.',
                      style: TextStyle(
                        fontSize: 13,
                        color: ScwmsColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Cancellation Reason *',
                        errorText: localErr,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Keep Order'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ScwmsColors.errorFg,
                  ),
                  onPressed: () {
                    if (reasonCtrl.text.trim().isEmpty) {
                      setLocal(() => localErr = 'Reason is required.');
                      return;
                    }
                    Navigator.of(ctx).pop(reasonCtrl.text.trim());
                  },
                  child: const Text('Confirm Cancellation'),
                ),
              ],
            );
          },
        );
      },
    );
    reasonCtrl.dispose();
    if (reason == null || !mounted) return;

    setState(() {
      _acting = true;
      _error = null;
    });
    try {
      final updated = await ref
          .read(salesRepositoryProvider)
          .cancelOrder(id: o.id, expectedVersion: o.version, reason: reason);
      if (!mounted) return;
      setState(() {
        _order = updated;
        _acting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order ${updated.orderNumber} cancelled and reservation released.',
          ),
        ),
      );
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _acting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final showFinancial =
        ref.watch(authControllerProvider).user?.role != UserRole.wo;

    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_order == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _error?.message ?? 'Sales order not found.',
          code: _error?.code,
          onRetry: _load,
        ),
      );
    }

    final o = _order!;
    final canCancel = o.allowedActions.contains('CANCEL');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/sales-orders'),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Sales Orders'),
              style: TextButton.styleFrom(
                foregroundColor: ScwmsColors.textSecondary,
                padding: EdgeInsets.zero,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                children: [
                  Text(
                    o.orderNumber,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  StatusBadge.fromStatus(o.status),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (o.shipmentId != null && o.shipmentId!.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => context.go('/shipments/${o.shipmentId}'),
                      icon: const Icon(Icons.local_shipping_outlined, size: 16),
                      label: const Text('View Linked Shipment'),
                    ),
                  if (canCancel)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ScwmsColors.errorFg,
                      ),
                      onPressed: _acting ? null : _cancelOrder,
                      icon: const Icon(Icons.cancel_outlined, size: 16),
                      label: const Text('Cancel Order'),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            ErrorStateBanner(message: _error!.message, code: _error!.code),
            const SizedBox(height: 16),
          ],
          SectionCard(
            title: 'Order Information',
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 32,
              runSpacing: 16,
              children: [
                _Kv('Customer', o.customerName),
                _Kv('Source Warehouse', o.warehouseName),
                _Kv('Created At', ScwmsFormatters.dateTime(o.createdAt)),
                _Kv(
                  'Reserved Quantity',
                  ScwmsFormatters.quantity(o.reservedQuantity),
                ),
                if (showFinancial)
                  _Kv(
                    'Order Total',
                    o.total == null ? '—' : ScwmsFormatters.currency(o.total),
                  ),
                _Kv(
                  'Delivery Address',
                  (o.deliveryAddressSnapshot == null ||
                          o.deliveryAddressSnapshot!.isEmpty)
                      ? '—'
                      : o.deliveryAddressSnapshot!,
                ),
                if (o.notes != null && o.notes!.isNotEmpty)
                  _Kv('Notes', o.notes!),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Order Items (${o.items.length})',
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  const DataColumn(label: Text('SKU')),
                  const DataColumn(label: Text('PRODUCT')),
                  const DataColumn(label: Text('QUANTITY'), numeric: true),
                  const DataColumn(label: Text('RESERVED'), numeric: true),
                  if (showFinancial) ...[
                    const DataColumn(label: Text('UNIT PRICE'), numeric: true),
                    const DataColumn(label: Text('LINE TOTAL'), numeric: true),
                  ],
                ],
                rows: [
                  for (final line in o.items)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            line.productSku,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text(line.productName)),
                        DataCell(Text(ScwmsFormatters.quantity(line.quantity))),
                        DataCell(
                          Text(ScwmsFormatters.quantity(line.reservedQty)),
                        ),
                        if (showFinancial) ...[
                          DataCell(
                            Text(
                              line.unitPrice == null
                                  ? '—'
                                  : ScwmsFormatters.currency(line.unitPrice),
                            ),
                          ),
                          DataCell(
                            Text(
                              line.lineTotal == null
                                  ? '—'
                                  : ScwmsFormatters.currency(line.lineTotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
          if (o.timeline.isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionCard(
              title: 'Audit Timeline',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final ev in o.timeline)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          StatusBadge.fromStatus(ev.action),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              ev.actorName.isEmpty
                                  ? ev.action
                                  : '${ev.action} by ${ev.actorName}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            ScwmsFormatters.dateTime(ev.at),
                            style: const TextStyle(
                              fontSize: 12,
                              color: ScwmsColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Kv extends StatelessWidget {
  const _Kv(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: ScwmsColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
