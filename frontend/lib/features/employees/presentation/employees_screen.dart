import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/paginated_result.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/confirm_and_pagination.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../warehouses/data/warehouse_repository.dart';
import '../data/employee_repository.dart';
import 'employee_dialog.dart';

/// S23 — Employees Management Screen (ADMIN only).
class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  final _searchCtrl = TextEditingController();
  String _role = '';
  String _status = '';
  String _sort = '';
  int _page = 0;

  bool _loading = true;
  ApiFailure? _error;
  PaginatedResult<UserProfile>? _data;
  List<WarehouseItem> _warehouses = const [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final wh = await ref
          .read(warehouseRepositoryProvider)
          .listWarehouses(size: 100, status: 'ACTIVE');
      if (mounted) setState(() => _warehouses = wh.items);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final pageSize =
        ref.read(authControllerProvider).preferences?.pageSize ?? 20;
    try {
      final res = await ref
          .read(employeeRepositoryProvider)
          .listEmployees(
            page: _page,
            size: pageSize,
            q: _searchCtrl.text,
            role: _role.isEmpty ? null : _role,
            status: _status.isEmpty ? null : _status,
            sort: _sort.isEmpty ? null : _sort,
          );
      if (!mounted) return;
      setState(() {
        _data = res;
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

  Future<void> _disableEmployee(UserProfile emp) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String? localErr;
        return StatefulBuilder(
          builder:
              (ctx, setLocal) => AlertDialog(
                title: Text('Disable ${emp.fullName}'),
                content: SizedBox(
                  width: 400,
                  child: TextField(
                    controller: reasonCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Disable Reason *',
                      errorText: localErr,
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ScwmsColors.errorFg,
                    ),
                    onPressed: () {
                      if (reasonCtrl.text.trim().isEmpty) {
                        setLocal(() => localErr = 'Reason is required.');
                        return;
                      }
                      Navigator.of(ctx).pop(reasonCtrl.text.trim());
                    },
                    child: const Text('Disable Account'),
                  ),
                ],
              ),
        );
      },
    );
    reasonCtrl.dispose();
    if (reason == null || !mounted) return;

    try {
      await ref
          .read(employeeRepositoryProvider)
          .disableEmployee(
            id: emp.id,
            expectedVersion: emp.version,
            reason: reason,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Disabled account for ${emp.fullName}.')),
      );
      await _load();
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _enableEmployee(UserProfile emp) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text('Enable ${emp.fullName}'),
            content: Text(
              'Restore ACTIVE status for ${emp.fullName} (${emp.email})?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Enable Account'),
              ),
            ],
          ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref
          .read(employeeRepositoryProvider)
          .updateEmployee(
            id: emp.id,
            expectedVersion: emp.version,
            fullName: emp.fullName,
            email: emp.email,
            role: emp.role.apiValue,
            status: 'ACTIVE',
            warehouseIds: emp.warehouseIds,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Re-enabled account for ${emp.fullName}.')),
      );
      await _load();
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  BadgeTone _roleTone(UserRole role) {
    return switch (role) {
      UserRole.admin => BadgeTone.neutral,
      UserRole.po => BadgeTone.indigo,
      UserRole.wo => BadgeTone.blue,
      UserRole.so => BadgeTone.purple,
    };
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.watch(authControllerProvider).user?.id;
    final items = _data?.items ?? const <UserProfile>[];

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
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Employees',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage employee accounts, fixed system roles, and assigned warehouse scopes.',
                    style: TextStyle(
                      fontSize: 14,
                      color: ScwmsColors.textSecondary,
                    ),
                  ),
                ],
              ),
              ElevatedButton(
                onPressed: () async {
                  final ok = await EmployeeFormDialog.show(
                    context,
                    warehouses: _warehouses,
                  );
                  if (ok) await _load();
                },
                child: const Text('+ Add Employee'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            ErrorStateBanner(
              message: _error!.message,
              code: _error!.code,
              onRetry: _load,
            ),
            const SizedBox(height: 16),
          ],
          Container(
            decoration: BoxDecoration(
              color: ScwmsColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ScwmsColors.borderOf(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 280,
                        child: TextField(
                          controller: _searchCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Search by employee name or email...',
                            prefixIcon: Icon(Icons.search, size: 18),
                          ),
                          onSubmitted: (_) {
                            _page = 0;
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 190,
                        child: DropdownButtonFormField<String>(
                          value: _role,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Role'),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All Roles'),
                            ),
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
                          onChanged: (v) {
                            setState(() {
                              _role = v ?? '';
                              _page = 0;
                            });
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 160,
                        child: DropdownButtonFormField<String>(
                          value: _status,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All Statuses'),
                            ),
                            DropdownMenuItem(
                              value: 'ACTIVE',
                              child: Text('Active'),
                            ),
                            DropdownMenuItem(
                              value: 'INACTIVE',
                              child: Text('Disabled'),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _status = v ?? '';
                              _page = 0;
                            });
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 175,
                        child: DropdownButtonFormField<String>(
                          value: _sort,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Sort'),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('Newest First'),
                            ),
                            DropdownMenuItem(
                              value: 'fullName,asc',
                              child: Text('Name (A-Z)'),
                            ),
                            DropdownMenuItem(
                              value: 'fullName,desc',
                              child: Text('Name (Z-A)'),
                            ),
                            DropdownMenuItem(
                              value: 'role,asc',
                              child: Text('Role (A-Z)'),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _sort = v ?? '';
                              _page = 0;
                            });
                            _load();
                          },
                        ),
                      ),
                      Text(
                        '${_data?.totalElements ?? items.length} employees',
                        style: const TextStyle(
                          fontSize: 13,
                          color: ScwmsColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (items.isEmpty)
                  const EmptyStateBox(message: 'No employees found.')
                else
                  EnterpriseTableContainer(
                    minWidth: 0,
                    child: DataTable(
                      headingRowHeight: 46,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 58,
                      horizontalMargin: 12,
                      columnSpacing: 12,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: const [
                        DataColumn(label: Text('EMPLOYEE NAME')),
                        DataColumn(label: Text('EMAIL')),
                        DataColumn(label: Text('ROLE')),
                        DataColumn(label: Text('ASSIGNED WAREHOUSES')),
                        DataColumn(label: Text('STATUS')),
                        DataColumn(label: Text('ACTIONS')),
                      ],
                      rows: [
                        for (final e in items)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  e.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(Text(e.email)),
                              DataCell(
                                StatusBadge(
                                  label: e.role.displayLabel,
                                  tone: _roleTone(e.role),
                                ),
                              ),
                              DataCell(
                                Text(
                                  e.role == UserRole.admin
                                      ? 'All Warehouses'
                                      : e.warehouses.isEmpty
                                      ? 'Unassigned'
                                      : e.warehouses
                                          .map((w) => w.name)
                                          .join(', '),
                                ),
                              ),
                              DataCell(StatusBadge.fromStatus(e.status)),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(
                                      onPressed: () async {
                                        final ok =
                                            await EmployeeFormDialog.show(
                                              context,
                                              existing: e,
                                              warehouses: _warehouses,
                                            );
                                        if (ok) await _load();
                                      },
                                      child: const Text('Edit'),
                                    ),
                                    if (e.id != currentUserId &&
                                        e.status == 'ACTIVE')
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor: ScwmsColors.errorFg,
                                        ),
                                        onPressed: () => _disableEmployee(e),
                                        child: const Text('Disable'),
                                      )
                                    else if (e.id != currentUserId &&
                                        e.status != 'ACTIVE')
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              ScwmsColors.successFg,
                                        ),
                                        onPressed: () => _enableEmployee(e),
                                        child: const Text('Enable'),
                                      ),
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
                  page: _data?.page ?? 0,
                  totalPages: _data?.totalPages ?? 1,
                  totalElements: _data?.totalElements ?? items.length,
                  itemCount: items.length,
                  pageSize: _data?.size ?? 20,
                  entityLabel: 'employees',
                  onPageChanged: (p) {
                    setState(() => _page = p);
                    _load();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
