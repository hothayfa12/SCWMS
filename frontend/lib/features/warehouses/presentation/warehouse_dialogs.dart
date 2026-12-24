import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../data/warehouse_repository.dart';

class WarehouseFormDialog extends ConsumerStatefulWidget {
  const WarehouseFormDialog({super.key, this.existing});

  final WarehouseItem? existing;

  static Future<bool> show(
    BuildContext context, {
    WarehouseItem? existing,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => WarehouseFormDialog(existing: existing),
    );
    return res == true;
  }

  @override
  ConsumerState<WarehouseFormDialog> createState() =>
      _WarehouseFormDialogState();
}

class _WarehouseFormDialogState extends ConsumerState<WarehouseFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _addressCtrl;
  late String _status;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _codeCtrl = TextEditingController(text: e?.code ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _status = e?.status ?? 'ACTIVE';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _addressCtrl.dispose();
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
          .read(warehouseRepositoryProvider)
          .saveWarehouse(
            id: widget.existing?.id,
            expectedVersion: widget.existing?.version,
            name: _nameCtrl.text,
            address: _addressCtrl.text,
            status: _status,
            code: _codeCtrl.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(
          () =>
              _error =
                  e.isConflict
                      ? 'Version conflict (409): ${e.message} Close this dialog, refresh warehouses, and try again.'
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
        constraints: const BoxConstraints(maxWidth: 480),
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
                  widget.existing == null ? 'Add Warehouse' : 'Edit Warehouse',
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
                const Text(
                  'Warehouse Name *',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameCtrl,
                  validator:
                      (v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Name is required'
                              : null,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Code',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _codeCtrl,
                            decoration: const InputDecoration(
                              hintText: 'e.g., WH-005',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Status',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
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
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Address *',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _addressCtrl,
                  maxLines: 2,
                  validator:
                      (v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Address is required'
                              : null,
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
                      child: const Text('Save Warehouse'),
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

/// S11-Dialog — Assign Employee to Warehouse Dialog (`PUT /employees/{id}/warehouses`).
class AssignEmployeeDialog extends ConsumerStatefulWidget {
  const AssignEmployeeDialog({
    super.key,
    required this.warehouse,
    required this.allWarehouses,
    required this.employees,
  });

  final WarehouseItem warehouse;
  final List<WarehouseItem> allWarehouses;
  final List<UserProfile> employees;

  static Future<bool> show(
    BuildContext context, {
    required WarehouseItem warehouse,
    required List<WarehouseItem> allWarehouses,
    required List<UserProfile> employees,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => AssignEmployeeDialog(
            warehouse: warehouse,
            allWarehouses: allWarehouses,
            employees: employees,
          ),
    );
    return res == true;
  }

  @override
  ConsumerState<AssignEmployeeDialog> createState() =>
      _AssignEmployeeDialogState();
}

class _AssignEmployeeDialogState extends ConsumerState<AssignEmployeeDialog> {
  UserProfile? _selectedEmployee;
  late Set<String> _selectedWarehouseIds;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedEmployee =
        widget.employees.isNotEmpty ? widget.employees.first : null;
    _syncWarehouses();
  }

  void _syncWarehouses() {
    _selectedWarehouseIds = {
      ...?_selectedEmployee?.warehouseIds,
      widget.warehouse.id,
    };
  }

  Future<void> _save() async {
    final emp = _selectedEmployee;
    if (emp == null) return;
    if (emp.role == UserRole.wo &&
        emp.status == 'ACTIVE' &&
        _selectedWarehouseIds.isEmpty) {
      setState(
        () =>
            _error =
                'Active Warehouse Officers must have at least one assigned warehouse.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(warehouseRepositoryProvider)
          .assignEmployeeWarehouses(
            employeeId: emp.id,
            warehouseIds: _selectedWarehouseIds.toList(),
            expectedVersion: emp.version,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(
          () =>
              _error =
                  e.isConflict
                      ? 'Version conflict (409): ${e.message} Close this dialog, refresh warehouses, and try again.'
                      : e.message,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final emp = _selectedEmployee;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ScwmsColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ScwmsColors.borderOf(context)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Assign Employee to ${widget.warehouse.name}',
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
                Text(
                  _error!,
                  style: const TextStyle(
                    color: ScwmsColors.errorFg,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Select Employee *',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                isExpanded: true,
                value: emp?.id,
                items: [
                  for (final e in widget.employees)
                    DropdownMenuItem(
                      value: e.id,
                      child: Text(
                        '${e.fullName} (${e.email})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) {
                  setState(() {
                    _selectedEmployee = widget.employees.firstWhere(
                      (e) => e.id == id,
                    );
                    _syncWarehouses();
                  });
                },
              ),
              if (emp != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: ScwmsColors.background,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ScwmsColors.borderOf(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Role',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ScwmsColors.primaryTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              emp.role.displayLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: ScwmsColors.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Employees can be assigned multiple warehouses.',
                        style: TextStyle(
                          fontSize: 12,
                          color: ScwmsColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Warehouse Scope *',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ScwmsColors.borderOf(context)),
                ),
                child: Column(
                  children: [
                    for (final w in widget.allWarehouses)
                      CheckboxListTile(
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _selectedWarehouseIds.contains(w.id),
                        title: Text(
                          '${w.name} — ${w.address}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              _selectedWarehouseIds.add(w.id);
                            } else {
                              _selectedWarehouseIds.remove(w.id);
                            }
                          });
                        },
                      ),
                  ],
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
                    onPressed: _saving || emp == null ? null : _save,
                    child: const Text('Save Assignment'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
