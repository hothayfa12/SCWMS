import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../data/customer_repository.dart';

class _AddressRowCtrl {
  _AddressRowCtrl({CustomerAddressItem? item})
    : id = item?.id,
      labelCtrl = TextEditingController(text: item?.label ?? 'Main'),
      addrCtrl = TextEditingController(text: item?.address ?? ''),
      cityCtrl = TextEditingController(text: item?.city ?? ''),
      countryCtrl = TextEditingController(text: item?.country ?? '');

  final String? id;
  final TextEditingController labelCtrl;
  final TextEditingController addrCtrl;
  final TextEditingController cityCtrl;
  final TextEditingController countryCtrl;

  void dispose() {
    labelCtrl.dispose();
    addrCtrl.dispose();
    cityCtrl.dispose();
    countryCtrl.dispose();
  }
}

/// S15-Dialog — Add / Edit Customer Dialog (with multi-address support).
class CustomerFormDialog extends ConsumerStatefulWidget {
  const CustomerFormDialog({super.key, this.existing});

  final CustomerItem? existing;

  static Future<bool> show(
    BuildContext context, {
    CustomerItem? existing,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CustomerFormDialog(existing: existing),
    );
    return res == true;
  }

  @override
  ConsumerState<CustomerFormDialog> createState() => _CustomerFormDialogState();
}

class _CustomerFormDialogState extends ConsumerState<CustomerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _contactCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _notesCtrl;
  late String _status;
  final List<_AddressRowCtrl> _addresses = [];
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
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _status = e?.status ?? 'ACTIVE';
    if (e != null && e.addresses.isNotEmpty) {
      for (final a in e.addresses) {
        _addresses.add(_AddressRowCtrl(item: a));
      }
    } else {
      _addresses.add(_AddressRowCtrl());
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    for (final a in _addresses) {
      a.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final parsedAddresses = <CustomerAddressItem>[];
    for (final a in _addresses) {
      if (a.addrCtrl.text.trim().isEmpty) {
        setState(
          () => _error = 'Every delivery address requires a street line.',
        );
        return;
      }
      parsedAddresses.add(
        CustomerAddressItem(
          id: a.id,
          label: a.labelCtrl.text.trim(),
          address: a.addrCtrl.text.trim(),
          city: a.cityCtrl.text.trim(),
          country: a.countryCtrl.text.trim(),
        ),
      );
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(customerRepositoryProvider)
          .saveCustomer(
            id: widget.existing?.id,
            expectedVersion: widget.existing?.version,
            name: _nameCtrl.text,
            contactPerson: _contactCtrl.text,
            email: _emailCtrl.text,
            phone: _phoneCtrl.text,
            status: _status,
            addresses: parsedAddresses,
            notes: _notesCtrl.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(
          () =>
              _error =
                  e.isConflict
                      ? 'Version conflict (409): ${e.message} Close this dialog, refresh customers, and try again.'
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
        constraints: const BoxConstraints(maxWidth: 580),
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
                              ? 'Add New Customer'
                              : 'Edit Customer',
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
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Customer Name *',
                    ),
                    validator:
                        (v) =>
                            (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _contactCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Contact Person *',
                          ),
                          validator:
                              (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Required'
                                      : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _status,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                          ),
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
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _emailCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Email *',
                          ),
                          validator:
                              (v) =>
                                  (v == null || !v.contains('@'))
                                      ? 'Valid email required'
                                      : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _phoneCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Phone *',
                          ),
                          validator:
                              (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Required'
                                      : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Delivery Addresses *',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextButton.icon(
                        onPressed:
                            () => setState(
                              () => _addresses.add(_AddressRowCtrl()),
                            ),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Address'),
                      ),
                    ],
                  ),
                  for (int i = 0; i < _addresses.length; i++) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: ScwmsColors.borderOf(context),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 110,
                                child: TextFormField(
                                  controller: _addresses[i].labelCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Label',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: _addresses[i].addrCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Street / Building *',
                                  ),
                                ),
                              ),
                              if (_addresses.length > 1)
                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      _addresses.removeAt(i).dispose();
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: ScwmsColors.error,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _addresses[i].cityCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'City',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: _addresses[i].countryCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Country',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                  const SizedBox(height: 20),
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
                              ? 'Save Customer'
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
