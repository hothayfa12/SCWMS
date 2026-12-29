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
import '../data/purchase_models.dart';
import '../data/purchase_repository.dart';

/// S09 — Purchase Order Details Screen + S09-Dialog (Reject) + Confirm/Payment/Cancel dialogs.
class PurchaseOrderDetailsScreen extends ConsumerStatefulWidget {
  const PurchaseOrderDetailsScreen({super.key, required this.orderId});

  final String orderId;

  @override
  ConsumerState<PurchaseOrderDetailsScreen> createState() =>
      _PurchaseOrderDetailsScreenState();
}

class _PurchaseOrderDetailsScreenState
    extends ConsumerState<PurchaseOrderDetailsScreen> {
  int _tab = 0; // 0=Overview, 1=Items, 2=Receiving, 3=Payment, 4=Correspondence
  bool _loading = true;
  bool _busy = false;
  ApiFailure? _error;
  ApiFailure? _actionError;
  PurchaseOrderDetail? _order;
  List<PurchaseReceiptSummary> _receipts = const [];
  List<PurchaseCorrespondenceItem> _correspondence = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _actionError = null;
    });
    try {
      final repo = ref.read(purchaseRepositoryProvider);
      final role = ref.read(authControllerProvider).user?.role;
      final canViewCorrespondence =
          role == UserRole.admin || role == UserRole.po;
      final order = await repo.getOrder(widget.orderId);
      final receipts = await repo.listReceipts(widget.orderId);
      final corr =
          canViewCorrespondence
              ? await repo.listCorrespondence(widget.orderId)
              : const <PurchaseCorrespondenceItem>[];
      if (!mounted) return;
      setState(() {
        _order = order;
        _receipts = receipts;
        _correspondence = corr;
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

  Future<void> _runAction(Future<PurchaseOrderDetail> Function() fn) async {
    setState(() => _busy = true);
    try {
      final updated = await fn();
      final repo = ref.read(purchaseRepositoryProvider);
      final role = ref.read(authControllerProvider).user?.role;
      final canViewCorrespondence =
          role == UserRole.admin || role == UserRole.po;
      List<PurchaseReceiptSummary> receipts = _receipts;
      List<PurchaseCorrespondenceItem> corr = _correspondence;
      try {
        receipts = await repo.listReceipts(widget.orderId);
        if (canViewCorrespondence) {
          corr = await repo.listCorrespondence(widget.orderId);
        }
      } on ApiFailure {
        // Keep previously loaded tabs if auxiliary refresh transiently fails;
        // primary order transition already succeeded on the backend.
      }
      if (mounted) {
        setState(() {
          _order = updated;
          _receipts = receipts;
          _correspondence = corr;
          _actionError = null;
          _busy = false;
        });
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _actionError = e;
          _busy = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.statusCode == 409
                  ? 'Conflict (${e.code}): ${e.message}'
                  : e.message,
            ),
            action:
                e.statusCode == 409
                    ? SnackBarAction(label: 'Reload', onPressed: _load)
                    : null,
          ),
        );
      }
    }
  }

  Future<void> _openRejectDialog(PurchaseOrderDetail o) async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: ScwmsColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ScwmsColors.borderOf(context)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Reject Purchase Order — ${o.orderNumber}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Provide a clear rejection reason. The procurement officer can revise and resubmit.',
                      style: TextStyle(
                        fontSize: 13,
                        color: ScwmsColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: ctrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Rejection Reason *',
                        hintText: 'Enter reason for rejecting this order...',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ScwmsColors.error,
                          ),
                          onPressed: () {
                            if (ctrl.text.trim().isEmpty) return;
                            Navigator.of(ctx).pop(ctrl.text.trim());
                          },
                          child: const Text('Confirm Rejection'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
    ctrl.dispose();
    if (reason != null && reason.isNotEmpty) {
      await _runAction(
        () => ref
            .read(purchaseRepositoryProvider)
            .rejectOrder(o.id, o.version, reason),
      );
    }
  }

  Future<void> _openCancelDialog(PurchaseOrderDetail o) async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: ScwmsColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ScwmsColors.borderOf(context)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Cancel Purchase Order — ${o.orderNumber}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Provide a cancellation reason. This terminates open incoming stock without changing physical inventory.',
                      style: TextStyle(
                        fontSize: 13,
                        color: ScwmsColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: ctrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Cancellation Reason *',
                        hintText: 'Enter reason for cancelling this order...',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Keep Order'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ScwmsColors.error,
                          ),
                          onPressed: () {
                            if (ctrl.text.trim().isEmpty) return;
                            Navigator.of(ctx).pop(ctrl.text.trim());
                          },
                          child: const Text('Confirm Cancel'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
    ctrl.dispose();
    if (reason != null && reason.isNotEmpty) {
      await _runAction(
        () => ref
            .read(purchaseRepositoryProvider)
            .cancelOrder(o.id, o.version, reason),
      );
    }
  }

  Future<void> _openConfirmSupplierDialog(PurchaseOrderDetail o) async {
    final etaCtrl = TextEditingController(
      text: DateTime.now()
          .toUtc()
          .add(const Duration(days: 5))
          .toIso8601String()
          .substring(0, 10),
    );
    final refCtrl = TextEditingController();
    final res = await showDialog<(String, String)>(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: ScwmsColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ScwmsColors.borderOf(context)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Record Supplier Confirmation',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: etaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Expected Arrival Date (YYYY-MM-DD) *',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: refCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Supplier Reference (Optional)',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed:
                              () => Navigator.of(
                                ctx,
                              ).pop((etaCtrl.text.trim(), refCtrl.text.trim())),
                          child: const Text('Confirm Supplier'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
    etaCtrl.dispose();
    refCtrl.dispose();
    if (res != null && res.$1.isNotEmpty) {
      await _runAction(
        () => ref
            .read(purchaseRepositoryProvider)
            .confirmSupplier(
              id: o.id,
              expectedVersion: o.version,
              expectedArrival: res.$1,
              supplierReference: res.$2,
            ),
      );
    }
  }

  Future<void> _openPaymentDialog(PurchaseOrderDetail o) async {
    String selected = o.paymentStatus ?? 'UNPAID';
    final status = await showDialog<String>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setSt) => Dialog(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: ScwmsColors.surfaceOf(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ScwmsColors.borderOf(context),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Update Payment Status',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: selected,
                            items: const [
                              DropdownMenuItem(
                                value: 'UNPAID',
                                child: Text('Unpaid'),
                              ),
                              DropdownMenuItem(
                                value: 'PARTIAL',
                                child: Text('Partial'),
                              ),
                              DropdownMenuItem(
                                value: 'PAID',
                                child: Text('Paid'),
                              ),
                            ],
                            onChanged:
                                (v) => setSt(() => selected = v ?? 'UNPAID'),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              OutlinedButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                child: const Text('Cancel'),
                              ),
                              const SizedBox(width: 10),
                              ElevatedButton(
                                onPressed:
                                    () => Navigator.of(ctx).pop(selected),
                                child: const Text('Save Status'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
    );
    if (status != null) {
      await _runAction(
        () => ref
            .read(purchaseRepositoryProvider)
            .updatePayment(
              id: o.id,
              expectedVersion: o.version,
              paymentStatus: status,
            ),
      );
    }
  }

  int _stepIndex(String status) {
    return switch (status) {
      'DRAFT' || 'REJECTED' => 0,
      'PENDING_APPROVAL' => 1,
      'AWAITING_CONFIRMATION' => 2,
      'CONFIRMED' || 'IN_TRANSIT' || 'PARTIALLY_RECEIVED' => 3,
      'RECEIVED' => 4,
      _ => 0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final showFinancials = user?.role != UserRole.wo;

    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null || _order == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _error?.message ?? 'Purchase order not found.',
          code: _error?.code,
          onRetry: _load,
        ),
      );
    }

    final o = _order!;
    final step = _stepIndex(o.status);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/purchase-orders'),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Purchase Orders'),
              style: TextButton.styleFrom(
                foregroundColor: ScwmsColors.primary,
                padding: EdgeInsets.zero,
              ),
            ),
          ),
          const SizedBox(height: 4),
          if (_actionError != null) ...[
            ErrorStateBanner(
              message: _actionError!.message,
              code: _actionError!.code,
              onRetry: _load,
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      Text(
                        o.orderNumber,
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
                    'Created by ${o.createdByName} · ${ScwmsFormatters.dateOnly(o.orderDate)}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: ScwmsColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (o.can('EDIT'))
                    OutlinedButton.icon(
                      onPressed:
                          _busy
                              ? null
                              : () =>
                                  context.go('/purchase-orders/${o.id}/edit'),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit Order'),
                    ),
                  if (o.can('SUBMIT'))
                    ElevatedButton(
                      onPressed:
                          _busy
                              ? null
                              : () => _runAction(
                                () => ref
                                    .read(purchaseRepositoryProvider)
                                    .submitOrder(o.id, o.version),
                              ),
                      child: const Text('Submit for Approval'),
                    ),
                  if (o.can('REVISE'))
                    ElevatedButton(
                      onPressed:
                          _busy
                              ? null
                              : () => _runAction(
                                () => ref
                                    .read(purchaseRepositoryProvider)
                                    .reviseOrder(o.id, o.version),
                              ),
                      child: const Text('Revise Draft'),
                    ),
                  if (o.can('REJECT'))
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ScwmsColors.error,
                        side: const BorderSide(color: ScwmsColors.error),
                      ),
                      onPressed: _busy ? null : () => _openRejectDialog(o),
                      child: const Text('Reject'),
                    ),
                  if (o.can('APPROVE'))
                    ElevatedButton(
                      onPressed:
                          _busy
                              ? null
                              : () => _runAction(
                                () => ref
                                    .read(purchaseRepositoryProvider)
                                    .approveOrder(o.id, o.version),
                              ),
                      child: const Text('Approve Order'),
                    ),
                  if (o.can('CONFIRM_SUPPLIER'))
                    ElevatedButton(
                      onPressed:
                          _busy ? null : () => _openConfirmSupplierDialog(o),
                      child: const Text('Confirm Supplier & ETA'),
                    ),
                  if (o.can('MARK_IN_TRANSIT'))
                    ElevatedButton(
                      onPressed:
                          _busy
                              ? null
                              : () => _runAction(
                                () => ref
                                    .read(purchaseRepositoryProvider)
                                    .markInTransit(o.id, o.version),
                              ),
                      child: const Text('Mark In Transit'),
                    ),
                  if (o.can('RECEIVE'))
                    ElevatedButton(
                      onPressed:
                          () => context.go('/purchase-orders/${o.id}/receive'),
                      child: const Text('Receive Goods'),
                    ),
                  if (o.can('UPDATE_PAYMENT'))
                    OutlinedButton(
                      onPressed: _busy ? null : () => _openPaymentDialog(o),
                      child: const Text('Update Payment'),
                    ),
                  if (o.can('CANCEL'))
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ScwmsColors.error,
                        side: BorderSide(color: ScwmsColors.error),
                      ),
                      onPressed: _busy ? null : () => _openCancelDialog(o),
                      child: const Text('Cancel Order'),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ScwmsColors.borderOf(context)),
              ),
            ),
            child: Row(
              children: [
                _Tab('Overview', _tab == 0, () => setState(() => _tab = 0)),
                const SizedBox(width: 24),
                _Tab('Items', _tab == 1, () => setState(() => _tab = 1)),
                const SizedBox(width: 24),
                _Tab('Receiving', _tab == 2, () => setState(() => _tab = 2)),
                if (showFinancials) ...[
                  const SizedBox(width: 24),
                  _Tab('Payment', _tab == 3, () => setState(() => _tab = 3)),
                  const SizedBox(width: 24),
                  _Tab(
                    'Email Log (${_correspondence.length})',
                    _tab == 4,
                    () => setState(() => _tab = 4),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          // 5-step PO lifecycle stepper
          _LifecycleStepper(activeIndex: step),
          const SizedBox(height: 20),
          if (_tab == 0) ...[
            LayoutBuilder(
              builder: (context, c) {
                final left = _buildSummaryCard(o, showFinancials);
                final right = _buildConfirmationPaymentCard(o, showFinancials);
                if (c.maxWidth < 920) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [left, const SizedBox(height: 20), right],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: left),
                    const SizedBox(width: 20),
                    Expanded(flex: 4, child: right),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            _buildItemsCard(o, showFinancials),
          ] else if (_tab == 1)
            _buildItemsCard(o, showFinancials)
          else if (_tab == 2)
            _buildReceiptsCard()
          else if (_tab == 3)
            _buildConfirmationPaymentCard(o, showFinancials)
          else
            _buildCorrespondenceCard(),
        ],
      ),
    );
  }

  Widget _buildCorrespondenceCard() {
    return SectionCard(
      title: 'Supplier Email Correspondence (Gmail Queue)',
      footerNote:
          'Automated outbound purchase order emails dispatched by the backend Gmail queue after ADMIN approval.',
      child:
          _correspondence.isEmpty
              ? const EmptyStateBox(
                message:
                    'No email dispatch records yet. Outbound supplier emails are queued automatically upon ADMIN approval.',
              )
              : EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  horizontalMargin: 12,
                  columnSpacing: 14,
                  columns: const [
                    DataColumn(label: Text('Recipient')),
                    DataColumn(label: Text('Subject')),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Created')),
                    DataColumn(label: Text('Sent At')),
                  ],
                  rows: [
                    for (final c in _correspondence)
                      DataRow(
                        cells: [
                          DataCell(Text(c.recipient)),
                          DataCell(
                            Text(
                              c.subject,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          DataCell(StatusBadge.fromStatus(c.status)),
                          DataCell(Text(ScwmsFormatters.dateTime(c.createdAt))),
                          DataCell(
                            Text(
                              c.sentAt == null
                                  ? '—'
                                  : ScwmsFormatters.dateTime(c.sentAt!),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }

  String _formatRate(String raw) {
    final v = double.tryParse(raw.trim());
    if (v == null) return raw;
    if ((v - 1.0).abs() < 1e-9) return '1';
    var s = v.toStringAsFixed(6);
    while (s.contains('.') && s.endsWith('0') && s.split('.')[1].length > 4) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  String? _exchangeRateSummary(PurchaseOrderDetail o) {
    final seen = <String>{};
    final parts = <String>[];
    for (final item in o.items) {
      if (!item.hasExchangeRateInfo) continue;
      final currency = item.offerCurrency!.toUpperCase();
      final rate = _formatRate(item.exchangeRate!);
      final source = item.exchangeRateSource ?? 'Frankfurter';
      final key = '$currency:$rate:$source';
      if (seen.add(key)) {
        parts.add('1 $currency = $rate USD ($source)');
      }
    }
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  Widget _buildSummaryCard(PurchaseOrderDetail o, bool showFinancials) {
    final fxSummary = showFinancials ? _exchangeRateSummary(o) : null;
    return Container(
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
            'Order Summary',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 24,
            runSpacing: 16,
            children: [
              _Kv('Supplier', o.supplierName),
              _Kv('Destination Warehouse', o.warehouseName),
              _Kv('Created By', o.createdByName),
              _Kv('Order Date', ScwmsFormatters.dateOnly(o.orderDate)),
              if (showFinancials)
                _Kv(
                  'Total Amount',
                  o.total == null ? '—' : ScwmsFormatters.currency(o.total),
                ),
              if (fxSummary != null) _Kv('Exchange Rate', fxSummary),
              _Kv(
                'Notes',
                (o.notes == null || o.notes!.isEmpty) ? '—' : o.notes!,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationPaymentCard(
    PurchaseOrderDetail o,
    bool showFinancials,
  ) {
    return Container(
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
            'Supplier Confirmation & Payment',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          const Text(
            'Confirmation Status',
            style: TextStyle(fontSize: 12, color: ScwmsColors.textSecondary),
          ),
          const SizedBox(height: 4),
          StatusBadge.fromStatus(o.status),
          const SizedBox(height: 14),
          const Text(
            'Expected Arrival (ETA)',
            style: TextStyle(fontSize: 12, color: ScwmsColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            o.expectedArrival == null
                ? 'Not set yet'
                : ScwmsFormatters.dateOnly(o.expectedArrival),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          const Text(
            'ETA expiry triggers alerts only; not proof of arrival',
            style: TextStyle(fontSize: 11.5, color: ScwmsColors.textSecondary),
          ),
          if (showFinancials) ...[
            const SizedBox(height: 14),
            const Text(
              'Administrative Payment Status',
              style: TextStyle(fontSize: 12, color: ScwmsColors.textSecondary),
            ),
            const SizedBox(height: 4),
            StatusBadge.fromStatus(o.paymentStatus ?? 'UNPAID'),
            const SizedBox(height: 2),
            const Text(
              'Administrative record only — no payment gateway',
              style: TextStyle(
                fontSize: 11.5,
                color: ScwmsColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsCard(PurchaseOrderDetail o, bool showFinancials) {
    final hasFx =
        showFinancials && o.items.any((item) => item.hasExchangeRateInfo);
    return SectionCard(
      title: 'Order Line Items',
      child:
          o.items.isEmpty
              ? const EmptyStateBox(message: 'No items on this purchase order.')
              : EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowHeight: 44,
                  dataRowMinHeight: 50,
                  dataRowMaxHeight: hasFx ? 64 : 56,
                  horizontalMargin: 16,
                  columnSpacing: 12,
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  columns: [
                    const DataColumn(label: Text('SKU')),
                    const DataColumn(label: Text('Product Name')),
                    const DataColumn(label: Text('Ordered Qty'), numeric: true),
                    const DataColumn(label: Text('Accepted'), numeric: true),
                    const DataColumn(label: Text('Damaged'), numeric: true),
                    const DataColumn(label: Text('Remaining'), numeric: true),
                    if (hasFx)
                      const DataColumn(label: Text('Offer & FX Rate')),
                    if (showFinancials) ...[
                      const DataColumn(
                        label: Text('Unit Price (USD)'),
                        numeric: true,
                      ),
                      const DataColumn(
                        label: Text('Line Total (USD)'),
                        numeric: true,
                      ),
                    ],
                  ],
                  rows: [
                    for (final i in o.items)
                      DataRow(
                        cells: [
                          DataCell(Text(i.productSku)),
                          DataCell(
                            Text(
                              i.productName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(ScwmsFormatters.quantity(i.orderedQty)),
                          ),
                          DataCell(
                            Text(ScwmsFormatters.quantity(i.acceptedQty)),
                          ),
                          DataCell(
                            Text(ScwmsFormatters.quantity(i.damagedQty)),
                          ),
                          DataCell(
                            Text(
                              ScwmsFormatters.quantity(i.remainingQty),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (hasFx)
                            DataCell(
                              i.hasExchangeRateInfo
                                  ? Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${i.offerUnitPrice ?? '—'} ${i.offerCurrency}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      Text(
                                        '× ${_formatRate(i.exchangeRate!)} (${i.exchangeRateSource ?? 'FX'})',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: ScwmsColors.textSecondaryOf(
                                            context,
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                  : const Text('—'),
                            ),
                          if (showFinancials) ...[
                            DataCell(
                              Text(
                                i.unitPrice == null
                                    ? '—'
                                    : ScwmsFormatters.currency(i.unitPrice),
                              ),
                            ),
                            DataCell(
                              Text(
                                i.lineTotal == null
                                    ? '—'
                                    : ScwmsFormatters.currency(i.lineTotal),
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
    );
  }

  Widget _buildReceiptsCard() {
    return SectionCard(
      title: 'Goods Receipts (${_receipts.length})',
      child:
          _receipts.isEmpty
              ? const EmptyStateBox(message: 'No goods receipts recorded yet.')
              : EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowHeight: 44,
                  dataRowMinHeight: 50,
                  dataRowMaxHeight: 56,
                  horizontalMargin: 16,
                  columnSpacing: 12,
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  columns: const [
                    DataColumn(label: Text('Received At')),
                    DataColumn(label: Text('Received By')),
                    DataColumn(label: Text('Accepted Total'), numeric: true),
                    DataColumn(label: Text('Damaged Total'), numeric: true),
                  ],
                  rows: [
                    for (final r in _receipts)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(ScwmsFormatters.dateTime(r.receivedAt)),
                          ),
                          DataCell(Text(r.receivedByName)),
                          DataCell(
                            Text(ScwmsFormatters.quantity(r.acceptedTotal)),
                          ),
                          DataCell(
                            Text(ScwmsFormatters.quantity(r.damagedTotal)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }
}

class _LifecycleStepper extends StatelessWidget {
  const _LifecycleStepper({required this.activeIndex});

  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    const labels = [
      '1. Draft',
      '2. Pending Approval',
      '3. Awaiting Confirmation',
      '4. Confirmed / In Transit',
      '5. Received',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: ScwmsColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScwmsColors.borderOf(context)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        spacing: 16,
        runSpacing: 12,
        children: [
          for (int i = 0; i < labels.length; i++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor:
                      i < activeIndex
                          ? ScwmsColors.primaryTint
                          : (i == activeIndex
                              ? ScwmsColors.primary
                              : ScwmsColors.neutralBg),
                  child:
                      i < activeIndex
                          ? const Icon(
                            Icons.check,
                            size: 14,
                            color: ScwmsColors.primaryDark,
                          )
                          : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  i == activeIndex
                                      ? Colors.white
                                      : ScwmsColors.textSecondary,
                            ),
                          ),
                ),
                const SizedBox(width: 8),
                Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight:
                        i == activeIndex ? FontWeight.w600 : FontWeight.w500,
                    color:
                        i == activeIndex
                            ? ScwmsColors.primary
                            : ScwmsColors.textSecondary,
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

class _Tab extends StatelessWidget {
  const _Tab(this.label, this.selected, this.onTap);

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? ScwmsColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? ScwmsColors.primary : ScwmsColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
