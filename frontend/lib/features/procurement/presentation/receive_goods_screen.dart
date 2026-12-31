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
import '../data/purchase_models.dart';
import '../data/purchase_repository.dart';

class _ReceiptRowState {
  _ReceiptRowState(this.line)
    : acceptedCtrl = TextEditingController(text: line.remainingQty),
      damagedCtrl = TextEditingController(text: '0'),
      notesCtrl = TextEditingController();

  final PurchaseOrderLine line;
  final TextEditingController acceptedCtrl;
  final TextEditingController damagedCtrl;
  final TextEditingController notesCtrl;

  void dispose() {
    acceptedCtrl.dispose();
    damagedCtrl.dispose();
    notesCtrl.dispose();
  }
}

/// S12 — Receive Goods Screen (Warehouse Officer).
class ReceiveGoodsScreen extends ConsumerStatefulWidget {
  const ReceiveGoodsScreen({super.key, required this.orderId});

  final String orderId;

  @override
  ConsumerState<ReceiveGoodsScreen> createState() => _ReceiveGoodsScreenState();
}

class _ReceiveGoodsScreenState extends ConsumerState<ReceiveGoodsScreen> {
  bool _loading = true;
  bool _submitting = false;
  ApiFailure? _error;
  String? _validationError;
  PurchaseOrderDetail? _order;
  final List<_ReceiptRowState> _rows = [];
  String? _pendingIdempotencyKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final order = await ref
          .read(purchaseRepositoryProvider)
          .getOrder(widget.orderId);
      if (!mounted) return;
      for (final r in _rows) {
        r.dispose();
      }
      _rows.clear();
      for (final item in order.items) {
        _rows.add(_ReceiptRowState(item));
      }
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

  double get _totalOrdered =>
      _rows.fold(0, (s, r) => s + (double.tryParse(r.line.orderedQty) ?? 0));
  double get _totalAccepted => _rows.fold(
    0,
    (s, r) => s + (double.tryParse(r.acceptedCtrl.text.trim()) ?? 0),
  );
  double get _totalDamaged => _rows.fold(
    0,
    (s, r) => s + (double.tryParse(r.damagedCtrl.text.trim()) ?? 0),
  );

  Future<void> _submit() async {
    final o = _order;
    if (o == null) return;

    final inputs = <ReceiptLineInput>[];
    for (final r in _rows) {
      final acc = double.tryParse(r.acceptedCtrl.text.trim());
      final dmg = double.tryParse(r.damagedCtrl.text.trim());
      final rem = double.tryParse(r.line.remainingQty) ?? 0;
      if (acc == null || dmg == null || acc < 0 || dmg < 0) {
        setState(
          () =>
              _validationError = 'Enter non-negative quantities for all rows.',
        );
        return;
      }
      if (acc + dmg > rem + 0.0001) {
        setState(
          () =>
              _validationError =
                  '${r.line.productSku}: Accepted + Damaged exceeds remaining quantity (${ScwmsFormatters.quantity(rem)}).',
        );
        return;
      }
      if (acc + dmg > 0) {
        inputs.add(
          ReceiptLineInput(
            purchaseOrderItemId: r.line.id,
            acceptedQty: r.acceptedCtrl.text.trim(),
            damagedQty: r.damagedCtrl.text.trim(),
            inspectionNotes: r.notesCtrl.text.trim(),
          ),
        );
      }
    }

    if (inputs.isEmpty) {
      setState(
        () => _validationError = 'Enter at least one accepted or damaged unit.',
      );
      return;
    }

    // Reuse a stable idempotency key per attempt to prevent duplicate receipts.
    _pendingIdempotencyKey ??= ref.read(apiClientProvider).newIdempotencyKey();

    setState(() {
      _submitting = true;
      _validationError = null;
    });
    try {
      await ref
          .read(purchaseRepositoryProvider)
          .receiveGoods(
            orderId: o.id,
            expectedVersion: o.version,
            items: inputs,
            idempotencyKey: _pendingIdempotencyKey,
          );
      _pendingIdempotencyKey = null;
      if (mounted) context.go('/purchase-orders/${o.id}');
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _validationError = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null || _order == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _error?.message ?? 'Order not found.',
          code: _error?.code,
          onRetry: _load,
        ),
      );
    }

    final o = _order!;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/purchase-orders/${o.id}'),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Purchase Order'),
              style: TextButton.styleFrom(
                foregroundColor: ScwmsColors.textSecondary,
                padding: EdgeInsets.zero,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Text(
                'Receive Goods — ${o.orderNumber}',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              StatusBadge.fromStatus(o.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Supplier: ${o.supplierName} · Destination Warehouse: ${o.warehouseName}',
            style: const TextStyle(
              fontSize: 13.5,
              color: ScwmsColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ScwmsColors.infoBg.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: ScwmsColors.primary.withValues(alpha: 0.25),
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
                    'Only accepted quantities increase usable physical stock. Damaged units are recorded separately and excluded from sellable stock.',
                    style: TextStyle(
                      fontSize: 13,
                      color: ScwmsColors.textPrimaryOf(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 14),
            ErrorStateBanner(message: _validationError!),
          ],
          const SizedBox(height: 20),
          SectionCard(
            title: 'Goods Inspection & Quantity Verification',
            badge: StatusBadge(
              label: 'Assigned Warehouse: ${o.warehouseName}',
              tone: BadgeTone.neutral,
            ),
            child: EnterpriseTableContainer(
              minWidth: 0,
              child: DataTable(
                headingRowHeight: 46,
                dataRowMinHeight: 62,
                dataRowMaxHeight: 68,
                horizontalMargin: 20,
                columnSpacing: 16,
                headingRowColor: WidgetStateProperty.all(
                  ScwmsColors.tableHeaderOf(context),
                ),
                columns: const [
                  DataColumn(label: Text('SKU')),
                  DataColumn(label: Text('PRODUCT NAME')),
                  DataColumn(label: Text('ORDERED QTY'), numeric: true),
                  DataColumn(label: Text('ACCEPTED QTY')),
                  DataColumn(label: Text('DAMAGED QTY')),
                  DataColumn(label: Text('INSPECTION NOTES')),
                ],
                rows: [
                  for (final r in _rows)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            r.line.productSku,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text(r.line.productName)),
                        DataCell(
                          Text(
                            ScwmsFormatters.quantity(r.line.orderedQty),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(
                          SizedBox(
                            width: 96,
                            child: TextField(
                              controller: r.acceptedCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ),
                        DataCell(
                          SizedBox(
                            width: 96,
                            child: TextField(
                              controller: r.damagedCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ),
                        DataCell(
                          SizedBox(
                            width: 240,
                            child: TextField(
                              controller: r.notesCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Inspection notes...',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: ScwmsColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ScwmsColors.borderOf(context)),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontSize: 13.5,
                      color: ScwmsColors.textSecondaryOf(context),
                    ),
                    children: [
                      const TextSpan(text: 'Total Ordered: '),
                      TextSpan(
                        text: ScwmsFormatters.quantity(_totalOrdered),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ScwmsColors.textPrimaryOf(context),
                        ),
                      ),
                      const TextSpan(
                        text: ' · Accepted (Will Add to Usable): ',
                      ),
                      TextSpan(
                        text: ScwmsFormatters.quantity(_totalAccepted),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ScwmsColors.textPrimaryOf(context),
                        ),
                      ),
                      const TextSpan(text: ' · Damaged (Excluded): '),
                      TextSpan(
                        text: ScwmsFormatters.quantity(_totalDamaged),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ScwmsColors.errorTextOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      onPressed:
                          _submitting
                              ? null
                              : () => context.go('/purchase-orders/${o.id}'),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _submitting ? null : _submit,
                      child: const Text('Confirm Actual Receipt'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
