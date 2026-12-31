import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/shipment_repository.dart';

/// S21 — Shipment Details & Lifecycle Screen (Prepare -> Dispatch -> Deliver).
class ShipmentDetailsScreen extends ConsumerStatefulWidget {
  const ShipmentDetailsScreen({super.key, required this.shipmentId});

  final String shipmentId;

  @override
  ConsumerState<ShipmentDetailsScreen> createState() =>
      _ShipmentDetailsScreenState();
}

class _ShipmentDetailsScreenState extends ConsumerState<ShipmentDetailsScreen> {
  bool _loading = true;
  bool _acting = false;
  ApiFailure? _error;
  ShipmentDetail? _shipment;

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
      final s = await ref
          .read(shipmentRepositoryProvider)
          .getShipment(widget.shipmentId);
      if (!mounted) return;
      setState(() {
        _shipment = s;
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

  Future<void> _executeAction(String action) async {
    final s = _shipment;
    if (s == null) return;

    final (title, body, confirmLabel) = switch (action) {
      'PREPARE' => (
        'Start Preparation',
        'Mark shipment ${s.shipmentNumber} as Preparing? Stock remains reserved until dispatch.',
        'Start Preparation',
      ),
      'DISPATCH' => (
        'Confirm Dispatch',
        'Dispatch ${s.shipmentNumber}? This will deduct reserved quantities from usable physical inventory and record a SALE_DISPATCH movement.',
        'Confirm Dispatch',
      ),
      'DELIVER' => (
        'Confirm Delivery',
        'Confirm ${s.shipmentNumber} has been delivered to ${s.customerName}? Stock was already deducted at dispatch and will not be deducted again.',
        'Confirm Delivery',
      ),
      _ => ('Confirm', 'Proceed with $action?', 'Confirm'),
    };

    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(title),
            content: SizedBox(width: 420, child: Text(body)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(confirmLabel),
              ),
            ],
          ),
    );
    if (ok != true || !mounted) return;

    setState(() {
      _acting = true;
      _error = null;
    });
    try {
      final repo = ref.read(shipmentRepositoryProvider);
      final updated = switch (action) {
        'PREPARE' => await repo.prepare(id: s.id, expectedVersion: s.version),
        'DISPATCH' => await repo.dispatch(id: s.id, expectedVersion: s.version),
        'DELIVER' => await repo.deliver(id: s.id, expectedVersion: s.version),
        _ => s,
      };
      if (!mounted) return;
      setState(() {
        _shipment = updated;
        _acting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Shipment ${updated.shipmentNumber} updated to ${updated.status}.',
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

  int _stepIndex(String status) {
    return switch (status) {
      'PENDING_PREPARATION' => 0,
      'PREPARING' => 1,
      'IN_TRANSIT' => 2,
      'DELIVERED' => 3,
      _ => -1,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_shipment == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _error?.message ?? 'Shipment not found.',
          code: _error?.code,
          onRetry: _load,
        ),
      );
    }

    final s = _shipment!;
    final step = _stepIndex(s.status);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/shipments'),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Shipments'),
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
                    s.shipmentNumber,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  StatusBadge.fromStatus(s.status),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed:
                        () => context.go('/sales-orders/${s.salesOrderId}'),
                    icon: const Icon(Icons.receipt_long_outlined, size: 16),
                    label: Text('Order ${s.orderNumber}'),
                  ),
                  if (s.allowedActions.contains('PREPARE'))
                    ElevatedButton.icon(
                      onPressed:
                          _acting ? null : () => _executeAction('PREPARE'),
                      icon: const Icon(Icons.inventory_2_outlined, size: 16),
                      label: const Text('Start Preparation'),
                    ),
                  if (s.allowedActions.contains('DISPATCH'))
                    ElevatedButton.icon(
                      onPressed:
                          _acting ? null : () => _executeAction('DISPATCH'),
                      icon: const Icon(Icons.local_shipping_outlined, size: 16),
                      label: const Text('Confirm Dispatch'),
                    ),
                  if (s.allowedActions.contains('DELIVER'))
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ScwmsColors.successFg,
                      ),
                      onPressed:
                          _acting ? null : () => _executeAction('DELIVER'),
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text('Confirm Delivery'),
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
          if (step >= 0) _LifecycleStepper(currentStep: step),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: ScwmsColors.infoBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: ScwmsColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: ScwmsColors.infoFg),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Inventory Invariant: Stock is deducted from Usable Physical once at Dispatch (not at Preparation or Delivery).',
                    style: TextStyle(
                      fontSize: 13,
                      color: ScwmsColors.infoFg,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 860;
              final infoCard = SectionCard(
                title: 'Shipment & Order Info',
                padding: const EdgeInsets.all(20),
                child: Wrap(
                  spacing: 24,
                  runSpacing: 14,
                  children: [
                    _Kv('Sales Order', s.orderNumber),
                    _Kv('Customer', s.customerName),
                    _Kv('Warehouse', s.warehouseName),
                    _Kv('Prepared By', s.preparedByName ?? '—'),
                    _Kv(
                      'Prepared At',
                      s.preparedAt == null
                          ? '—'
                          : ScwmsFormatters.dateTime(s.preparedAt!),
                    ),
                    _Kv(
                      'Dispatched At',
                      s.dispatchedAt == null
                          ? '—'
                          : ScwmsFormatters.dateTime(s.dispatchedAt!),
                    ),
                    _Kv(
                      'Delivered At',
                      s.deliveredAt == null
                          ? '—'
                          : ScwmsFormatters.dateTime(s.deliveredAt!),
                    ),
                  ],
                ),
              );
              final deliveryCard = SectionCard(
                title: 'Delivery Address & Contact',
                padding: const EdgeInsets.all(20),
                child: Wrap(
                  spacing: 24,
                  runSpacing: 14,
                  children: [
                    _Kv(
                      'Delivery Address',
                      (s.deliveryAddressSnapshot == null ||
                              s.deliveryAddressSnapshot!.isEmpty)
                          ? '—'
                          : s.deliveryAddressSnapshot!,
                    ),
                    _Kv('Contact Name', s.contactName ?? '—'),
                    _Kv('Contact Phone', s.contactPhone ?? '—'),
                    _Kv(
                      'Instructions',
                      (s.deliveryInstructions == null ||
                              s.deliveryInstructions!.isEmpty)
                          ? '—'
                          : s.deliveryInstructions!,
                    ),
                  ],
                ),
              );
              if (twoCols) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: infoCard),
                    const SizedBox(width: 16),
                    Expanded(child: deliveryCard),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [infoCard, const SizedBox(height: 16), deliveryCard],
              );
            },
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Packed Items (${s.items.length})',
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('SKU')),
                  DataColumn(label: Text('PRODUCT')),
                  DataColumn(label: Text('QUANTITY'), numeric: true),
                ],
                rows: [
                  for (final item in s.items)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            item.productSku,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text(item.productName)),
                        DataCell(Text(ScwmsFormatters.quantity(item.quantity))),
                      ],
                    ),
                ],
              ),
            ),
          ),
          if (s.timeline.isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionCard(
              title: 'Shipment Timeline',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final ev in s.timeline)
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

class _LifecycleStepper extends StatelessWidget {
  const _LifecycleStepper({required this.currentStep});

  final int currentStep;

  static const _steps = [
    ('Order Reserved', Icons.bookmark_added_outlined),
    ('Preparing', Icons.inventory_2_outlined),
    ('Dispatched', Icons.local_shipping_outlined),
    ('Delivered', Icons.check_circle_outline),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: ScwmsColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScwmsColors.borderOf(context)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        runSpacing: 12,
        children: [
          for (var i = 0; i < _steps.length; i++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor:
                      i < currentStep
                          ? ScwmsColors.successFg
                          : i == currentStep
                          ? ScwmsColors.primary
                          : ScwmsColors.neutralBg,
                  child: Icon(
                    i < currentStep ? Icons.check : _steps[i].$2,
                    size: 16,
                    color:
                        i <= currentStep
                            ? Colors.white
                            : ScwmsColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _steps[i].$1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        i == currentStep ? FontWeight.w700 : FontWeight.w500,
                    color:
                        i <= currentStep
                            ? ScwmsColors.textPrimaryOf(context)
                            : ScwmsColors.textSecondaryOf(context),
                  ),
                ),
              ],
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
      width: 210,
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
