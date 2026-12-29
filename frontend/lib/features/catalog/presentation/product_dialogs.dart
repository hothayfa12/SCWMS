import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../data/catalog_models.dart';
import '../data/catalog_repository.dart';

/// S03-Dialog — Add / Edit Product Dialog.
class ProductFormDialog extends ConsumerStatefulWidget {
  const ProductFormDialog({
    super.key,
    required this.categories,
    required this.units,
    this.existing,
  });

  final List<CategoryItem> categories;
  final List<UnitItem> units;
  final ProductItem? existing;

  static Future<bool> show(
    BuildContext context, {
    required List<CategoryItem> categories,
    required List<UnitItem> units,
    ProductItem? existing,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => ProductFormDialog(
            categories: categories,
            units: units,
            existing: existing,
          ),
    );
    return res == true;
  }

  @override
  ConsumerState<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends ConsumerState<ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _skuCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _thresholdCtrl;
  late final TextEditingController _descCtrl;
  late String _status;
  String? _categoryId;
  String? _unitId;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _skuCtrl = TextEditingController(text: e?.sku ?? '');
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _priceCtrl = TextEditingController(text: e?.salePrice ?? '');
    _thresholdCtrl = TextEditingController(text: e?.lowStockThreshold ?? '0');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _status = e?.status ?? 'ACTIVE';
    _categoryId =
        e?.categoryId ??
        (widget.categories.isNotEmpty ? widget.categories.first.id : null);
    _unitId =
        e?.unitId ?? (widget.units.isNotEmpty ? widget.units.first.id : null);
  }

  @override
  void dispose() {
    _skuCtrl.dispose();
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _thresholdCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null || _unitId == null) {
      setState(() => _error = 'Category and Unit of Measure are required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(catalogRepositoryProvider);
      if (_isEdit) {
        await repo.updateProduct(
          id: widget.existing!.id,
          expectedVersion: widget.existing!.version,
          sku: _skuCtrl.text,
          name: _nameCtrl.text,
          categoryId: _categoryId!,
          unitId: _unitId!,
          salePrice: _priceCtrl.text,
          status: _status,
          lowStockThreshold: _thresholdCtrl.text,
          description: _descCtrl.text,
        );
      } else {
        await repo.createProduct(
          sku: _skuCtrl.text,
          name: _nameCtrl.text,
          categoryId: _categoryId!,
          unitId: _unitId!,
          salePrice: _priceCtrl.text,
          status: _status,
          lowStockThreshold: _thresholdCtrl.text,
          description: _descCtrl.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(
          () =>
              _error =
                  e.isConflict
                      ? 'Version conflict (409): ${e.message} Close this dialog, refresh products, and try again.'
                      : e.message,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ScwmsColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ScwmsColors.borderOf(context)),
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isEdit ? 'Edit Product' : 'Add New Product',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed:
                            _saving ? null : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ScwmsColors.errorBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: ScwmsColors.errorFg,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _LabeledField(
                          label: 'SKU',
                          required: true,
                          child: TextFormField(
                            controller: _skuCtrl,
                            decoration: const InputDecoration(
                              hintText: 'e.g., SKU-1045',
                            ),
                            validator:
                                (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'SKU is required'
                                        : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _LabeledField(
                          label: 'Status',
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _status,
                            items: const [
                              DropdownMenuItem(
                                value: 'ACTIVE',
                                child: Text('Active'),
                              ),
                              DropdownMenuItem(
                                value: 'INACTIVE',
                                child: Text('Inactive'),
                              ),
                            ],
                            onChanged:
                                (v) => setState(() => _status = v ?? 'ACTIVE'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: 'Product Name',
                    required: true,
                    child: TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'e.g., Dell UltraSharp 27 Monitor',
                      ),
                      validator:
                          (v) =>
                              (v == null || v.trim().isEmpty)
                                  ? 'Product name is required'
                                  : null,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _LabeledField(
                          label: 'Category',
                          required: true,
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _categoryId,
                            items: [
                              for (final c in widget.categories)
                                DropdownMenuItem(
                                  value: c.id,
                                  child: Text(
                                    c.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() => _categoryId = v),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _LabeledField(
                          label: 'Unit of Measure',
                          required: true,
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _unitId,
                            items: [
                              for (final u in widget.units)
                                DropdownMenuItem(
                                  value: u.id,
                                  child: Text(
                                    '${u.name} (${u.code})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() => _unitId = v),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _LabeledField(
                          label: 'Sale Price (USD)',
                          required: true,
                          child: TextFormField(
                            controller: _priceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              prefixText: '\$ ',
                              hintText: '340.00',
                            ),
                            validator: (v) {
                              final val = double.tryParse((v ?? '').trim());
                              if (val == null || val < 0) {
                                return 'Enter valid price';
                              }
                              return null;
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _LabeledField(
                          label: 'Low-Stock Threshold',
                          helper: 'Triggers alert when available falls below',
                          child: TextFormField(
                            controller: _thresholdCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(hintText: '15'),
                            validator: (v) {
                              final val = double.tryParse((v ?? '').trim());
                              if (val == null || val < 0) {
                                return 'Enter non-negative qty';
                              }
                              return null;
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: 'Description',
                    child: TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Enter concise product specifications...',
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed:
                            _saving ? null : () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: Text(_isEdit ? 'Save Changes' : 'Save Product'),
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
  }
}

class CategoryFormDialog extends ConsumerStatefulWidget {
  const CategoryFormDialog({super.key, this.existing});

  final CategoryItem? existing;

  static Future<bool> show(
    BuildContext context, {
    CategoryItem? existing,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CategoryFormDialog(existing: existing),
    );
    return res == true;
  }

  @override
  ConsumerState<CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends ConsumerState<CategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _codeCtrl = TextEditingController(text: widget.existing?.code ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(catalogRepositoryProvider)
          .saveCategory(
            id: widget.existing?.id,
            name: _nameCtrl.text,
            code: _codeCtrl.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(
          () =>
              _error =
                  e.isConflict
                      ? 'Version conflict (409): ${e.message} Close this dialog, refresh products, and try again.'
                      : e.message,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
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
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.existing == null ? 'Add Category' : 'Edit Category',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: ScwmsColors.errorFg,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _LabeledField(
                  label: 'Category Name',
                  required: true,
                  child: TextFormField(
                    controller: _nameCtrl,
                    validator:
                        (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Name is required'
                                : null,
                  ),
                ),
                const SizedBox(height: 14),
                _LabeledField(
                  label: 'Code (Optional)',
                  child: TextFormField(
                    controller: _codeCtrl,
                    decoration: const InputDecoration(hintText: 'e.g., ELC'),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: const Text('Save Category'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class UnitFormDialog extends ConsumerStatefulWidget {
  const UnitFormDialog({super.key, this.existing});

  final UnitItem? existing;

  static Future<bool> show(BuildContext context, {UnitItem? existing}) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UnitFormDialog(existing: existing),
    );
    return res == true;
  }

  @override
  ConsumerState<UnitFormDialog> createState() => _UnitFormDialogState();
}

class _UnitFormDialogState extends ConsumerState<UnitFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late int _scale;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _codeCtrl = TextEditingController(text: widget.existing?.code ?? '');
    _scale = widget.existing?.quantityScale ?? 0;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(catalogRepositoryProvider)
          .saveUnit(
            id: widget.existing?.id,
            name: _nameCtrl.text,
            code: _codeCtrl.text,
            quantityScale: _scale,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(
          () =>
              _error =
                  e.isConflict
                      ? 'Version conflict (409): ${e.message} Close this dialog, refresh products, and try again.'
                      : e.message,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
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
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.existing == null ? 'Add Unit' : 'Edit Unit',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: ScwmsColors.errorFg,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _LabeledField(
                  label: 'Unit Name',
                  required: true,
                  child: TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(hintText: 'e.g., Piece'),
                    validator:
                        (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Name is required'
                                : null,
                  ),
                ),
                const SizedBox(height: 14),
                _LabeledField(
                  label: 'Unit Code',
                  required: true,
                  child: TextFormField(
                    controller: _codeCtrl,
                    decoration: const InputDecoration(hintText: 'e.g., PCS'),
                    validator:
                        (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Code is required'
                                : null,
                  ),
                ),
                const SizedBox(height: 14),
                _LabeledField(
                  label: 'Quantity Decimal Scale',
                  child: DropdownButtonFormField<int>(
                    value: _scale,
                    items: const [
                      DropdownMenuItem(
                        value: 0,
                        child: Text('0 (Whole units)'),
                      ),
                      DropdownMenuItem(value: 1, child: Text('1 decimal')),
                      DropdownMenuItem(value: 2, child: Text('2 decimals')),
                      DropdownMenuItem(value: 3, child: Text('3 decimals')),
                    ],
                    onChanged: (v) => setState(() => _scale = v ?? 0),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: const Text('Save Unit'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.child,
    this.required = false,
    this.helper,
  });

  final String label;
  final Widget child;
  final bool required;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (required)
              const Text(
                ' *',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ScwmsColors.error,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        child,
        if (helper != null) ...[
          const SizedBox(height: 4),
          Text(
            helper!,
            style: const TextStyle(
              fontSize: 11.5,
              color: ScwmsColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
