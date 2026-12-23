import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../core/network/paginated_result.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../suppliers/data/supplier_repository.dart';
import '../../warehouses/data/warehouse_repository.dart';
import '../data/purchase_models.dart';
import '../data/purchase_repository.dart';

class _DraftLine {
  _DraftLine({this.productId, String qty = '1', String unitPrice = '0.00'})
    : qtyCtrl = TextEditingController(text: qty),
      priceCtrl = TextEditingController(text: unitPrice);

  String? productId;
  final TextEditingController qtyCtrl;
  final TextEditingController priceCtrl;

  void dispose() {
    qtyCtrl.dispose();
    priceCtrl.dispose();
  }
}

/// S08 — Create Purchase Order Screen (PO only).
class CreatePurchaseOrderScreen extends ConsumerStatefulWidget {
  const CreatePurchaseOrderScreen({super.key});

  @override
  ConsumerState<CreatePurchaseOrderScreen> createState() =>
      _CreatePurchaseOrderScreenState();
}

class _CreatePurchaseOrderScreenState
    extends ConsumerState<CreatePurchaseOrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dateCtrl = TextEditingController(
    text: DateTime.now().toUtc().toIso8601String().substring(0, 10),
  );
  final _notesCtrl = TextEditingController();

  List<SupplierItem> _suppliers = const [];
  List<WarehouseItem> _warehouses = const [];
  List<ProductItem> _products = const [];

  String? _supplierId;
  String? _warehouseId;
  final List<_DraftLine> _lines = [_DraftLine()];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLookups();
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    _notesCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  Future<void> _loadLookups() async {
    try {
      final results = await Future.wait([
        ref
            .read(supplierRepositoryProvider)
            .listSuppliers(status: 'ACTIVE', size: 100),
        ref
            .read(warehouseRepositoryProvider)
            .listWarehouses(status: 'ACTIVE', size: 100),
        ref
            .read(catalogRepositoryProvider)
            .listProducts(status: 'ACTIVE', size: 100),
      ]);
      if (!mounted) return;
      final sups = (results[0] as PaginatedResult<SupplierItem>).items;
      final whs = (results[1] as PaginatedResult<WarehouseItem>).items;
      final prods = (results[2] as PaginatedResult<ProductItem>).items;
      setState(() {
        _suppliers = sups;
        _warehouses = whs;
        _products = prods;
        _supplierId = sups.isNotEmpty ? sups.first.id : null;
        _warehouseId = whs.isNotEmpty ? whs.first.id : null;
        if (prods.isNotEmpty && _lines.first.productId == null) {
          _lines.first.productId = prods.first.id;
          _lines.first.priceCtrl.text = prods.first.salePrice;
        }
        _loading = false;
      });
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  double get _estimatedTotal {
    double sum = 0;
    for (final l in _lines) {
      final q = double.tryParse(l.qtyCtrl.text.trim()) ?? 0;
      final p = double.tryParse(l.priceCtrl.text.trim()) ?? 0;
      sum += q * p;
    }
    return sum;
  }

  Future<void> _submit({required bool submitForApproval}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_supplierId == null || _warehouseId == null) {
      setState(
        () => _error = 'Supplier and destination warehouse are required.',
      );
      return;
    }
    final inputs = <CreatePurchaseLineInput>[];
    final seenProducts = <String>{};
    for (final l in _lines) {
      if (l.productId == null) {
        setState(() => _error = 'Select a product for every line item.');
        return;
      }
      if (!seenProducts.add(l.productId!)) {
        setState(
          () =>
              _error = 'Duplicate products are not allowed on the same order.',
        );
        return;
      }
      inputs.add(
        CreatePurchaseLineInput(
          productId: l.productId!,
          quantity: l.qtyCtrl.text.trim(),
          unitPrice: l.priceCtrl.text.trim(),
        ),
      );
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final repo = ref.read(purchaseRepositoryProvider);
      var created = await repo.createOrder(
        supplierId: _supplierId!,
        warehouseId: _warehouseId!,
        orderDate: _dateCtrl.text.trim(),
        items: inputs,
        notes: _notesCtrl.text,
      );
      if (submitForApproval) {
        created = await repo.submitOrder(created.id, created.version);
      }
      if (mounted) context.go('/purchase-orders/${created.id}');
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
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
                  foregroundColor: ScwmsColors.textSecondary,
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Create Purchase Order',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: ScwmsColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Draft a supplier purchase order in USD. Totals are authoritatively calculated by the server.',
              style: TextStyle(fontSize: 14, color: ScwmsColors.textSecondary),
            ),
            const SizedBox(height: 20),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: ScwmsColors.errorBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: ScwmsColors.errorFg,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: ScwmsColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ScwmsColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Order Header',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 14,
                    children: [
                      SizedBox(
                        width: 280,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Supplier *',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _supplierId,
                              items: [
                                for (final s in _suppliers)
                                  DropdownMenuItem(
                                    value: s.id,
                                    child: Text(
                                      s.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _supplierId = v),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 260,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Destination Warehouse *',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _warehouseId,
                              items: [
                                for (final w in _warehouses)
                                  DropdownMenuItem(
                                    value: w.id,
                                    child: Text(
                                      w.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged:
                                  (v) => setState(() => _warehouseId = v),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Order Date *',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _dateCtrl,
                              decoration: const InputDecoration(
                                hintText: 'YYYY-MM-DD',
                              ),
                              validator:
                                  (v) =>
                                      (v == null || v.trim().length != 10)
                                          ? 'YYYY-MM-DD'
                                          : null,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Currency',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              initialValue: 'USD',
                              readOnly: true,
                              decoration: const InputDecoration(
                                fillColor: ScwmsColors.background,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Notes',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Optional procurement instructions...',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: ScwmsColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ScwmsColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Order Line Items',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            final used = _lines.map((l) => l.productId).toSet();
                            final nextProduct = _products.firstWhere(
                              (p) => !used.contains(p.id),
                              orElse: () => _products.first,
                            );
                            _lines.add(
                              _DraftLine(
                                productId:
                                    _products.isNotEmpty
                                        ? nextProduct.id
                                        : null,
                                unitPrice:
                                    _products.isNotEmpty
                                        ? nextProduct.salePrice
                                        : '0.00',
                              ),
                            );
                          });
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Line'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  for (int i = 0; i < _lines.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _lines[i].productId,
                            items: [
                              for (final p in _products)
                                DropdownMenuItem(
                                  value: p.id,
                                  child: Text(
                                    '${p.sku} — ${p.name}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              setState(() {
                                _lines[i].productId = v;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _lines[i].qtyCtrl,
                            decoration: const InputDecoration(labelText: 'Qty'),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final d = double.tryParse((v ?? '').trim());
                              if (d == null || d <= 0) return '> 0';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _lines[i].priceCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Unit Price (USD)',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final d = double.tryParse((v ?? '').trim());
                              if (d == null || d < 0) return '>= 0';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed:
                              _lines.length > 1
                                  ? () {
                                    setState(() {
                                      _lines.removeAt(i).dispose();
                                    });
                                  }
                                  : null,
                          icon: const Icon(Icons.delete_outline, size: 20),
                          color: ScwmsColors.error,
                          tooltip: 'Remove line',
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Estimated Total (USD): ${ScwmsFormatters.currency(_estimatedTotal)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Row(
                        children: [
                          OutlinedButton(
                            onPressed:
                                _submitting
                                    ? null
                                    : () => _submit(submitForApproval: false),
                            child: const Text('Save Draft'),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            onPressed:
                                _submitting
                                    ? null
                                    : () => _submit(submitForApproval: true),
                            child: const Text('Save & Submit for Approval'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
