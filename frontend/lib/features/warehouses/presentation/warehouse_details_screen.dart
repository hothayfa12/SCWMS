import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../data/warehouse_repository.dart';
import 'warehouse_dialogs.dart';

/// S11 — Warehouse Details Screen (Overview, Inventory, Incoming Goods, Employees).
class WarehouseDetailsScreen extends ConsumerStatefulWidget {
  const WarehouseDetailsScreen({super.key, required this.warehouseId});

  final String warehouseId;

  @override
  ConsumerState<WarehouseDetailsScreen> createState() =>
      _WarehouseDetailsScreenState();
}

class _WarehouseDetailsScreenState
    extends ConsumerState<WarehouseDetailsScreen> {
  int _tab = 0; // 0=Overview, 1=Inventory, 2=Incoming, 3=Employees
  bool _loading = true;
  ApiFailure? _error;

  WarehouseItem? _warehouse;
  List<WarehouseItem> _allWarehouses = const [];
  List<WarehouseInventoryRow> _inventory = const [];
  List<DashboardPurchaseRow> _incoming = const [];
  List<UserProfile> _assignedEmployees = const [];
  List<UserProfile> _allEmployees = const [];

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
      final repo = ref.read(warehouseRepositoryProvider);
      final user = ref.read(authControllerProvider).user;
      final isAdmin = user?.role == UserRole.admin;
      final canReadPo = user?.hasPermission('PURCHASE_READ') ?? false;

      final wh = await repo.getWarehouse(widget.warehouseId);
      final inv = await repo.listWarehouseInventory(widget.warehouseId);
      final inc =
          canReadPo
              ? await repo.listWarehouseIncoming(widget.warehouseId)
              : const <DashboardPurchaseRow>[];
      final emps =
          isAdmin
              ? await repo.listWarehouseEmployees(widget.warehouseId)
              : const <UserProfile>[];
      final allEmps =
          isAdmin ? await repo.listAllEmployees() : const <UserProfile>[];
      final allWh =
          isAdmin
              ? (await repo.listWarehouses(size: 100)).items
              : <WarehouseItem>[wh];

      if (!mounted) return;
      setState(() {
        _warehouse = wh;
        _allWarehouses = allWh;
        _inventory = inv;
        _incoming = inc;
        _assignedEmployees = emps;
        _allEmployees = allEmps;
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

  Future<void> _removeEmployee(UserProfile emp) async {
    final nextIds =
        emp.warehouseIds.where((id) => id != widget.warehouseId).toList();
    if (emp.role == UserRole.wo && emp.status == 'ACTIVE' && nextIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Active Warehouse Officers must keep at least one assigned warehouse.',
          ),
        ),
      );
      return;
    }
    try {
      await ref
          .read(warehouseRepositoryProvider)
          .assignEmployeeWarehouses(
            employeeId: emp.id,
            warehouseIds: nextIds,
            expectedVersion: emp.version,
          );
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
    final user = ref.watch(authControllerProvider).user;
    final canManage = user?.hasPermission('WAREHOUSE_MANAGE') ?? false;
    final canAssign = user?.hasPermission('WAREHOUSE_ASSIGN') ?? false;

    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null || _warehouse == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: ErrorStateBanner(
          message: _error?.message ?? 'Warehouse not found.',
          code: _error?.code,
          onRetry: _load,
        ),
      );
    }

    final w = _warehouse!;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.go('/warehouses'),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to Warehouses'),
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
                    w.name,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  StatusBadge.fromStatus(w.status),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canManage)
                    OutlinedButton(
                      onPressed: () async {
                        final ok = await WarehouseFormDialog.show(
                          context,
                          existing: w,
                        );
                        if (ok) await _load();
                      },
                      child: const Text('Edit Warehouse'),
                    ),
                  if (canAssign) ...[
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () async {
                        final ok = await AssignEmployeeDialog.show(
                          context,
                          warehouse: w,
                          allWarehouses: _allWarehouses,
                          employees: _allEmployees,
                        );
                        if (ok) await _load();
                      },
                      child: const Text('+ Assign Employee'),
                    ),
                  ],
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
                _Tab('Inventory', _tab == 1, () => setState(() => _tab = 1)),
                const SizedBox(width: 24),
                _Tab(
                  'Incoming Goods',
                  _tab == 2,
                  () => setState(() => _tab = 2),
                ),
                if (canAssign) ...[
                  const SizedBox(width: 24),
                  _Tab('Employees', _tab == 3, () => setState(() => _tab = 3)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (_tab == 0) ...[
            _buildInfoCard(w),
            const SizedBox(height: 24),
            _buildIncomingCard(),
            if (canAssign) ...[
              const SizedBox(height: 24),
              _buildEmployeesCard(w),
            ],
          ] else if (_tab == 1)
            _buildInventoryCard()
          else if (_tab == 2)
            _buildIncomingCard()
          else
            _buildEmployeesCard(w),
        ],
      ),
    );
  }

  Widget _buildInfoCard(WarehouseItem w) {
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
            'Warehouse Information',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 32,
            runSpacing: 16,
            children: [
              _Kv('ADDRESS', w.address),
              _Kv('CODE', w.code),
              _Kv('ACTIVE SKUS', '${_inventory.length}'),
              _Kv('ASSIGNED EMPLOYEES', '${_assignedEmployees.length}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingCard() {
    return SectionCard(
      title: 'Incoming Purchase Orders',
      actionLabel: 'View all incoming →',
      onAction: () => context.go('/purchase-orders'),
      child:
          _incoming.isEmpty
              ? const EmptyStateBox(
                message: 'No approved incoming purchase orders.',
              )
              : EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowHeight: 44,
                  dataRowMinHeight: 50,
                  dataRowMaxHeight: 56,
                  horizontalMargin: 16,
                  columnSpacing: 14,
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  columns: const [
                    DataColumn(label: Text('PO NUMBER')),
                    DataColumn(label: Text('SUPPLIER')),
                    DataColumn(label: Text('EXPECTED ETA')),
                    DataColumn(label: Text('TOTAL (USD)'), numeric: true),
                    DataColumn(label: Text('STATUS')),
                    DataColumn(label: Text('ACTION')),
                  ],
                  rows: [
                    for (final po in _incoming)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              po.orderNumber,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(Text(po.supplierName)),
                          DataCell(
                            Text(ScwmsFormatters.dateOnly(po.expectedArrival)),
                          ),
                          DataCell(Text(ScwmsFormatters.currency(po.total))),
                          DataCell(StatusBadge.fromStatus(po.status)),
                          DataCell(
                            TextButton(
                              onPressed:
                                  () => context.go('/purchase-orders/${po.id}'),
                              child: const Text('View'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }

  Widget _buildInventoryCard() {
    return SectionCard(
      title: 'Warehouse Inventory (${_inventory.length} SKUs)',
      child:
          _inventory.isEmpty
              ? const EmptyStateBox(message: 'No inventory balances recorded.')
              : EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowHeight: 44,
                  dataRowMinHeight: 50,
                  dataRowMaxHeight: 56,
                  horizontalMargin: 16,
                  columnSpacing: 14,
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  columns: const [
                    DataColumn(label: Text('SKU')),
                    DataColumn(label: Text('PRODUCT')),
                    DataColumn(label: Text('USABLE'), numeric: true),
                    DataColumn(label: Text('RESERVED'), numeric: true),
                    DataColumn(label: Text('AVAILABLE'), numeric: true),
                    DataColumn(label: Text('INCOMING'), numeric: true),
                    DataColumn(label: Text('STATUS')),
                  ],
                  rows: [
                    for (final i in _inventory)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              i.sku,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(Text(i.productName)),
                          DataCell(
                            Text(ScwmsFormatters.quantity(i.usablePhysical)),
                          ),
                          DataCell(Text(ScwmsFormatters.quantity(i.reserved))),
                          DataCell(
                            Text(
                              ScwmsFormatters.quantity(i.available),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(Text(ScwmsFormatters.quantity(i.incoming))),
                          DataCell(StatusBadge.fromStatus(i.stockStatus)),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }

  Widget _buildEmployeesCard(WarehouseItem w) {
    return SectionCard(
      title: 'Assigned Employees',
      actionLabel: '+ Assign Employee',
      onAction: () async {
        final ok = await AssignEmployeeDialog.show(
          context,
          warehouse: w,
          allWarehouses: _allWarehouses,
          employees: _allEmployees,
        );
        if (ok) await _load();
      },
      child:
          _assignedEmployees.isEmpty
              ? const EmptyStateBox(message: 'No employees assigned yet.')
              : EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowHeight: 44,
                  dataRowMinHeight: 50,
                  dataRowMaxHeight: 56,
                  horizontalMargin: 16,
                  columnSpacing: 14,
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  columns: const [
                    DataColumn(label: Text('EMPLOYEE NAME')),
                    DataColumn(label: Text('EMAIL')),
                    DataColumn(label: Text('ROLE')),
                    DataColumn(label: Text('WAREHOUSE SCOPE')),
                    DataColumn(label: Text('ACTION')),
                  ],
                  rows: [
                    for (final e in _assignedEmployees)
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
                          DataCell(
                            Text(
                              e.email,
                              style: const TextStyle(
                                color: ScwmsColors.textSecondary,
                              ),
                            ),
                          ),
                          DataCell(
                            StatusBadge(
                              label: e.role.displayLabel,
                              tone: BadgeTone.blue,
                            ),
                          ),
                          DataCell(Text(e.assignedWarehousesLabel)),
                          DataCell(
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: ScwmsColors.error,
                              ),
                              onPressed: () => _removeEmployee(e),
                              child: const Text('Remove'),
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
  const _Kv(this.label, this.value);

  final String label;
  final String value;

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
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: ScwmsColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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
