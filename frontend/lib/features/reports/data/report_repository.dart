import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';

class ReportResponse {
  const ReportResponse({
    required this.reportType,
    required this.rows,
    required this.totals,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  final String reportType;
  final List<Map<String, dynamic>> rows;
  final Map<String, dynamic> totals;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  factory ReportResponse.fromJson(Map<String, dynamic> json) {
    final rawRows = json['rows'];
    final rows =
        rawRows is List
            ? rawRows
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : const <Map<String, dynamic>>[];
    final rawTotals = json['totals'];
    return ReportResponse(
      reportType: (json['reportType'] ?? '').toString(),
      rows: rows,
      totals:
          rawTotals is Map
              ? Map<String, dynamic>.from(rawTotals)
              : const <String, dynamic>{},
      page: int.tryParse('${json['page'] ?? 0}') ?? 0,
      size: int.tryParse('${json['size'] ?? 20}') ?? 20,
      totalElements:
          int.tryParse('${json['totalElements'] ?? rows.length}') ??
          rows.length,
      totalPages: int.tryParse('${json['totalPages'] ?? 1}') ?? 1,
    );
  }
}

abstract class ReportRepository {
  Future<ReportResponse> fetchReport(
    String type, {
    int page = 0,
    int size = 20,
    String? warehouseId,
    String? from,
    String? to,
    String? status,
  });

  Future<String> exportCsv(
    String type, {
    String? warehouseId,
    String? from,
    String? to,
    String? status,
  });
}

class RemoteReportRepository implements ReportRepository {
  RemoteReportRepository(this._client);

  final ScwmsApiClient _client;

  Map<String, dynamic> _query({
    required String type,
    int? page,
    int? size,
    String? warehouseId,
    String? from,
    String? to,
    String? status,
  }) {
    return {
      if (page != null) 'page': page,
      if (size != null) 'size': size,
      if (warehouseId != null && warehouseId.isNotEmpty)
        'warehouseId': warehouseId,
      if (from != null && from.trim().isNotEmpty) 'from': from.trim(),
      if (to != null && to.trim().isNotEmpty) 'to': to.trim(),
      if (status != null && status.isNotEmpty)
        (type == 'inventory' ? 'stockStatus' : 'status'): status,
    };
  }

  @override
  Future<ReportResponse> fetchReport(
    String type, {
    int page = 0,
    int size = 20,
    String? warehouseId,
    String? from,
    String? to,
    String? status,
  }) async {
    final data = await _client.get(
      '/api/v1/reports/$type',
      queryParameters: _query(
        type: type,
        page: page,
        size: size,
        warehouseId: warehouseId,
        from: from,
        to: to,
        status: status,
      ),
    );
    return ReportResponse.fromJson(data);
  }

  @override
  Future<String> exportCsv(
    String type, {
    String? warehouseId,
    String? from,
    String? to,
    String? status,
  }) async {
    return _client.getText(
      '/api/v1/reports/$type/export',
      queryParameters: _query(
        type: type,
        warehouseId: warehouseId,
        from: from,
        to: to,
        status: status,
      ),
    );
  }
}

class FixtureReportRepository implements ReportRepository {
  @override
  Future<ReportResponse> fetchReport(
    String type, {
    int page = 0,
    int size = 20,
    String? warehouseId,
    String? from,
    String? to,
    String? status,
  }) async {
    if (type == 'inventory') {
      return const ReportResponse(
        reportType: 'INVENTORY',
        page: 0,
        size: 20,
        totalElements: 2,
        totalPages: 1,
        totals: {
          'reportedSkus': 2,
          'warehouseCount': 1,
          'usablePhysical': '114',
          'reserved': '28',
          'available': '86',
          'incoming': '215',
          'damaged': '2',
        },
        rows: [
          {
            'warehouseName': 'Central Hub',
            'sku': 'SKU-1042',
            'productName': 'ThinkPad E16 Laptop',
            'usablePhysical': '100',
            'reserved': '20',
            'available': '80',
            'incoming': '200',
            'damaged': '2',
            'stockStatus': 'IN_STOCK',
          },
          {
            'warehouseName': 'Central Hub',
            'sku': 'SKU-1120',
            'productName': '27" IPS Monitor',
            'usablePhysical': '14',
            'reserved': '8',
            'available': '6',
            'incoming': '15',
            'damaged': '0',
            'stockStatus': 'LOW_STOCK',
          },
        ],
      );
    }
    if (type == 'procurement') {
      return const ReportResponse(
        reportType: 'PROCUREMENT',
        page: 0,
        size: 20,
        totalElements: 1,
        totalPages: 1,
        totals: {'orderCount': 1, 'currency': 'USD', 'total': '27600.00'},
        rows: [
          {
            'id': '1',
            'orderNumber': 'PO-2026-0142',
            'supplier': {'id': '1', 'name': 'TechCore Distributors'},
            'warehouse': {'id': '1', 'name': 'Central Hub'},
            'orderDate': '2026-04-10',
            'status': 'RECEIVED',
            'paymentStatus': 'PAID',
            'currency': 'USD',
            'total': '27600.00',
          },
        ],
      );
    }
    return const ReportResponse(
      reportType: 'SALES',
      page: 0,
      size: 20,
      totalElements: 1,
      totalPages: 1,
      totals: {'orderCount': 1, 'currency': 'USD', 'total': '11500.00'},
      rows: [
        {
          'id': '101',
          'orderNumber': 'SO-2026-0412',
          'customer': {'id': '1', 'name': 'Al-Noor Trading'},
          'warehouse': {'id': '1', 'name': 'Central Hub'},
          'createdAt': '2026-04-12T10:15:00Z',
          'status': 'COMPLETED',
          'currency': 'USD',
          'total': '11500.00',
        },
      ],
    );
  }

  @override
  Future<String> exportCsv(
    String type, {
    String? warehouseId,
    String? from,
    String? to,
    String? status,
  }) async {
    return 'report,status\n$type,OK\n';
  }
}

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  if (AppConfig.useFixtures) return FixtureReportRepository();
  return RemoteReportRepository(ref.watch(apiClientProvider));
});
