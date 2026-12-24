import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../sales/data/sales_repository.dart';
import '../data/customer_repository.dart';
import 'customer_dialogs.dart';

/// S16 — Customer Details Screen.
class CustomerDetailsScreen extends ConsumerStatefulWidget {
  const CustomerDetailsScreen({super.key, required this.customerId});

  final String customerId;

  @override
  ConsumerState<CustomerDetailsScreen> createState() =>
      _CustomerDetailsScreenState();
}

class _CustomerDetailsScreenState extends ConsumerState<CustomerDetailsScreen> {
  bool _loading = true;
  ApiFailure? _error;
  CustomerItem? _customer;
  List<SalesOrderDetail> _orders = const [];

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
      final c = await ref
          .read(customerRepositoryProvider)
          .getCustomer(widget.customerId);
      final orders =
          (await ref
              .read(salesRepositoryProvider)
              .listOrders(customerId: widget.customerId, size: 20)).items;
      if (!mounted) return;
      setState(() {
        _customer = c;
        _orders = orders;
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
    final canManage =
        ref
            .watch(authControllerProvider)
            .user
            ?.hasPermission('CUSTOMER_MANAGE') ??
        false;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null || _customer == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _error?.message ?? 'Customer not found.',
          code: _error?.code,
          onRetry: _load,
        ),
      );
    }

    final c = _customer!;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/customers'),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Customers'),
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
                    c.name,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  StatusBadge.fromStatus(c.status),
                ],
              ),
              if (canManage)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final ok = await CustomerFormDialog.show(
                          context,
                          existing: c,
                        );
                        if (ok) await _load();
                      },
                      child: const Text('Edit Customer'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () => context.go('/sales-orders/new'),
                      child: const Text('+ Create Sales Order'),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: ScwmsColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ScwmsColors.borderOf(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Customer Information',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 32,
                  runSpacing: 14,
                  children: [
                    _Kv('Contact Person', c.contactPerson),
                    _Kv('Email', c.email),
                    _Kv('Phone', c.phone),
                    _Kv('Notes', (c.notes ?? '').isEmpty ? '—' : c.notes!),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(height: 1),
                const SizedBox(height: 14),
                const Text(
                  'Delivery Addresses',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    for (final a in c.addresses)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ScwmsColors.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: ScwmsColors.borderOf(context),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.label,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ScwmsColors.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              a.formatted,
                              style: const TextStyle(fontSize: 13.5),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionCard(
            title: 'Sales Order History (${_orders.length})',
            actionLabel: 'View all sales orders →',
            onAction: () => context.go('/sales-orders'),
            child:
                _orders.isEmpty
                    ? const EmptyStateBox(message: 'No sales orders yet.')
                    : EnterpriseTableContainer(
                      minWidth: 0,
                      child: DataTable(
                        headingRowHeight: 44,
                        dataRowMinHeight: 50,
                        dataRowMaxHeight: 56,
                        horizontalMargin: 20,
                        headingRowColor: WidgetStateProperty.all(
                          ScwmsColors.tableHeaderOf(context),
                        ),
                        columns: const [
                          DataColumn(label: Text('Order #')),
                          DataColumn(label: Text('Warehouse')),
                          DataColumn(label: Text('Order Date')),
                          DataColumn(label: Text('Total (USD)'), numeric: true),
                          DataColumn(label: Text('Status')),
                          DataColumn(label: Text('Action')),
                        ],
                        rows: [
                          for (final so in _orders)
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
                                DataCell(Text(so.warehouseName)),
                                DataCell(
                                  Text(ScwmsFormatters.dateOnly(so.createdAt)),
                                ),
                                DataCell(
                                  Text(
                                    so.total == null
                                        ? '—'
                                        : ScwmsFormatters.currency(so.total),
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
