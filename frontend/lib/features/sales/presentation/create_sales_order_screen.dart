import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/section_card.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../customers/data/customer_repository.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../warehouses/data/warehouse_repository.dart';
import '../data/sales_repository.dart';

class _SalesLineDraft {
  String? productId;
  final TextEditingController qtyCtrl = TextEditingController(text: '1');

  void dispose() => qtyCtrl.dispose();
}

/// S18 — Create Sales Order Screen.
/// Enforces real-time advisory availability checks and submits exact product salePrice
/// with Idempotency-Key so the backend atomically reserves stock and creates a shipment.
class CreateSalesOrderScreen extends ConsumerStatefulWidget {
  const CreateSalesOrderScreen({super.key});

  @override
  ConsumerState<CreateSalesOrderScreen> createState() =>
      _CreateSalesOrderScreenState();
}

class _CreateSalesOrderScreenState
    extends ConsumerState<CreateSalesOrderScreen> {
  final _notesCtrl = TextEditingController();
  final List<_SalesLineDraft> _lines = [_SalesLineDraft()];

  bool _loading = true;
  bool _submitting = false;
  ApiFailure? _error;

  List<CustomerItem> _customers = const [];
  List<WarehouseItem> _warehouses = const [];
  List<ProductItem> _products = const [];
  Map<String, InventoryListItem> _inventoryByProduct = const {};

  String? _customerId;
  String? _addressId;
  String? _warehouseId;
  String _idempotencyKey = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    _loadRefs();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRefs() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ref
            .read(customerRepositoryProvider)
            .listCustomers(size: 100, status: 'ACTIVE'),
        ref
            .read(warehouseRepositoryProvider)
            .listWarehouses(size: 100, status: 'ACTIVE'),
        ref
            .read(catalogRepositoryProvider)
            .listProducts(size: 100, status: 'ACTIVE'),
      ]);
      if (!mounted) return;
      final customers = (results[0] as dynamic).items as List<CustomerItem>;
      final warehouses = (results[1] as dynamic).items as List<WarehouseItem>;
      final products = (results[2] as dynamic).items as List<ProductItem>;

      setState(() {
        _customers = customers;
        _warehouses = warehouses;
        _products = products;
        if (customers.isNotEmpty) {
          _customerId = customers.first.id;
          if (customers.first.addresses.isNotEmpty) {
            _addressId = customers.first.addresses.first.id;
          }
        }
        if (warehouses.isNotEmpty) {
          _warehouseId = warehouses.first.id;
        }
        _loading = false;
      });
      if (_warehouseId != null) {
        await _loadWarehouseInventory(_warehouseId!);
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadWarehouseInventory(String warehouseId) async {
    try {
      final inv = await ref
          .read(inventoryRepositoryProvider)
          .listInventory(warehouseId: warehouseId, size: 100);
      if (!mounted) return;
      setState(() {
        _inventoryByProduct = {for (final r in inv.items) r.productId: r};
      });
    } on ApiFailure {
      // Advisory only; backend remains source of truth.
    }
  }

  CustomerItem? get _selectedCustomer {
    if (_customerId == null) return null;
    for (final c in _customers) {
      if (c.id == _customerId) return c;
    }
    return null;
  }

  ProductItem? _productById(String? id) {
    if (id == null) return null;
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  double _availableFor(String? productId) {
    if (productId == null) return 0;
    final row = _inventoryByProduct[productId];
    if (row == null) return 0;
    return double.tryParse(row.available) ?? 0;
  }

  double get _estimatedTotal {
    double sum = 0;
    for (final l in _lines) {
      final p = _productById(l.productId);
      final q = double.tryParse(l.qtyCtrl.text.trim()) ?? 0;
      final price = double.tryParse(p?.salePrice ?? '0') ?? 0;
      sum += q * price;
    }
    return sum;
  }

  bool get _hasStockViolation {
    for (final l in _lines) {
      if (l.productId == null) continue;
      final q = double.tryParse(l.qtyCtrl.text.trim()) ?? 0;
      final avail = _availableFor(l.productId);
      if (q > avail && _inventoryByProduct.isNotEmpty) return true;
    }
    return false;
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (_customerId == null || _warehouseId == null) {
      setState(
        () =>
            _error = const ApiFailure(
              statusCode: 400,
              code: 'VALIDATION_ERROR',
              message: 'Please select a customer and a source warehouse.',
            ),
      );
      return;
    }
    if (_addressId == null || _addressId!.isEmpty) {
      setState(
        () =>
            _error = const ApiFailure(
              statusCode: 400,
              code: 'ADDRESS_REQUIRED',
              message:
                  'Selected customer has no delivery address. Add an address on the Customer Details screen first.',
            ),
      );
      return;
    }

    final inputs = <CreateSalesLineInput>[];
    final seen = <String>{};
    for (final l in _lines) {
      final p = _productById(l.productId);
      if (p == null) {
        setState(
          () =>
              _error = const ApiFailure(
                statusCode: 400,
                code: 'VALIDATION_ERROR',
                message: 'Please select a product for every order line.',
              ),
        );
        return;
      }
      if (!seen.add(p.id)) {
        setState(
          () =>
              _error = ApiFailure(
                statusCode: 400,
                code: 'DUPLICATE_PRODUCT',
                message: 'Duplicate product ${p.sku} in order lines.',
              ),
        );
        return;
      }
      final q = double.tryParse(l.qtyCtrl.text.trim()) ?? 0;
      if (q <= 0) {
        setState(
          () =>
              _error = const ApiFailure(
                statusCode: 400,
                code: 'VALIDATION_ERROR',
                message: 'Order quantities must be greater than zero.',
              ),
        );
        return;
      }
      inputs.add(
        CreateSalesLineInput(
          productId: p.id,
          quantity: l.qtyCtrl.text.trim(),
          unitPrice: p.salePrice,
        ),
      );
    }

    setState(() => _submitting = true);
    try {
      final created = await ref
          .read(salesRepositoryProvider)
          .createOrder(
            customerId: _customerId!,
            warehouseId: _warehouseId!,
            addressId: _addressId!,
            items: inputs,
            notes: _notesCtrl.text,
            idempotencyKey: _idempotencyKey,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sales order ${created.orderNumber} created and stock reserved.',
          ),
        ),
      );
      context.go('/sales-orders/${created.id}');
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _submitting = false;
          // Refresh idempotency key after a validation/conflict rejection so user can retry with adjusted quantities.
          _idempotencyKey = const Uuid().v4();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final addresses =
        _selectedCustomer?.addresses ?? const <CustomerAddressItem>[];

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
          const Text(
            'Create Sales Order',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Creating a sales order immediately reserves available stock in the selected warehouse and generates a pending shipment.',
            style: TextStyle(fontSize: 14, color: ScwmsColors.textSecondary),
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            ErrorStateBanner(message: _error!.message, code: _error!.code),
            const SizedBox(height: 16),
          ],
          SectionCard(
            title: 'Order Header',
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: 280,
                      child: DropdownButtonFormField<String>(
                        value: _customerId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Customer *',
                        ),
                        items: [
                          for (final c in _customers)
                            DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _customerId = v;
                            final addrs =
                                _selectedCustomer?.addresses ??
                                const <CustomerAddressItem>[];
                            _addressId =
                                addrs.isNotEmpty ? addrs.first.id : null;
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 280,
                      child: DropdownButtonFormField<String>(
                        value:
                            addresses.any((a) => a.id == _addressId)
                                ? _addressId
                                : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Delivery Address *',
                        ),
                        items: [
                          for (final a in addresses)
                            if (a.id != null)
                              DropdownMenuItem(
                                value: a.id!,
                                child: Text(
                                  '${a.label.isNotEmpty ? "${a.label} — " : ""}${a.formatted}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                        ],
                        onChanged: (v) => setState(() => _addressId = v),
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: DropdownButtonFormField<String>(
                        value: _warehouseId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Source Warehouse *',
                        ),
                        items: [
                          for (final w in _warehouses)
                            DropdownMenuItem(
                              value: w.id,
                              child: Text(
                                '${w.code} — ${w.name}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          setState(() => _warehouseId = v);
                          if (v != null) _loadWarehouseInventory(v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Delivery Instructions / Notes (Optional)',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Order Items',
            actionLabel: '+ Add Line',
            onAction: () => setState(() => _lines.add(_SalesLineDraft())),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _lines.length; i++) ...[
                  if (i > 0) const Divider(height: 24),
                  _buildLineRow(i),
                ],
                const Divider(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_hasStockViolation)
                      const Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: ScwmsColors.errorFg,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Requested quantity exceeds currently available stock.',
                            style: TextStyle(
                              color: ScwmsColors.errorFg,
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      )
                    else
                      const SizedBox.shrink(),
                    Text(
                      'Order Total: ${ScwmsFormatters.currency(_estimatedTotal.toStringAsFixed(2))}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed:
                          _submitting
                              ? null
                              : () => context.go('/sales-orders'),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed:
                          (_submitting || _hasStockViolation) ? null : _submit,
                      icon:
                          _submitting
                              ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : const Icon(Icons.check, size: 18),
                      label: const Text('Reserve & Create Order'),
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

  Widget _buildLineRow(int idx) {
    final line = _lines[idx];
    final product = _productById(line.productId);
    final qty = double.tryParse(line.qtyCtrl.text.trim()) ?? 0;
    final unitPrice = double.tryParse(product?.salePrice ?? '0') ?? 0;
    final available = _availableFor(line.productId);
    final exceeds =
        line.productId != null &&
        _inventoryByProduct.isNotEmpty &&
        qty > available;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 300,
          child: DropdownButtonFormField<String>(
            value: line.productId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Product *'),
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
            onChanged: (v) => setState(() => line.productId = v),
          ),
        ),
        SizedBox(
          width: 120,
          child: TextField(
            controller: line.qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Quantity *',
              errorText: exceeds ? 'Max ${available.toStringAsFixed(0)}' : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        SizedBox(
          width: 130,
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Available'),
            child: Text(
              line.productId == null
                  ? '—'
                  : ScwmsFormatters.quantity(available.toStringAsFixed(0)),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: exceeds ? ScwmsColors.errorFg : ScwmsColors.successFg,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 130,
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Unit Price'),
            child: Text(
              product == null
                  ? '—'
                  : ScwmsFormatters.currency(product.salePrice),
            ),
          ),
        ),
        SizedBox(
          width: 130,
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Line Total'),
            child: Text(
              ScwmsFormatters.currency((qty * unitPrice).toStringAsFixed(2)),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        if (_lines.length > 1)
          IconButton(
            tooltip: 'Remove line',
            onPressed: () {
              setState(() {
                final removed = _lines.removeAt(idx);
                removed.dispose();
              });
            },
            icon: const Icon(Icons.delete_outline, color: ScwmsColors.errorFg),
          ),
      ],
    );
  }
}
