import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../core/network/paginated_result.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../suppliers/data/supplier_repository.dart';
import '../../warehouses/data/warehouse_repository.dart';
import '../data/purchase_models.dart';
import '../data/purchase_repository.dart';

class _DraftLine {
  _DraftLine({
    this.productId,
    String qty = '1',
    String unitPrice = '0.00',
    this.offerCurrency,
    this.offerUnitPrice,
    this.appliedRate,
    this.appliedRateSource,
  }) : qtyCtrl = TextEditingController(text: qty),
       priceCtrl = TextEditingController(text: unitPrice);

  String? productId;
  String? supplierProductId;
  String? offerCurrency;
  String? offerUnitPrice;
  String? appliedRate;
  String? appliedRateSource;
  final TextEditingController qtyCtrl;
  final TextEditingController priceCtrl;

  void clearOfferLink() {
    supplierProductId = null;
  }

  void dispose() {
    qtyCtrl.dispose();
    priceCtrl.dispose();
  }
}

/// S08 — Create / Edit Purchase Order Screen (PO only).
/// When [orderId] is non-null, prefills the existing order and submits
/// `PATCH /api/v1/purchase-orders/{id}` with `expectedVersion`.
class CreatePurchaseOrderScreen extends ConsumerStatefulWidget {
  const CreatePurchaseOrderScreen({super.key, this.orderId});

  final String? orderId;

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
  List<ProductSupplierOffer> _supplierOffers = const [];
  final Map<String, ExchangeRateQuote> _fxQuotes = {};

  PurchaseOrderDetail? _existingOrder;
  String? _supplierId;
  String? _warehouseId;
  String _previewCurrency = 'EUR';
  bool _fxLoading = false;
  String? _fxError;
  int _fxFetchSeq = 0;

  final List<_DraftLine> _lines = [_DraftLine()];
  bool _loading = true;
  bool _submitting = false;
  ApiFailure? _loadError;
  ApiFailure? _submitFailure;
  String? _error;

  bool get _isEditMode => widget.orderId != null && widget.orderId!.isNotEmpty;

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

  List<String> get _availablePreviewCurrencies {
    final set = <String>{'EUR', 'ILS', 'GBP', 'USD'};
    for (final offer in _supplierOffers) {
      final c = offer.currency.trim().toUpperCase();
      if (c.isNotEmpty) set.add(c);
    }
    return set.toList();
  }

  ProductSupplierOffer? _offerForProduct(String? productId) {
    if (productId == null || productId.isEmpty) return null;
    for (final offer in _supplierOffers) {
      if (offer.productId == productId) return offer;
    }
    return null;
  }

  Future<void> _loadSupplierOffersAndRates(
    String? supplierId, {
    required bool applyToLines,
  }) async {
    final seq = ++_fxFetchSeq;
    if (supplierId == null || supplierId.isEmpty) {
      if (mounted) {
        setState(() {
          _supplierOffers = const [];
          _fxLoading = false;
          _fxError = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _fxLoading = true;
        _fxError = null;
      });
    }

    List<ProductSupplierOffer> offers = const [];
    try {
      offers = await ref
          .read(supplierRepositoryProvider)
          .listSupplierOffers(supplierId);
    } on ApiFailure {
      offers = const [];
    }
    if (!mounted || seq != _fxFetchSeq) return;

    // Pick primary preview currency from supplier offers (prefer non-USD if present).
    final offerCurrencies = <String>{};
    for (final o in offers) {
      final c = o.currency.trim().toUpperCase();
      if (c.isNotEmpty) offerCurrencies.add(c);
    }
    String nextPreview = _previewCurrency;
    if (offerCurrencies.isNotEmpty) {
      nextPreview = offerCurrencies.firstWhere(
        (c) => c != 'USD',
        orElse: () => offerCurrencies.first,
      );
    }

    final currenciesToFetch = <String>{...offerCurrencies, nextPreview};
    final purchaseRepo = ref.read(purchaseRepositoryProvider);
    String? fxError;

    for (final currency in currenciesToFetch) {
      try {
        final quote = await purchaseRepo.getExchangeRate(
          base: currency,
          quote: 'USD',
        );
        if (!mounted || seq != _fxFetchSeq) return;
        _fxQuotes[currency] = quote;
      } on ApiFailure catch (e) {
        if (!mounted || seq != _fxFetchSeq) return;
        fxError ??= e.message;
      }
    }

    if (!mounted || seq != _fxFetchSeq) return;
    setState(() {
      _supplierOffers = offers;
      _previewCurrency = nextPreview;
      _fxLoading = false;
      _fxError = fxError;
      if (applyToLines) {
        for (final line in _lines) {
          _applyOfferToLine(line, preserveManualIfNoOffer: false);
        }
      }
    });
  }

  Future<void> _fetchSinglePreviewRate(
    String currency, {
    bool forceRefresh = false,
  }) async {
    final code = currency.trim().toUpperCase();
    final seq = ++_fxFetchSeq;
    setState(() {
      _previewCurrency = code;
      _fxLoading = true;
      _fxError = null;
    });
    if (!forceRefresh && _fxQuotes.containsKey(code)) {
      setState(() => _fxLoading = false);
      return;
    }
    try {
      final quote = await ref
          .read(purchaseRepositoryProvider)
          .getExchangeRate(base: code, quote: 'USD');
      if (!mounted || seq != _fxFetchSeq) return;
      setState(() {
        _fxQuotes[code] = quote;
        _fxLoading = false;
        _fxError = null;
        // Recompute any offer-linked line using this currency.
        for (final line in _lines) {
          if (line.supplierProductId != null &&
              line.offerCurrency?.toUpperCase() == code) {
            _applyOfferToLine(line, preserveManualIfNoOffer: true);
          }
        }
      });
    } on ApiFailure catch (e) {
      if (!mounted || seq != _fxFetchSeq) return;
      setState(() {
        _fxLoading = false;
        _fxError = e.message;
      });
    }
  }

  void _applyOfferToLine(
    _DraftLine line, {
    required bool preserveManualIfNoOffer,
  }) {
    final offer = _offerForProduct(line.productId);
    if (offer == null) {
      line.supplierProductId = null;
      line.offerCurrency = null;
      line.offerUnitPrice = null;
      line.appliedRate = null;
      line.appliedRateSource = null;
      if (!preserveManualIfNoOffer && line.productId != null) {
        final prod = _products.where((p) => p.id == line.productId).firstOrNull;
        if (prod != null) {
          line.priceCtrl.text = prod.salePrice;
        }
      }
      return;
    }

    final currency = offer.currency.trim().toUpperCase();
    final quote = _fxQuotes[currency];
    line.offerCurrency = currency;
    line.offerUnitPrice = offer.unitPrice;
    if (quote != null && quote.rateValue > 0) {
      final offerPrice = double.tryParse(offer.unitPrice) ?? 0;
      final usdPrice = offerPrice * quote.rateValue;
      line.supplierProductId = offer.id;
      line.appliedRate = quote.rate;
      line.appliedRateSource = quote.source;
      line.priceCtrl.text = usdPrice.toStringAsFixed(4);
    } else if (currency == 'USD') {
      line.supplierProductId = offer.id;
      line.appliedRate = '1';
      line.appliedRateSource = 'IDENTITY';
      line.priceCtrl.text = offer.unitPrice;
    } else {
      // FX unavailable: do not block user; allow manual USD pricing.
      line.supplierProductId = null;
      line.appliedRate = null;
      line.appliedRateSource = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadData();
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

  void _replaceLines(List<_DraftLine> next) {
    for (final l in _lines) {
      l.dispose();
    }
    _lines
      ..clear()
      ..addAll(next);
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _submitFailure = null;
      _error = null;
    });
    try {
      final futures = <Future<dynamic>>[
        ref
            .read(supplierRepositoryProvider)
            .listSuppliers(status: 'ACTIVE', size: 100),
        ref
            .read(warehouseRepositoryProvider)
            .listWarehouses(status: 'ACTIVE', size: 100),
        ref
            .read(catalogRepositoryProvider)
            .listProducts(status: 'ACTIVE', size: 100),
      ];
      if (_isEditMode) {
        futures.add(
          ref.read(purchaseRepositoryProvider).getOrder(widget.orderId!),
        );
      }
      final results = await Future.wait(futures);
      if (!mounted) return;

      final sups = List<SupplierItem>.from(
        (results[0] as PaginatedResult<SupplierItem>).items,
      );
      final whs = List<WarehouseItem>.from(
        (results[1] as PaginatedResult<WarehouseItem>).items,
      );
      final prods = List<ProductItem>.from(
        (results[2] as PaginatedResult<ProductItem>).items,
      );
      final existing = _isEditMode ? results[3] as PurchaseOrderDetail : null;

      if (existing != null) {
        // Ensure referenced supplier, warehouse, and products exist in dropdown lists.
        if (existing.supplierId.isNotEmpty &&
            !sups.any((s) => s.id == existing.supplierId)) {
          sups.insert(
            0,
            SupplierItem(
              id: existing.supplierId,
              name: existing.supplierName,
              contactPerson: '',
              email: '',
              phone: '',
              address: '',
              status: 'ACTIVE',
              version: 0,
            ),
          );
        }
        if (existing.warehouseId.isNotEmpty &&
            !whs.any((w) => w.id == existing.warehouseId)) {
          whs.insert(
            0,
            WarehouseItem(
              id: existing.warehouseId,
              code: '',
              name: existing.warehouseName,
              address: '',
              status: 'ACTIVE',
              version: 0,
            ),
          );
        }
        for (final item in existing.items) {
          if (item.productId.isNotEmpty &&
              !prods.any((p) => p.id == item.productId)) {
            prods.insert(
              0,
              ProductItem(
                id: item.productId,
                sku: item.productSku,
                name: item.productName,
                categoryId: '',
                categoryName: '',
                unitId: '',
                unitName: '',
                salePrice: item.unitPrice ?? '0.00',
                currency: 'USD',
                lowStockThreshold: '0',
                status: 'ACTIVE',
                version: 0,
              ),
            );
          }
        }
      }

      setState(() {
        _suppliers = sups;
        _warehouses = whs;
        _products = prods;
        _existingOrder = existing;

        if (existing != null) {
          _supplierId =
              existing.supplierId.isNotEmpty ? existing.supplierId : null;
          _warehouseId =
              existing.warehouseId.isNotEmpty ? existing.warehouseId : null;
          _dateCtrl.text =
              existing.orderDate.length >= 10
                  ? existing.orderDate.substring(0, 10)
                  : existing.orderDate;
          _notesCtrl.text = existing.notes ?? '';
          if (existing.items.isNotEmpty) {
            _replaceLines([
              for (final item in existing.items)
                _DraftLine(
                  productId: item.productId,
                  qty: item.orderedQty,
                  unitPrice: item.unitPrice ?? '0.00',
                  offerCurrency: item.offerCurrency,
                  offerUnitPrice: item.offerUnitPrice,
                  appliedRate: item.exchangeRate,
                  appliedRateSource: item.exchangeRateSource,
                ),
            ]);
          } else {
            _replaceLines([
              _DraftLine(
                productId: prods.isNotEmpty ? prods.first.id : null,
                unitPrice: prods.isNotEmpty ? prods.first.salePrice : '0.00',
              ),
            ]);
          }
        } else {
          _supplierId = sups.isNotEmpty ? sups.first.id : null;
          _warehouseId = whs.isNotEmpty ? whs.first.id : null;
          if (prods.isNotEmpty && _lines.first.productId == null) {
            _lines.first.productId = prods.first.id;
            _lines.first.priceCtrl.text = prods.first.salePrice;
          }
        }
        _loading = false;
      });
      await _loadSupplierOffersAndRates(
        _supplierId,
        applyToLines: !_isEditMode,
      );
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e;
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

  bool _isValidIsoDate(String raw) {
    final trimmed = raw.trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) return false;
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return false;
    final formatted =
        '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
    return formatted == trimmed;
  }

  Future<void> _submit({required bool submitForApproval}) async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;
    if (_supplierId == null || _warehouseId == null) {
      setState(
        () => _error = 'Supplier and destination warehouse are required.',
      );
      return;
    }
    if (_lines.isEmpty) {
      setState(() => _error = 'At least one order line item is required.');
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
          supplierProductId: l.supplierProductId,
        ),
      );
    }

    setState(() {
      _submitting = true;
      _submitFailure = null;
      _error = null;
    });

    try {
      final repo = ref.read(purchaseRepositoryProvider);
      final wasApproved =
          _isEditMode &&
          _existingOrder != null &&
          _existingOrder!.status != 'DRAFT';

      PurchaseOrderDetail saved;
      if (_isEditMode) {
        saved = await repo.updateOrder(
          id: _existingOrder!.id,
          expectedVersion: _existingOrder!.version,
          supplierId: _supplierId!,
          warehouseId: _warehouseId!,
          orderDate: _dateCtrl.text.trim(),
          items: inputs,
          notes: _notesCtrl.text,
        );
      } else {
        saved = await repo.createOrder(
          supplierId: _supplierId!,
          warehouseId: _warehouseId!,
          orderDate: _dateCtrl.text.trim(),
          items: inputs,
          notes: _notesCtrl.text,
        );
      }

      if (submitForApproval) {
        saved = await repo.submitOrder(saved.id, saved.version);
      }

      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        if (_isEditMode) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                submitForApproval
                    ? 'Purchase order ${saved.orderNumber} updated and submitted for approval.'
                    : (wasApproved
                        ? 'Purchase order ${saved.orderNumber} updated and reset to DRAFT for re-approval.'
                        : 'Purchase order ${saved.orderNumber} updated.'),
              ),
            ),
          );
        }
        context.go('/purchase-orders/${saved.id}');
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _submitFailure = e;
          _error =
              e.statusCode == 409
                  ? 'Conflict (${e.code}): ${e.message}'
                  : e.message;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;

    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_loadError != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _loadError!.message,
          code: _loadError!.code,
          onRetry: _loadData,
        ),
      );
    }

    // Strict authorization and status guard in Edit mode
    if (_isEditMode) {
      final order = _existingOrder;
      final canEdit =
          order != null &&
          order.can('EDIT') &&
          (user?.hasPermission('PURCHASE_MANAGE') ?? false);
      if (!canEdit) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ErrorStateBanner(
                message:
                    order == null
                        ? 'Purchase order not found.'
                        : 'Order ${order.orderNumber} (${order.status}) cannot be edited by your account.',
                code: 'EDIT_NOT_ALLOWED',
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => context.go('/purchase-orders/${widget.orderId}'),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Back to Order Details'),
              ),
            ],
          ),
        );
      }
    }

    final isResetWarning =
        _isEditMode &&
        _existingOrder != null &&
        _existingOrder!.status != 'DRAFT';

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
                onPressed:
                    () => context.go(
                      _isEditMode
                          ? '/purchase-orders/${widget.orderId}'
                          : '/purchase-orders',
                    ),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: Text(
                  _isEditMode
                      ? 'Back to Order Details'
                      : 'Back to Purchase Orders',
                ),
                style: TextButton.styleFrom(
                  foregroundColor: ScwmsColors.textSecondaryOf(context),
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isEditMode
                  ? 'Edit Purchase Order — ${_existingOrder!.orderNumber}'
                  : 'Create Purchase Order',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: ScwmsColors.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isEditMode
                  ? 'Modify purchase order details and line items in USD. Totals are authoritatively recalculated by the server.'
                  : 'Draft a supplier purchase order in USD. Totals are authoritatively calculated by the server.',
              style: TextStyle(
                fontSize: 14,
                color: ScwmsColors.textSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 20),
            if (isResetWarning) ...[
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: ScwmsColors.warningBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: ScwmsColors.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 20,
                      color: ScwmsColors.warningFg,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This order is currently ${_existingOrder!.status.replaceAll('_', ' ')}. Saving edits will reset it to DRAFT, clear supplier confirmation & ETA, and require Administrator re-approval.',
                        style: const TextStyle(
                          color: ScwmsColors.warningFg,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: ScwmsColors.errorBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: ScwmsColors.errorFg,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (_submitFailure?.statusCode == 409 && _isEditMode) ...[
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: _loadData,
                        child: const Text('Reload Order'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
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
                              onChanged: (v) {
                                setState(() => _supplierId = v);
                                _loadSupplierOffersAndRates(
                                  v,
                                  applyToLines: true,
                                );
                              },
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
                                      (v == null || !_isValidIsoDate(v))
                                          ? 'Valid YYYY-MM-DD required'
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
                              decoration: InputDecoration(
                                fillColor:
                                    Theme.of(context).scaffoldBackgroundColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildExchangeRatePanel(),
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
                color: ScwmsColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ScwmsColors.borderOf(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      const Text(
                        'Order Line Items',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            _products.isEmpty
                                ? null
                                : () {
                                  setState(() {
                                    final used =
                                        _lines.map((l) => l.productId).toSet();
                                    final nextProduct = _products.firstWhere(
                                      (p) => !used.contains(p.id),
                                      orElse: () => _products.first,
                                    );
                                    final nextLine = _DraftLine(
                                      productId: nextProduct.id,
                                      unitPrice: nextProduct.salePrice,
                                    );
                                    _applyOfferToLine(
                                      nextLine,
                                      preserveManualIfNoOffer: true,
                                    );
                                    _lines.add(nextLine);
                                  });
                                },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Line'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 640;
                      return Column(
                        children: [
                          for (int i = 0; i < _lines.length; i++) ...[
                            if (i > 0) const SizedBox(height: 12),
                            if (compact)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildProductDropdown(i),
                                  const SizedBox(height: 8),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: _buildQtyField(i)),
                                      const SizedBox(width: 8),
                                      Expanded(child: _buildPriceField(i)),
                                      const SizedBox(width: 4),
                                      _buildRemoveButton(i),
                                    ],
                                  ),
                                ],
                              )
                            else
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: _buildProductDropdown(i),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(flex: 2, child: _buildQtyField(i)),
                                  const SizedBox(width: 12),
                                  Expanded(flex: 2, child: _buildPriceField(i)),
                                  const SizedBox(width: 8),
                                  _buildRemoveButton(i),
                                ],
                              ),
                            _buildLineOfferInfo(i),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      Text(
                        'Estimated Total (USD): ${ScwmsFormatters.currency(_estimatedTotal)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed:
                                _submitting
                                    ? null
                                    : () => _submit(submitForApproval: false),
                            child: Text(
                              _isEditMode ? 'Save Changes' : 'Save Draft',
                            ),
                          ),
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

  Widget _buildProductDropdown(int i) {
    return DropdownButtonFormField<String>(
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
          _applyOfferToLine(_lines[i], preserveManualIfNoOffer: false);
        });
      },
    );
  }

  Widget _buildExchangeRatePanel() {
    final quote = _fxQuotes[_previewCurrency];
    final currencies = _availablePreviewCurrencies;
    final selectedValue =
        currencies.contains(_previewCurrency)
            ? _previewCurrency
            : currencies.first;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: ScwmsColors.tableHeaderOf(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ScwmsColors.borderOf(context)),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(
                Icons.currency_exchange,
                size: 18,
                color: ScwmsColors.primary,
              ),
              Text(
                'Live Exchange Rate',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ScwmsColors.textPrimaryOf(context),
                ),
              ),
              SizedBox(
                width: 96,
                height: 36,
                child: DropdownButtonFormField<String>(
                  value: selectedValue,
                  isDense: true,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                  items: [
                    for (final c in currencies)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) {
                    if (v != null) _fetchSinglePreviewRate(v);
                  },
                ),
              ),
              if (_fxLoading) ...[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                Text(
                  'Fetching live rate...',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: ScwmsColors.textSecondaryOf(context),
                  ),
                ),
              ] else if (quote != null) ...[
                Text(
                  '1 ${quote.base} = ${_formatRate(quote.rate)} ${quote.quote}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: ScwmsColors.textPrimaryOf(context),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: ScwmsColors.infoBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    quote.date.isNotEmpty
                        ? '${quote.source} · ${quote.date}'
                        : quote.source,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: ScwmsColors.infoFg,
                    ),
                  ),
                ),
              ] else if (_fxError != null) ...[
                Text(
                  'Exchange rate unavailable: $_fxError',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: ScwmsColors.error,
                  ),
                ),
              ],
            ],
          ),
          TextButton.icon(
            onPressed:
                _fxLoading
                    ? null
                    : () => _fetchSinglePreviewRate(
                      selectedValue,
                      forceRefresh: true,
                    ),
            icon: const Icon(Icons.refresh, size: 15),
            label: const Text('Refresh Rate'),
          ),
        ],
      ),
    );
  }

  Widget _buildLineOfferInfo(int i) {
    final line = _lines[i];
    final offer = _offerForProduct(line.productId);
    final isLinked =
        line.supplierProductId != null && line.supplierProductId!.isNotEmpty;

    if (isLinked && line.offerCurrency != null && line.offerUnitPrice != null) {
      final rateStr =
          line.appliedRate != null ? _formatRate(line.appliedRate!) : '1';
      final sourceStr = line.appliedRateSource ?? 'Frankfurter';
      return Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.link, size: 14, color: ScwmsColors.primary),
            Text(
              'Supplier offer: ${line.offerUnitPrice} ${line.offerCurrency} × $rateStr ($sourceStr) → ${ScwmsFormatters.currency(line.priceCtrl.text)} USD',
              style: TextStyle(
                fontSize: 12,
                color: ScwmsColors.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      );
    }

    if (!isLinked &&
        line.offerCurrency != null &&
        line.appliedRate != null &&
        _isEditMode) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Text(
          'Saved rate: ${line.offerUnitPrice ?? ''} ${line.offerCurrency} × ${_formatRate(line.appliedRate!)} (${line.appliedRateSource ?? 'FX'})',
          style: TextStyle(
            fontSize: 12,
            color: ScwmsColors.textSecondaryOf(context),
          ),
        ),
      );
    }

    if (offer != null && !isLinked) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Manual USD price (supplier offer available: ${offer.unitPrice} ${offer.currency})',
              style: TextStyle(
                fontSize: 12,
                color: ScwmsColors.textSecondaryOf(context),
              ),
            ),
            InkWell(
              onTap: () {
                setState(() {
                  _applyOfferToLine(line, preserveManualIfNoOffer: true);
                });
              },
              child: const Text(
                'Use supplier offer',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ScwmsColors.primary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildQtyField(int i) {
    return TextFormField(
      controller: _lines[i].qtyCtrl,
      decoration: const InputDecoration(labelText: 'Qty'),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      validator: (v) {
        final d = double.tryParse((v ?? '').trim());
        if (d == null || d <= 0) return '> 0';
        return null;
      },
    );
  }

  Widget _buildPriceField(int i) {
    return TextFormField(
      controller: _lines[i].priceCtrl,
      decoration: const InputDecoration(labelText: 'Unit Price (USD)'),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {
        _lines[i].clearOfferLink();
      }),
      validator: (v) {
        final d = double.tryParse((v ?? '').trim());
        if (d == null || d < 0) return '>= 0';
        return null;
      },
    );
  }

  Widget _buildRemoveButton(int i) {
    return IconButton(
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
    );
  }
}
