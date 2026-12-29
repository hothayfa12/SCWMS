import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import '../../../core/network/paginated_result.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/confirm_and_pagination.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/audit_repository.dart';

/// S24 — Read-Only Audit Log Screen (ADMIN only).
class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  final _refCtrl = TextEditingController();
  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();
  String _entityType = '';
  String _sort = '';
  int _page = 0;

  bool _loading = true;
  ApiFailure? _error;
  PaginatedResult<AuditLogItem>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _refCtrl.dispose();
    _fromCtrl.dispose();
    _toCtrl.dispose();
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
          .read(auditRepositoryProvider)
          .listAuditLogs(
            page: _page,
            size: pageSize,
            entityType: _entityType.isEmpty ? null : _entityType,
            reference: _refCtrl.text,
            from: _fromCtrl.text,
            to: _toCtrl.text,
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

  @override
  Widget build(BuildContext context) {
    final items = _data?.items ?? const <AuditLogItem>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Audit Log',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                'Read-only record of administrative approvals, employee changes, and sensitive operations.',
                style: TextStyle(
                  fontSize: 14,
                  color: ScwmsColors.textSecondary,
                ),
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
                        width: 240,
                        child: TextField(
                          controller: _refCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Search by reference #...',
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
                          value: _entityType,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Entity',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All Entities'),
                            ),
                            DropdownMenuItem(
                              value: 'PURCHASE_ORDER',
                              child: Text('Purchase Order'),
                            ),
                            DropdownMenuItem(
                              value: 'SALES_ORDER',
                              child: Text('Sales Order'),
                            ),
                            DropdownMenuItem(
                              value: 'SHIPMENT',
                              child: Text('Shipment'),
                            ),
                            DropdownMenuItem(
                              value: 'EMPLOYEE',
                              child: Text('Employee'),
                            ),
                            DropdownMenuItem(
                              value: 'WAREHOUSE',
                              child: Text('Warehouse'),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _entityType = v ?? '';
                              _page = 0;
                            });
                            _load();
                          },
                        ),
                      ),
                      SizedBox(
                        width: 135,
                        child: TextField(
                          controller: _fromCtrl,
                          decoration: const InputDecoration(
                            labelText: 'From',
                            hintText: 'YYYY-MM-DD',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 135,
                        child: TextField(
                          controller: _toCtrl,
                          decoration: const InputDecoration(
                            labelText: 'To',
                            hintText: 'YYYY-MM-DD',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 155,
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
                              value: 'at,asc',
                              child: Text('Oldest First'),
                            ),
                            DropdownMenuItem(
                              value: 'action,asc',
                              child: Text('Action (A-Z)'),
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
                      OutlinedButton.icon(
                        onPressed: () {
                          _page = 0;
                          _load();
                        },
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Apply'),
                      ),
                      Text(
                        '${_data?.totalElements ?? items.length} log entries',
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
                  const EmptyStateBox(message: 'No audit log entries found.')
                else
                  EnterpriseTableContainer(
                    minWidth: 0,
                    child: DataTable(
                      headingRowHeight: 46,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 60,
                      horizontalMargin: 12,
                      columnSpacing: 12,
                      headingRowColor: WidgetStateProperty.all(
                        ScwmsColors.tableHeaderOf(context),
                      ),
                      columns: const [
                        DataColumn(label: Text('TIMESTAMP')),
                        DataColumn(label: Text('ACTOR')),
                        DataColumn(label: Text('ACTION')),
                        DataColumn(label: Text('ENTITY / REFERENCE')),
                        DataColumn(label: Text('DETAILS')),
                      ],
                      rows: [
                        for (final e in items)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  ScwmsFormatters.dateTime(e.timestamp),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              DataCell(
                                Text(
                                  e.actorName ?? 'System',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              DataCell(StatusBadge.fromStatus(e.action)),
                              DataCell(
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.referenceNumber ?? e.entityType,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      e.entityType,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: ScwmsColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 280,
                                  ),
                                  child: Text(
                                    (e.details == null || e.details!.isEmpty)
                                        ? '—'
                                        : e.details!,
                                    overflow: TextOverflow.ellipsis,
                                  ),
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
                  entityLabel: 'entries',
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
