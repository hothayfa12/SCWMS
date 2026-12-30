import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/paginated_result.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/confirm_and_pagination.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/supplier_repository.dart';
import 'supplier_dialogs.dart';

/// S05 — Suppliers List Screen.
class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  final _searchCtrl = TextEditingController();
  String _status = '';
  String _sort = '';
  int _page = 0;
  bool _loading = true;
  ApiFailure? _error;
  PaginatedResult<SupplierItem>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
          .read(supplierRepositoryProvider)
          .listSuppliers(
            page: _page,
            size: pageSize,
            q: _searchCtrl.text,
            status: _status,
            sort: _sort.isEmpty ? null : _sort,
          );
      if (mounted) {
        setState(() {
          _data = res;
          _loading = false;
        });
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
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
    final items = _data?.items ?? const <SupplierItem>[];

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
                    'Suppliers',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: ScwmsColors.textPrimaryOf(context),
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Manage vendor directory, contacts, and supplied products',
                    style: TextStyle(
                      fontSize: 14,
                      color: ScwmsColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
              if (canManage)
                ElevatedButton(
                  onPressed: () async {
                    final ok = await SupplierFormDialog.show(context);
                    if (ok) await _load();
                  },
                  child: const Text('+ Add Supplier'),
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
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 300,
                        child: TextField(
                          controller: _searchCtrl,
                          onSubmitted: (_) {
                            _page = 0;
                            _load();
                          },
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search, size: 18),
                            hintText:
                                'Search by supplier name, contact, or email...',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _status,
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
                              child: Text('Inactive'),
                            ),
                          ],
                          onChanged: (v) {
                            _status = v ?? '';
                            _page = 0;
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 175,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _sort,
                          decoration: const InputDecoration(labelText: 'Sort'),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('Newest First'),
                            ),
                            DropdownMenuItem(
                              value: 'name,asc',
                              child: Text('Name (A-Z)'),
                            ),
                            DropdownMenuItem(
                              value: 'name,desc',
                              child: Text('Name (Z-A)'),
                            ),
                            DropdownMenuItem(
                              value: 'status,asc',
                              child: Text('Status (A-Z)'),
                            ),
                            DropdownMenuItem(
                              value: 'createdAt,asc',
                              child: Text('Oldest First'),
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
                        '${_data?.totalElements ?? items.length} suppliers',
                        style: TextStyle(
                          fontSize: 13,
                          color: ScwmsColors.textSecondaryOf(context),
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
                  const EmptyStateBox(message: 'No suppliers found.')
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
                        DataColumn(label: Text('SUPPLIER NAME')),
                        DataColumn(label: Text('CONTACT PERSON')),
                        DataColumn(label: Text('EMAIL')),
                        DataColumn(label: Text('PHONE')),
                        DataColumn(label: Text('STATUS')),
                        DataColumn(label: Text('ACTIONS')),
                      ],
                      rows: [
                        for (final s in items)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  s.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  s.contactPerson,
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  s.email,
                                  style: const TextStyle(
                                    color: ScwmsColors.textSecondary,
                                  ),
                                ),
                              ),
                              DataCell(Text(s.phone)),
                              DataCell(StatusBadge.fromStatus(s.status)),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(
                                      onPressed:
                                          () =>
                                              context.go('/suppliers/${s.id}'),
                                      child: const Text('View'),
                                    ),
                                    if (canManage)
                                      TextButton(
                                        onPressed: () async {
                                          final ok =
                                              await SupplierFormDialog.show(
                                                context,
                                                existing: s,
                                              );
                                          if (ok) await _load();
                                        },
                                        child: const Text('Edit'),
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
                  entityLabel: 'suppliers',
                  onPageChanged: (next) {
                    _page = next;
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
