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
import '../data/catalog_models.dart';
import '../data/catalog_repository.dart';
import 'product_dialogs.dart';

/// S04 — Product Details Screen.
class ProductDetailsScreen extends ConsumerStatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});

  final String productId;

  @override
  ConsumerState<ProductDetailsScreen> createState() =>
      _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends ConsumerState<ProductDetailsScreen> {
  int _tab = 0; // 0 = Overview, 1 = Suppliers, 2 = Stock
  bool _loading = true;
  ApiFailure? _error;
  ProductItem? _product;
  List<ProductStockRow> _stock = const [];
  List<ProductSupplierOffer> _offers = const [];
  List<CategoryItem> _categories = const [];
  List<UnitItem> _units = const [];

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
      final repo = ref.read(catalogRepositoryProvider);
      final canReadOffers =
          ref
              .read(authControllerProvider)
              .user
              ?.hasPermission('SUPPLIER_READ') ??
          false;
      final product = await repo.getProduct(widget.productId);
      final stock = await repo.listProductInventory(widget.productId);
      final offers =
          canReadOffers
              ? await repo.listProductOffers(widget.productId)
              : const <ProductSupplierOffer>[];
      final cats = await repo.listCategories();
      final units = await repo.listUnits();
      if (!mounted) return;
      setState(() {
        _product = product;
        _stock = stock;
        _offers = offers;
        _categories = cats.items;
        _units = units.items;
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

  double _sum(String Function(ProductStockRow) selector) {
    double total = 0;
    for (final row in _stock) {
      total += double.tryParse(selector(row)) ?? 0;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final canManage = user?.hasPermission('PRODUCT_MANAGE') ?? false;
    final canReadSuppliers = user?.hasPermission('SUPPLIER_READ') ?? false;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null || _product == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _error?.message ?? 'Product not found.',
          code: _error?.code,
          onRetry: _load,
        ),
      );
    }

    final p = _product!;
    final usable = _sum((r) => r.usablePhysical);
    final reserved = _sum((r) => r.reserved);
    final available = _sum((r) => r.available);
    final incoming = _sum((r) => r.incoming);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/products'),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Products'),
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
                    p.name,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: ScwmsColors.textPrimaryOf(context),
                    ),
                  ),
                  StatusBadge(label: p.sku, tone: BadgeTone.neutral),
                  StatusBadge.fromStatus(p.status),
                ],
              ),
              if (canManage)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final nextStatus =
                            p.status == 'ACTIVE' ? 'INACTIVE' : 'ACTIVE';
                        await ref
                            .read(catalogRepositoryProvider)
                            .updateProduct(
                              id: p.id,
                              expectedVersion: p.version,
                              sku: p.sku,
                              name: p.name,
                              categoryId: p.categoryId,
                              unitId: p.unitId,
                              salePrice: p.salePrice,
                              status: nextStatus,
                              lowStockThreshold: p.lowStockThreshold,
                              description: p.description,
                            );
                        await _load();
                      },
                      child: Text(
                        p.status == 'ACTIVE' ? 'Deactivate' : 'Activate',
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () async {
                        final ok = await ProductFormDialog.show(
                          context,
                          categories: _categories,
                          units: _units,
                          existing: p,
                        );
                        if (ok) await _load();
                      },
                      child: const Text('Edit Product'),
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
                if (canReadSuppliers) ...[
                  const SizedBox(width: 24),
                  _Tab('Suppliers', _tab == 1, () => setState(() => _tab = 1)),
                ],
                const SizedBox(width: 24),
                _Tab('Stock', _tab == 2, () => setState(() => _tab = 2)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (_tab == 0) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final infoCard = _buildInfoCard(p);
                final invCard = _buildInventorySummaryCard(
                  usable: usable,
                  reserved: reserved,
                  available: available,
                  incoming: incoming,
                );
                if (constraints.maxWidth < 960) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [infoCard, const SizedBox(height: 24), invCard],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: infoCard),
                    const SizedBox(width: 24),
                    Expanded(flex: 4, child: invCard),
                  ],
                );
              },
            ),
            if (canReadSuppliers) ...[
              const SizedBox(height: 24),
              _buildSuppliersCard(),
            ],
          ] else if (_tab == 1)
            _buildSuppliersCard()
          else
            _buildWarehouseStockTable(),
        ],
      ),
    );
  }

  Widget _buildInfoCard(ProductItem p) {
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
            'Product Information',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          _InfoGrid(
            pairs: [
              ('SKU', p.sku),
              ('Category', p.categoryName),
              ('Unit of Measure', p.unitName),
              ('Sale Price', ScwmsFormatters.currency(p.salePrice)),
              (
                'Low-Stock Threshold',
                '${ScwmsFormatters.quantity(p.lowStockThreshold)} units',
              ),
              ('Status', p.status),
              ('Created Date', ScwmsFormatters.dateOnly(p.createdAt)),
              ('Last Updated', ScwmsFormatters.dateOnly(p.updatedAt)),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1),
          const SizedBox(height: 16),
          const Text(
            'Description',
            style: TextStyle(fontSize: 12.5, color: ScwmsColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            (p.description == null || p.description!.isEmpty)
                ? 'No description recorded.'
                : p.description!,
            style: const TextStyle(fontSize: 14, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildInventorySummaryCard({
    required double usable,
    required double reserved,
    required double available,
    required double incoming,
  }) {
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
            'Inventory Availability Summary',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          const Text(
            'Across all warehouses (read-only)',
            style: TextStyle(fontSize: 12.5, color: ScwmsColors.textSecondary),
          ),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _StockStatBox(
                    title: 'Usable Physical Stock',
                    value: ScwmsFormatters.quantity(usable),
                    caption: 'Excludes damaged/blocked',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StockStatBox(
                    title: 'Reserved Stock',
                    value: ScwmsFormatters.quantity(reserved),
                    caption: 'Allocated to open sales orders',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _StockStatBox(
                    title: 'Available to Sell',
                    value: ScwmsFormatters.quantity(available),
                    caption: 'Usable Physical − Reserved',
                    highlighted: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StockStatBox(
                    title: 'Incoming from Suppliers',
                    value: ScwmsFormatters.quantity(incoming),
                    caption: 'Not sellable until received',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ScwmsColors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ScwmsColors.borderOf(context)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: ScwmsColors.textSecondary,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Available stock equals usable physical stock minus reserved stock. Incoming purchase order quantities cannot be sold before accepted warehouse receipt.',
                    style: TextStyle(
                      fontSize: 12,
                      color: ScwmsColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuppliersCard() {
    return SectionCard(
      title: 'Linked Suppliers',
      actionLabel: 'Manage suppliers →',
      onAction: () => context.go('/suppliers'),
      child:
          _offers.isEmpty
              ? const EmptyStateBox(
                message: 'No supplier offers linked to this product.',
              )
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
                    DataColumn(label: Text('SUPPLIER')),
                    DataColumn(label: Text('UNIT COST'), numeric: true),
                    DataColumn(label: Text('CURRENCY')),
                    DataColumn(label: Text('LEAD TIME')),
                    DataColumn(label: Text('ACTION')),
                  ],
                  rows: [
                    for (final o in _offers)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              o.supplierName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          DataCell(Text(o.unitPrice)),
                          DataCell(Text(o.currency)),
                          DataCell(Text('${o.leadTimeDays} days')),
                          DataCell(
                            TextButton(
                              onPressed:
                                  () =>
                                      context.go('/suppliers/${o.supplierId}'),
                              child: const Text('View Supplier'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }

  Widget _buildWarehouseStockTable() {
    return SectionCard(
      title: 'Stock Breakdown by Warehouse',
      child:
          _stock.isEmpty
              ? const EmptyStateBox(message: 'No warehouse stock balances.')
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
                    DataColumn(label: Text('WAREHOUSE')),
                    DataColumn(label: Text('USABLE'), numeric: true),
                    DataColumn(label: Text('RESERVED'), numeric: true),
                    DataColumn(label: Text('AVAILABLE'), numeric: true),
                    DataColumn(label: Text('INCOMING'), numeric: true),
                    DataColumn(label: Text('STATUS')),
                  ],
                  rows: [
                    for (final s in _stock)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              s.warehouseName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(ScwmsFormatters.quantity(s.usablePhysical)),
                          ),
                          DataCell(Text(ScwmsFormatters.quantity(s.reserved))),
                          DataCell(
                            Text(
                              ScwmsFormatters.quantity(s.available),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(Text(ScwmsFormatters.quantity(s.incoming))),
                          DataCell(StatusBadge.fromStatus(s.stockStatus)),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }
}

class _StockStatBox extends StatelessWidget {
  const _StockStatBox({
    required this.title,
    required this.value,
    required this.caption,
    this.highlighted = false,
  });

  final String title;
  final String value;
  final String caption;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color:
            highlighted
                ? ScwmsColors.primary.withValues(alpha: 0.05)
                : ScwmsColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted ? ScwmsColors.primary : ScwmsColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color:
                  highlighted
                      ? ScwmsColors.primaryDark
                      : ScwmsColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color:
                      highlighted
                          ? ScwmsColors.primary
                          : ScwmsColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                'units',
                style: TextStyle(
                  fontSize: 12,
                  color: ScwmsColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            style: TextStyle(
              fontSize: 11,
              color:
                  highlighted
                      ? ScwmsColors.primaryDark
                      : ScwmsColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.pairs});

  final List<(String, String)> pairs;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 24,
      runSpacing: 16,
      children: [
        for (final (k, v) in pairs)
          SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  k,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ScwmsColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                k == 'Status'
                    ? StatusBadge.fromStatus(v)
                    : Text(
                      v,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
              ],
            ),
          ),
      ],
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
