import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../catalog/data/catalog_models.dart';
import '../data/supplier_repository.dart';

/// S05-Dialog — Add / Edit Supplier Dialog (strictly ACTIVE/INACTIVE per backend).
class SupplierFormDialog extends ConsumerStatefulWidget {
  const SupplierFormDialog({super.key, this.existing});

  final SupplierItem? existing;

  static Future<bool> show(
    BuildContext context, {
    SupplierItem? existing,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SupplierFormDialog(existing: existing),
    );
    return res == true;
  }

  @override
  ConsumerState<SupplierFormDialog> createState() => _SupplierFormDialogState();
}

class _SupplierFormDialogState extends ConsumerState<SupplierFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _contactCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _notesCtrl;
  late String _status;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _contactCtrl = TextEditingController(text: e?.contactPerson ?? '');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _status = e?.status ?? 'ACTIVE';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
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
          .read(supplierRepositoryProvider)
          .saveSupplier(
            id: widget.existing?.id,
            expectedVersion: widget.existing?.version,
            name: _nameCtrl.text,
            contactPerson: _contactCtrl.text,
            email: _emailCtrl.text,
            phone: _phoneCtrl.text,
            status: _status,
            address: _addressCtrl.text,
            notes: _notesCtrl.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(
          () =>
              _error =
                  e.isConflict
                      ? 'Version conflict (409): ${e.message} Close this dialog, refresh suppliers, and try again.'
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
        constraints: const BoxConstraints(maxWidth: 540),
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
                          widget.existing == null
                              ? 'Add New Supplier'
                              : 'Edit Supplier',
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
                  _Field(
                    'Supplier Name',
                    required: true,
                    child: TextFormField(
                      controller: _nameCtrl,
                      validator:
                          (v) =>
                              (v == null || v.trim().isEmpty)
                                  ? 'Supplier name is required'
                                  : null,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Field(
                          'Contact Person',
                          required: true,
                          child: TextFormField(
                            controller: _contactCtrl,
                            validator:
                                (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Required'
                                        : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _Field(
                          'Status',
                          child: DropdownButtonFormField<String>(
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
                  Row(
                    children: [
                      Expanded(
                        child: _Field(
                          'Email',
                          required: true,
                          child: TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) {
                              final val = (v ?? '').trim();
                              if (val.isEmpty || !val.contains('@')) {
                                return 'Valid email required';
                              }
                              return null;
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _Field(
                          'Phone',
                          required: true,
                          child: TextFormField(
                            controller: _phoneCtrl,
                            validator:
                                (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Phone is required'
                                        : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Field(
                    'Address',
                    child: TextFormField(controller: _addressCtrl),
                  ),
                  const SizedBox(height: 14),
                  _Field(
                    'Notes',
                    child: TextFormField(controller: _notesCtrl, maxLines: 2),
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
                        child: Text(
                          widget.existing == null
                              ? 'Save Supplier'
                              : 'Save Changes',
                        ),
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

class SupplierOfferDialog extends ConsumerStatefulWidget {
  const SupplierOfferDialog({
    super.key,
    required this.supplierId,
    required this.products,
    this.existing,
  });

  final String supplierId;
  final List<ProductItem> products;
  final ProductSupplierOffer? existing;

  static Future<bool> show(
    BuildContext context, {
    required String supplierId,
    required List<ProductItem> products,
    ProductSupplierOffer? existing,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => SupplierOfferDialog(
            supplierId: supplierId,
            products: products,
            existing: existing,
          ),
    );
    return res == true;
  }

  @override
  ConsumerState<SupplierOfferDialog> createState() =>
      _SupplierOfferDialogState();
}

class _SupplierOfferDialogState extends ConsumerState<SupplierOfferDialog> {
  final _formKey = GlobalKey<FormState>();
  String? _productId;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _leadCtrl;
  late String _currency;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _productId =
        widget.existing?.productId ??
        (widget.products.isNotEmpty ? widget.products.first.id : null);
    _priceCtrl = TextEditingController(text: widget.existing?.unitPrice ?? '');
    _leadCtrl = TextEditingController(
      text: '${widget.existing?.leadTimeDays ?? 5}',
    );
    _currency = widget.existing?.currency ?? 'USD';
  }

  @override
  void dispose() {
    _priceCtrl.dispose();
    _leadCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _productId == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(supplierRepositoryProvider)
          .saveOffer(
            supplierId: widget.supplierId,
            linkId: widget.existing?.id,
            productId: _productId!,
            unitPrice: _priceCtrl.text,
            currency: _currency,
            leadTimeDays: int.tryParse(_leadCtrl.text.trim()) ?? 0,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(
          () =>
              _error =
                  e.isConflict
                      ? 'Version conflict (409): ${e.message} Close this dialog, refresh suppliers, and try again.'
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
        constraints: const BoxConstraints(maxWidth: 460),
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
                  widget.existing == null
                      ? 'Link Product to Supplier'
                      : 'Edit Supplier Offer',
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
                _Field(
                  'Product',
                  required: true,
                  child: DropdownButtonFormField<String>(
                    value: _productId,
                    items: [
                      for (final p in widget.products)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text('${p.sku} — ${p.name}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _productId = v),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _Field(
                        'Unit Cost',
                        required: true,
                        child: TextFormField(
                          controller: _priceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) {
                            final d = double.tryParse((v ?? '').trim());
                            if (d == null || d < 0) return 'Valid cost';
                            return null;
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _Field(
                        'Currency',
                        required: true,
                        child: DropdownButtonFormField<String>(
                          value: _currency,
                          items: const [
                            DropdownMenuItem(value: 'USD', child: Text('USD')),
                            DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                            DropdownMenuItem(value: 'ILS', child: Text('ILS')),
                          ],
                          onChanged:
                              (v) => setState(() => _currency = v ?? 'USD'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _Field(
                  'Lead Time (Days)',
                  required: true,
                  child: TextFormField(
                    controller: _leadCtrl,
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 0 || n > 3650) {
                        return '0–3650 days';
                      }
                      return null;
                    },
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
                      child: const Text('Save Offer'),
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

class _Field extends StatelessWidget {
  const _Field(this.label, {required this.child, this.required = false});

  final String label;
  final Widget child;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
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
      ],
    );
  }
}
