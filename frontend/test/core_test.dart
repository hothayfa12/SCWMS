import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/auth/user_profile.dart';
import 'package:scwms_frontend/core/errors/api_exception.dart';
import 'package:scwms_frontend/core/formatters/scwms_formatters.dart';
import 'package:scwms_frontend/core/network/dio_client.dart';

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> recorded = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recorded.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('ScwmsFormatters', () {
    test('formats scale-4 money and scale-3 quantities cleanly', () {
      expect(ScwmsFormatters.currency('24500.0600'), '\$24,500.06');
      expect(
        ScwmsFormatters.currency('148250.0000', showDecimals: false),
        '\$148,250',
      );
      expect(ScwmsFormatters.quantity('14280.000'), '14,280');
      expect(ScwmsFormatters.quantity('12.500'), '12.5');
      expect(ScwmsFormatters.quantity('3.125'), '3.125');
      expect(ScwmsFormatters.initials('Ahmed Khalid'), 'AK');
      expect(ScwmsFormatters.dateOnly(null), '—');
    });
  });

  group('ApiFailure mapping', () {
    test('distinguishes 403 PASSWORD_CHANGE_REQUIRED from ACCESS_DENIED', () {
      final pwdErr = ApiFailure.fromDioException(
        DioException(
          requestOptions: RequestOptions(path: '/api/v1/dashboard'),
          response: Response(
            requestOptions: RequestOptions(path: '/api/v1/dashboard'),
            statusCode: 403,
            data: {
              'code': 'PASSWORD_CHANGE_REQUIRED',
              'message': 'Request denied',
              'fieldErrors': [],
            },
          ),
        ),
      );
      expect(pwdErr.isPasswordChangeRequired, isTrue);
      expect(pwdErr.isAccessDenied, isFalse);

      final forbidden = ApiFailure.fromDioException(
        DioException(
          requestOptions: RequestOptions(path: '/api/v1/employees'),
          response: Response(
            requestOptions: RequestOptions(path: '/api/v1/employees'),
            statusCode: 403,
            data: {
              'code': 'ACCESS_DENIED',
              'message': 'Forbidden',
              'fieldErrors': [],
            },
          ),
        ),
      );
      expect(forbidden.isPasswordChangeRequired, isFalse);
      expect(forbidden.isAccessDenied, isTrue);
    });
  });

  group('RemoteAuthRepository CSRF + Session flow', () {
    test('fetches CSRF before login and refreshes CSRF after login', () async {
      int csrfCalls = 0;
      final adapter = _FakeHttpAdapter((options) {
        if (options.path == '/api/v1/auth/csrf') {
          csrfCalls++;
          return ResponseBody.fromString(
            jsonEncode({
              'token': 'csrf-token-$csrfCalls',
              'headerName': 'X-CSRF-TOKEN',
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        if (options.path == '/api/v1/auth/login') {
          expect(options.headers['X-CSRF-TOKEN'], 'csrf-token-1');
          return ResponseBody.fromString(
            jsonEncode({
              'user': {
                'id': '1',
                'fullName': 'Ahmed Khalid',
                'email': 'admin@scwms.dev',
                'role': 'ADMIN',
                'status': 'ACTIVE',
                'warehouseIds': [],
                'warehouses': [],
                'permissions': ['DASHBOARD_READ', 'USER_MANAGE', 'AUDIT_READ'],
                'mustChangePassword': false,
                'version': 1,
              },
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        throw StateError('Unexpected path: ${options.path}');
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8070'));
      dio.httpClientAdapter = adapter;
      final client = ScwmsApiClient(dio: dio);
      final repo = RemoteAuthRepository(client);

      final profile = await repo.login(
        email: 'admin@scwms.dev',
        password: 'ValidPassword123',
      );

      expect(profile.role, UserRole.admin);
      expect(csrfCalls, 2);
      expect(client.cachedCsrf?.token, 'csrf-token-2');
      expect(adapter.recorded.map((r) => '${r.method} ${r.path}').toList(), [
        'GET /api/v1/auth/csrf',
        'POST /api/v1/auth/login',
        'GET /api/v1/auth/csrf',
      ]);
    });
  });

  group('RBAC route guards', () {
    test('enforces role-specific route permissions', () async {
      final fixture = FixtureAuthRepository();
      final admin = await fixture.login(
        email: 'admin@scwms.dev',
        password: 'pw',
      );
      expect(admin.canAccessRoute('/employees'), isTrue);
      expect(admin.canAccessRoute('/audit-log'), isTrue);

      final po = await fixture.login(email: 'po@scwms.dev', password: 'pw');
      expect(po.canAccessRoute('/suppliers'), isTrue);
      expect(po.canAccessRoute('/employees'), isFalse);
      expect(po.canAccessRoute('/customers'), isFalse);

      final wo = await fixture.login(email: 'wo@scwms.dev', password: 'pw');
      expect(wo.canAccessRoute('/inventory/movements'), isTrue);
      expect(wo.canAccessRoute('/suppliers'), isFalse);

      final so = await fixture.login(email: 'so@scwms.dev', password: 'pw');
      expect(so.canAccessRoute('/customers'), isTrue);
      expect(so.canAccessRoute('/sales-orders'), isTrue);
      expect(so.canAccessRoute('/purchase-orders'), isFalse);
    });
  });
}
