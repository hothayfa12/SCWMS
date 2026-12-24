import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/paginated_result.dart';

class AuditLogItem {
  const AuditLogItem({
    required this.id,
    required this.timestamp,
    required this.action,
    required this.entityType,
    this.actorId,
    this.actorName,
    this.referenceId,
    this.referenceNumber,
    this.warehouseId,
    this.details,
  });

  final String id;
  final String timestamp;
  final String action;
  final String entityType;
  final String? actorId;
  final String? actorName;
  final String? referenceId;
  final String? referenceNumber;
  final String? warehouseId;
  final String? details;

  factory AuditLogItem.fromJson(Map<String, dynamic> json) {
    return AuditLogItem(
      id: (json['id'] ?? '').toString(),
      timestamp: (json['timestamp'] ?? '').toString(),
      action: (json['action'] ?? '').toString(),
      entityType: (json['entityType'] ?? '').toString(),
      actorId: json['actorId']?.toString(),
      actorName: json['actorName']?.toString(),
      referenceId: json['referenceId']?.toString(),
      referenceNumber: json['referenceNumber']?.toString(),
      warehouseId: json['warehouseId']?.toString(),
      details: json['details']?.toString(),
    );
  }
}

abstract class AuditRepository {
  Future<PaginatedResult<AuditLogItem>> listAuditLogs({
    int page = 0,
    int size = 20,
    String? action,
    String? entityType,
    String? reference,
    String? from,
    String? to,
    String? sort,
  });
}

class RemoteAuditRepository implements AuditRepository {
  RemoteAuditRepository(this._client);

  final ScwmsApiClient _client;

  @override
  Future<PaginatedResult<AuditLogItem>> listAuditLogs({
    int page = 0,
    int size = 20,
    String? action,
    String? entityType,
    String? reference,
    String? from,
    String? to,
    String? sort,
  }) async {
    final data = await _client.get(
      '/api/v1/audit-log',
      queryParameters: {
        'page': page,
        'size': size,
        if (action != null && action.isNotEmpty) 'action': action,
        if (entityType != null && entityType.isNotEmpty)
          'entityType': entityType,
        if (reference != null && reference.trim().isNotEmpty)
          'reference': reference.trim(),
        if (from != null && from.trim().isNotEmpty) 'from': from.trim(),
        if (to != null && to.trim().isNotEmpty) 'to': to.trim(),
        if (sort != null && sort.isNotEmpty) 'sort': sort,
      },
    );
    return PaginatedResult.fromJson(data, AuditLogItem.fromJson);
  }
}

class FixtureAuditRepository implements AuditRepository {
  static const List<AuditLogItem> _items = [
    AuditLogItem(
      id: '1',
      timestamp: '2026-04-12T11:42:00Z',
      actorId: '1',
      actorName: 'Ahmed Khalid',
      action: 'APPROVE',
      entityType: 'PURCHASE_ORDER',
      referenceId: '1',
      referenceNumber: 'PO-2026-0142',
      warehouseId: '1',
      details: 'Approved purchase order',
    ),
    AuditLogItem(
      id: '2',
      timestamp: '2026-04-12T10:15:00Z',
      actorId: '2',
      actorName: 'Omar Farooq',
      action: 'DISPATCH',
      entityType: 'SHIPMENT',
      referenceId: '1',
      referenceNumber: 'SH-2026-0412',
      warehouseId: '1',
      details: 'Dispatched shipment to customer',
    ),
  ];

  @override
  Future<PaginatedResult<AuditLogItem>> listAuditLogs({
    int page = 0,
    int size = 20,
    String? action,
    String? entityType,
    String? reference,
    String? from,
    String? to,
    String? sort,
  }) async {
    final list =
        _items.where((e) {
          if (action != null && action.isNotEmpty && e.action != action) {
            return false;
          }
          if (entityType != null &&
              entityType.isNotEmpty &&
              e.entityType != entityType) {
            return false;
          }
          if (reference != null && reference.trim().isNotEmpty) {
            return (e.referenceNumber ?? '').toLowerCase().contains(
              reference.trim().toLowerCase(),
            );
          }
          return true;
        }).toList();
    return PaginatedResult(
      items: list,
      page: page,
      size: size,
      totalElements: list.length,
      totalPages: 1,
    );
  }
}

final auditRepositoryProvider = Provider<AuditRepository>((ref) {
  return RemoteAuditRepository(ref.watch(apiClientProvider));
});
