import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/confirm_and_pagination.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../catalog/data/catalog_models.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../data/supplier_repository.dart';
import 'supplier_dialogs.dart';

/// S06 — Supplier Details Screen (Overview, Supplied Products, Purchase History).
class SupplierDetailsScreen extends ConsumerStatefulWidget {
  const SupplierDetailsScreen({super.key, required this.supplierId});

  final String supplierId;

  @override
  ConsumerState<SupplierDetailsScreen> createState() =>
      _SupplierDetailsScreenState();
}

class _SupplierDetailsScreenState extends ConsumerState<SupplierDetailsScreen> {
  int _tab = 0; // 0 = Overview, 1 = Supplied Products, 2 = Purchase History
  bool _loading = true;
  ApiFailure? _error;
  SupplierItem? _supplier;
  List<ProductSupplierOffer> _offers = const [];
  List<DashboardPurchaseRow> _orders = const [];
  List<ProductItem> _catalogProducts = const [];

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
      final sRepo = ref.read(supplierRepositoryProvider);
      final cRepo = ref.read(catalogRepositoryProvider);
      final supplier = await sRepo.getSupplier(widget.supplierId);
      final offers = await sRepo.listSupplierOffers(widget.supplierId);
      final orders = await sRepo.listSupplierPurchaseOrders(widget.supplierId);
      final prods = await cRepo.listProducts(size: 100);
      if (!mounted) return;
      setState(() {
        _supplier = supplier;
        _offers = offers;
        _orders = orders;
        _catalogProducts = prods.items;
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

  Future<void> _removeOffer(ProductSupplierOffer offer) async {
    final yes = await ConfirmActionDialog.show(
      context,
      title: 'Remove Product Offer',
      message: 'Unlink "${offer.productName}" from ${_supplier?.name ?? ''}?',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!yes) return;
    try {
      await ref
          .read(supplierRepositoryProvider)
          .deleteOffer(supplierId: widget.supplierId, linkId: offer.id);
      await _load();
    } on ApiFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage =
        ref
            .watch(authControllerProvider)
            .user
            ?.hasPermission('SUPPLIER_MANAGE') ??
        false;

    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null || _supplier == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _error?.message ?? 'Supplier not found.',
          code: _error?.code,
          onRetry: _load,
        ),
      );
    }

    final s = _supplier!;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/suppliers'),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Suppliers'),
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
                    s.name,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  StatusBadge.fromStatus(s.status),
                ],
              ),
              if (canManage)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        final ok = await SupplierFormDialog.show(
                          context,
                          existing: s,
                        );
                        if (ok) await _load();
                      },
                      child: const Text('Edit Supplier'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () async {
                        final ok = await SupplierOfferDialog.show(
                          context,
                          supplierId: s.id,
                          products: _catalogProducts,
                        );
                        if (ok) await _load();
                      },
                      child: const Text('+ Link Product'),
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
                _Tab(
                  'Supplied Products',
                  _tab == 1,
                  () => setState(() => _tab = 1),
                ),
                const SizedBox(width: 24),
                _Tab(
                  'Purchase History',
                  _tab == 2,
                  () => setState(() => _tab = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (_tab == 0) ...[
            _buildInfoCard(s),
            const SizedBox(height: 24),
            _buildOffersCard(s, canManage),
            const SizedBox(height: 24),
            _buildOrdersCard(),
          ] else if (_tab == 1)
            _buildOffersCard(s, canManage)
          else
            _buildOrdersCard(),
        ],
      ),
    );
  }

  Widget _buildInfoCard(SupplierItem s) {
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
            'Supplier Information',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 32,
            runSpacing: 16,
            children: [
              _Kv('Contact Person', s.contactPerson),
              _Kv('Email', s.email, isLink: true),
              _Kv('Phone', s.phone),
              _Kv('Address', s.address ?? '—'),
              _Kv('Active Purchase Orders', '${_orders.length}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOffersCard(SupplierItem s, bool canManage) {
    return SectionCard(
      title: 'Supplied Products & Pricing',
      actionLabel: canManage ? '+ Link Product' : null,
      onAction:
          canManage
              ? () async {
                final ok = await SupplierOfferDialog.show(
                  context,
                  supplierId: s.id,
                  products: _catalogProducts,
                );
                if (ok) await _load();
              }
              : null,
      child:
          _offers.isEmpty
              ? const EmptyStateBox(message: 'No products linked yet.')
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
                  columns: [
                    const DataColumn(label: Text('SKU')),
                    const DataColumn(label: Text('Product Name')),
                    const DataColumn(label: Text('Unit Cost'), numeric: true),
                    const DataColumn(label: Text('Currency')),
                    const DataColumn(label: Text('Lead Time')),
                    if (canManage) const DataColumn(label: Text('Actions')),
                  ],
                  rows: [
                    for (final o in _offers)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              o.productSku.isEmpty
                                  ? '#${o.productId}'
                                  : o.productSku,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(Text(o.productName)),
                          DataCell(
                            Text(
                              o.unitPrice,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(Text(o.currency)),
                          DataCell(Text('${o.leadTimeDays} days')),
                          if (canManage)
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () async {
                                      final ok = await SupplierOfferDialog.show(
                                        context,
                                        supplierId: s.id,
                                        products: _catalogProducts,
                                        existing: o,
                                      );
                                      if (ok) await _load();
                                    },
                                    child: const Text('Edit'),
                                  ),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: ScwmsColors.error,
                                    ),
                                    onPressed: () => _removeOffer(o),
                                    child: const Text('Remove'),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }

  Widget _buildOrdersCard() {
    return SectionCard(
      title: 'Recent Purchase History',
      actionLabel: 'View all purchase orders →',
      onAction: () => context.go('/purchase-orders'),
      child:
          _orders.isEmpty
              ? const EmptyStateBox(message: 'No purchase orders recorded.')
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
                    DataColumn(label: Text('PO Number')),
                    DataColumn(label: Text('Warehouse')),
                    DataColumn(label: Text('Order Date')),
                    DataColumn(label: Text('Total (USD)'), numeric: true),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Action')),
                  ],
                  rows: [
                    for (final po in _orders)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              po.orderNumber,
                              style: const TextStyle(
                                color: ScwmsColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(Text(po.warehouseName)),
                          DataCell(
                            Text(ScwmsFormatters.dateOnly(po.expectedArrival)),
                          ),
                          DataCell(
                            Text(
                              ScwmsFormatters.currency(po.total),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(StatusBadge.fromStatus(po.status)),
                          DataCell(
                            TextButton(
                              onPressed:
                                  () => context.go('/purchase-orders/${po.id}'),
                              child: const Text('View PO'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }
}

class _Kv extends StatelessWidget {
  const _Kv(this.label, this.value, {this.isLink = false});

  final String label;
  final String value;
  final bool isLink;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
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
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color:
                  isLink
                      ? ScwmsColors.primary
                      : ScwmsColors.textPrimaryOf(context),
            ),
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
