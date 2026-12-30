import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../core/network/paginated_result.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/confirm_and_pagination.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/catalog_models.dart';
import '../data/catalog_repository.dart';
import 'product_csv_import_dialog.dart';
import 'product_dialogs.dart';

/// S03 — Products List (with Products, Categories, and Units management tabs).
class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  int _tab = 0; // 0 = Products, 1 = Categories, 2 = Units
  final _searchCtrl = TextEditingController();
  String _selectedCategoryId = '';
  String _selectedStatus = '';
  String _sort = '';
  int _page = 0;
  bool _loading = true;
  ApiFailure? _error;

  PaginatedResult<ProductItem>? _products;
  List<CategoryItem> _categories = const [];
  List<UnitItem> _units = const [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final pageSize =
        ref.read(authControllerProvider).preferences?.pageSize ?? 20;
    try {
      final repo = ref.read(catalogRepositoryProvider);
      final results = await Future.wait([
        repo.listProducts(
          page: _page,
          size: pageSize,
          q: _searchCtrl.text,
          categoryId: _selectedCategoryId,
          status: _selectedStatus,
          sort: _sort.isEmpty ? null : _sort,
        ),
        repo.listCategories(),
        repo.listUnits(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = results[0] as PaginatedResult<ProductItem>;
        _categories = (results[1] as PaginatedResult<CategoryItem>).items;
        _units = (results[2] as PaginatedResult<UnitItem>).items;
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

  Future<void> _deleteProduct(ProductItem item) async {
    final ok = await ConfirmActionDialog.show(
      context,
      title: 'Delete Product',
      message:
          'Delete "${item.name}" (${item.sku})? Products referenced by inventory or orders cannot be deleted.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteProduct(item.id);
      await _loadAll();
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
            ?.hasPermission('PRODUCT_MANAGE') ??
        false;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Products',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: ScwmsColors.textPrimaryOf(context),
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Manage product catalog, categories, and units of measure',
                    style: TextStyle(
                      fontSize: 14,
                      color: ScwmsColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
              if (canManage)
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    if (_tab == 0)
                      OutlinedButton.icon(
                        onPressed: () async {
                          final imported = await ProductCsvImportDialog.show(
                            context,
                          );
                          if (imported) await _loadAll();
                        },
                        icon: const Icon(Icons.upload_file_outlined, size: 17),
                        label: const Text('Import CSV'),
                      ),
                    ElevatedButton(
                      onPressed: () async {
                        bool changed = false;
                        if (_tab == 0) {
                          changed = await ProductFormDialog.show(
                            context,
                            categories: _categories,
                            units: _units,
                          );
                        } else if (_tab == 1) {
                          changed = await CategoryFormDialog.show(context);
                        } else {
                          changed = await UnitFormDialog.show(context);
                        }
                        if (changed) await _loadAll();
                      },
                      child: Text(
                        _tab == 0
                            ? '+ Add Product'
                            : (_tab == 1 ? '+ Add Category' : '+ Add Unit'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ScwmsColors.borderOf(context)),
              ),
            ),
            child: Row(
              children: [
                _TabLink('Products', _tab == 0, () => setState(() => _tab = 0)),
                const SizedBox(width: 24),
                _TabLink(
                  'Categories',
                  _tab == 1,
                  () => setState(() => _tab = 1),
                ),
                const SizedBox(width: 24),
                _TabLink('Units', _tab == 2, () => setState(() => _tab = 2)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            ErrorStateBanner(
              message: _error!.message,
              code: _error!.code,
              onRetry: _loadAll,
            ),
            const SizedBox(height: 16),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_tab == 0)
            _buildProductsCard(canManage)
          else if (_tab == 1)
            _buildCategoriesCard(canManage)
          else
            _buildUnitsCard(canManage),
        ],
      ),
    );
  }

  Widget _buildProductsCard(bool canManage) {
    final pageData = _products;
    final items = pageData?.items ?? const <ProductItem>[];

    return Container(
      decoration: BoxDecoration(
        color: ScwmsColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScwmsColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) {
                      _page = 0;
                      _loadAll();
                    },
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search, size: 18),
                      hintText: 'Search by SKU or product name...',
                    ),
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _selectedCategoryId,
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text(
                          'All Categories',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      for (final c in _categories)
                        DropdownMenuItem(
                          value: c.id,
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      _selectedCategoryId = v ?? '';
                      _page = 0;
                      _loadAll();
                    },
                  ),
                ),
                SizedBox(
                  width: 185,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _sort,
                    decoration: const InputDecoration(labelText: 'Sort'),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('Newest First')),
                      DropdownMenuItem(
                        value: 'name,asc',
                        child: Text('Name (A-Z)'),
                      ),
                      DropdownMenuItem(
                        value: 'name,desc',
                        child: Text('Name (Z-A)'),
                      ),
                      DropdownMenuItem(
                        value: 'salePrice,asc',
                        child: Text('Price (Low-High)'),
                      ),
                      DropdownMenuItem(
                        value: 'salePrice,desc',
                        child: Text('Price (High-Low)'),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _sort = v ?? '';
                        _page = 0;
                      });
                      _loadAll();
                    },
                  ),
                ),
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _selectedStatus,
                    items: const [
                      DropdownMenuItem(value: '', child: Text('All Statuses')),
                      DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                      DropdownMenuItem(
                        value: 'INACTIVE',
                        child: Text('Inactive'),
                      ),
                    ],
                    onChanged: (v) {
                      _selectedStatus = v ?? '';
                      _page = 0;
                      _loadAll();
                    },
                  ),
                ),
                Text(
                  '${pageData?.totalElements ?? items.length} products',
                  style: const TextStyle(
                    fontSize: 13,
                    color: ScwmsColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (items.isEmpty)
            const EmptyStateBox(
              message: 'No products match the current filter.',
            )
          else
            EnterpriseTableContainer(
              minWidth: 0,
              child: DataTable(
                headingRowHeight: 46,
                dataRowMinHeight: 52,
                dataRowMaxHeight: 58,
                horizontalMargin: 20,
                columnSpacing: 18,
                headingRowColor: WidgetStateProperty.all(
                  ScwmsColors.tableHeaderOf(context),
                ),
                columns: const [
                  DataColumn(label: _Th('SKU')),
                  DataColumn(label: _Th('Product Name')),
                  DataColumn(label: _Th('Category')),
                  DataColumn(label: _Th('Unit')),
                  DataColumn(label: _Th('Sale Price (USD)'), numeric: true),
                  DataColumn(label: _Th('Status')),
                  DataColumn(label: _Th('Actions')),
                ],
                rows: [
                  for (final p in items)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            p.sku,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(
                          Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                        DataCell(
                          Text(
                            p.categoryName,
                            style: const TextStyle(
                              color: ScwmsColors.textSecondary,
                            ),
                          ),
                        ),
                        DataCell(Text(p.unitName)),
                        DataCell(
                          Text(
                            ScwmsFormatters.currency(p.salePrice),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(StatusBadge.fromStatus(p.status)),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed:
                                    () => context.go('/products/${p.id}'),
                                child: const Text('View'),
                              ),
                              if (canManage) ...[
                                TextButton(
                                  onPressed: () async {
                                    final ok = await ProductFormDialog.show(
                                      context,
                                      categories: _categories,
                                      units: _units,
                                      existing: p,
                                    );
                                    if (ok) await _loadAll();
                                  },
                                  child: const Text('Edit'),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor: ScwmsColors.error,
                                  ),
                                  onPressed: () => _deleteProduct(p),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          const Divider(height: 1),
          PaginationBar(
            page: pageData?.page ?? 0,
            totalPages: pageData?.totalPages ?? 1,
            totalElements: pageData?.totalElements ?? items.length,
            itemCount: items.length,
            pageSize: pageData?.size ?? 20,
            entityLabel: 'products',
            onPageChanged: (next) {
              _page = next;
              _loadAll();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCategoriesCard(bool canManage) {
    return SectionCard(
      title: 'Product Categories (${_categories.length})',
      child:
          _categories.isEmpty
              ? const EmptyStateBox(message: 'No categories defined.')
              : EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowHeight: 46,
                  dataRowMinHeight: 50,
                  dataRowMaxHeight: 56,
                  horizontalMargin: 20,
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  columns: [
                    const DataColumn(label: _Th('Category Name')),
                    const DataColumn(label: _Th('Code')),
                    if (canManage) const DataColumn(label: _Th('Actions')),
                  ],
                  rows: [
                    for (final c in _categories)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              c.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          DataCell(Text(c.code ?? '—')),
                          if (canManage)
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () async {
                                      final ok = await CategoryFormDialog.show(
                                        context,
                                        existing: c,
                                      );
                                      if (ok) await _loadAll();
                                    },
                                    child: const Text('Edit'),
                                  ),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: ScwmsColors.error,
                                    ),
                                    onPressed: () async {
                                      final yes =
                                          await ConfirmActionDialog.show(
                                            context,
                                            title: 'Delete Category',
                                            message:
                                                'Delete category "${c.name}"?',
                                            confirmLabel: 'Delete',
                                            destructive: true,
                                          );
                                      if (!yes) return;
                                      try {
                                        await ref
                                            .read(catalogRepositoryProvider)
                                            .deleteCategory(c.id);
                                        await _loadAll();
                                      } on ApiFailure catch (e) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(content: Text(e.message)),
                                          );
                                        }
                                      }
                                    },
                                    child: const Text('Delete'),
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

  Widget _buildUnitsCard(bool canManage) {
    return SectionCard(
      title: 'Units of Measure (${_units.length})',
      child:
          _units.isEmpty
              ? const EmptyStateBox(message: 'No units defined.')
              : EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowHeight: 46,
                  dataRowMinHeight: 50,
                  dataRowMaxHeight: 56,
                  horizontalMargin: 20,
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  columns: [
                    const DataColumn(label: _Th('Unit Name')),
                    const DataColumn(label: _Th('Code')),
                    const DataColumn(label: _Th('Decimal Scale')),
                    if (canManage) const DataColumn(label: _Th('Actions')),
                  ],
                  rows: [
                    for (final u in _units)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              u.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          DataCell(Text(u.code)),
                          DataCell(Text('${u.quantityScale}')),
                          if (canManage)
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () async {
                                      final ok = await UnitFormDialog.show(
                                        context,
                                        existing: u,
                                      );
                                      if (ok) await _loadAll();
                                    },
                                    child: const Text('Edit'),
                                  ),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: ScwmsColors.error,
                                    ),
                                    onPressed: () async {
                                      final yes =
                                          await ConfirmActionDialog.show(
                                            context,
                                            title: 'Delete Unit',
                                            message: 'Delete unit "${u.name}"?',
                                            confirmLabel: 'Delete',
                                            destructive: true,
                                          );
                                      if (!yes) return;
                                      try {
                                        await ref
                                            .read(catalogRepositoryProvider)
                                            .deleteUnit(u.id);
                                        await _loadAll();
                                      } on ApiFailure catch (e) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(content: Text(e.message)),
                                          );
                                        }
                                      }
                                    },
                                    child: const Text('Delete'),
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
}

class _TabLink extends StatelessWidget {
  const _TabLink(this.label, this.selected, this.onTap);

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

class _Th extends StatelessWidget {
  const _Th(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: ScwmsColors.textSecondary,
      ),
    );
  }
}
