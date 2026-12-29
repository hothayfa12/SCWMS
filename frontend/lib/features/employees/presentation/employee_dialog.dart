import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../warehouses/data/warehouse_repository.dart';
import '../data/employee_repository.dart';

/// S23-Dialog — Create / Edit Employee Dialog.
class EmployeeFormDialog extends ConsumerStatefulWidget {
  const EmployeeFormDialog({
    super.key,
    this.existing,
    required this.warehouses,
  });

  final UserProfile? existing;
  final List<WarehouseItem> warehouses;

  static Future<bool> show(
    BuildContext context, {
    UserProfile? existing,
    required List<WarehouseItem> warehouses,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => EmployeeFormDialog(existing: existing, warehouses: warehouses),
    );
    return result == true;
  }

  @override
  ConsumerState<EmployeeFormDialog> createState() => _EmployeeFormDialogState();
}

class _EmployeeFormDialogState extends ConsumerState<EmployeeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  final _passwordCtrl = TextEditingController();

  late String _role;
  late String _status;
  late Set<String> _selectedWarehouses;
  bool _saving = false;
  ApiFailure? _error;
  String? _warehouseError;

  bool get _isEdit => widget.existing != null;
  bool get _requiresWarehouse => _role == 'WO' && _status == 'ACTIVE';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.fullName ?? '');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _role = e?.role.apiValue ?? 'WO';
    _status = e?.status ?? 'ACTIVE';
    _selectedWarehouses = Set<String>.from(e?.warehouseIds ?? const []);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final formValid = _formKey.currentState!.validate();
    final missingWarehouse = _requiresWarehouse && _selectedWarehouses.isEmpty;
    if (missingWarehouse) {
      setState(() {
        _warehouseError =
            'Active Warehouse Officers must have at least one assigned warehouse.';
      });
    } else if (_warehouseError != null) {
      setState(() => _warehouseError = null);
    }
    if (!formValid || missingWarehouse) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(employeeRepositoryProvider);
      if (_isEdit) {
        await repo.updateEmployee(
          id: widget.existing!.id,
          expectedVersion: widget.existing!.version,
          fullName: _nameCtrl.text,
          email: _emailCtrl.text,
          role: _role,
          status: _status,
          warehouseIds: _selectedWarehouses.toList(),
        );
      } else {
        await repo.createEmployee(
          fullName: _nameCtrl.text,
          email: _emailCtrl.text,
          role: _role,
          status: _status,
          initialPassword: _passwordCtrl.text,
          warehouseIds: _selectedWarehouses.toList(),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error =
              e.isConflict
                  ? ApiFailure(
                    statusCode: e.statusCode,
                    code: e.code,
                    message:
                        '${e.message} Close this dialog, reload employees, and retry.',
                  )
                  : e;
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Edit Employee' : 'Add Employee'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  ErrorStateBanner(
                    message: _error!.message,
                    code: _error!.code,
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name *'),
                  validator:
                      (v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Full name is required'
                              : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Email Address *',
                  ),
                  validator:
                      (v) =>
                          (v == null || !v.contains('@'))
                              ? 'Valid email is required'
                              : null,
                ),
                if (!_isEdit) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Initial Password (min 12 chars) *',
                      helperText:
                          'Employee will be required to change password on first login.',
                    ),
                    validator:
                        (v) =>
                            (v == null || v.length < 12)
                                ? 'Password must be at least 12 characters'
                                : null,
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _role,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Role *'),
                        items: const [
                          DropdownMenuItem(
                            value: 'ADMIN',
                            child: Text('Administrator'),
                          ),
                          DropdownMenuItem(
                            value: 'PO',
                            child: Text('Procurement Officer'),
                          ),
                          DropdownMenuItem(
                            value: 'WO',
                            child: Text('Warehouse Officer'),
                          ),
                          DropdownMenuItem(
                            value: 'SO',
                            child: Text('Sales Officer'),
                          ),
                        ],
                        onChanged:
                            (v) => setState(() {
                              _role = v ?? _role;
                              if (!_requiresWarehouse) _warehouseError = null;
                            }),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _status,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Status *',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'ACTIVE',
                            child: Text('Active'),
                          ),
                          DropdownMenuItem(
                            value: 'INACTIVE',
                            child: Text('Disabled'),
                          ),
                        ],
                        onChanged:
                            (v) => setState(() {
                              _status = v ?? _status;
                              if (!_requiresWarehouse) _warehouseError = null;
                            }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _requiresWarehouse
                      ? 'Assigned Warehouses * (Required for Active Warehouse Officer)'
                      : 'Assigned Warehouses',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                if (widget.warehouses.isEmpty)
                  const Text(
                    'No active warehouses available.',
                    style: TextStyle(
                      fontSize: 12,
                      color: ScwmsColors.textSecondary,
                    ),
                  )
                else
                  Container(
                    constraints: const BoxConstraints(maxHeight: 160),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color:
                            _warehouseError != null
                                ? ScwmsColors.error
                                : ScwmsColors.borderOf(context),
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final w in widget.warehouses)
                          CheckboxListTile(
                            dense: true,
                            value: _selectedWarehouses.contains(w.id),
                            title: Text('${w.code} — ${w.name}'),
                            onChanged: (checked) {
                              setState(() {
                                if (checked == true) {
                                  _selectedWarehouses.add(w.id);
                                  _warehouseError = null;
                                } else {
                                  _selectedWarehouses.remove(w.id);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                if (_warehouseError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _warehouseError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ScwmsColors.errorFg,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save Employee'),
        ),
      ],
    );
  }
}
