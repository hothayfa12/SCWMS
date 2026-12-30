import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../errors/api_exception.dart';
import 'dio_adapter_stub.dart'
    if (dart.library.js_interop) 'dio_adapter_web.dart';

class CsrfTokenData {
  const CsrfTokenData({required this.token, required this.headerName});

  final String token;
  final String headerName;

  factory CsrfTokenData.fromJson(Map<String, dynamic> json) {
    return CsrfTokenData(
      token: (json['token'] ?? '').toString(),
      headerName: (json['headerName'] ?? 'X-CSRF-TOKEN').toString(),
    );
  }
}

/// Session + CSRF HTTP client aligned with Spring Boot `SecurityConfig.java`.
///
/// Key backend behaviors enforced here:
/// - Browser sends HttpOnly session cookies (`withCredentials = true`).
/// - `GET /api/v1/auth/csrf` returns `{ token, headerName }`.
/// - `POST /api/v1/auth/login` rotates the session and clears the CSRF token,
///   so callers MUST call [refreshCsrf] immediately after login.
/// - Mutating requests (`POST`, `PATCH`, `PUT`, `DELETE`) attach the CSRF header.
class ScwmsApiClient {
  ScwmsApiClient({Dio? dio, String? baseUrl})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 25),
              headers: const {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
              },
            ),
          ) {
    if (dio == null) {
      configureBrowserAdapter(_dio);
    }
  }

  final Dio _dio;
  final Uuid _uuid = const Uuid();
  CsrfTokenData? _csrf;
  void Function()? onUnauthorized;

  CsrfTokenData? get cachedCsrf => _csrf;

  void clearCsrf() {
    _csrf = null;
  }

  ApiFailure _mapAndNotify(DioException e, {bool notifyUnauthorized = true}) {
    final failure = ApiFailure.fromDioException(e);
    if (notifyUnauthorized && failure.isUnauthorized) {
      clearCsrf();
      onUnauthorized?.call();
    }
    return failure;
  }

  String newIdempotencyKey() => _uuid.v4();

  Future<CsrfTokenData> refreshCsrf() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/auth/csrf',
      );
      final data = response.data ?? const <String, dynamic>{};
      final parsed = CsrfTokenData.fromJson(data);
      _csrf = parsed;
      return parsed;
    } on DioException catch (e) {
      throw ApiFailure.fromDioException(e);
    }
  }

  Future<CsrfTokenData> _ensureCsrf() async {
    return _csrf ?? await refreshCsrf();
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapAndNotify(e, notifyUnauthorized: path != '/api/v1/me');
    }
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? data,
    String? idempotencyKey,
  }) async {
    final csrf = await _ensureCsrf();
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        options: Options(
          headers: {
            csrf.headerName: csrf.token,
            if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
          },
        ),
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapAndNotify(e, notifyUnauthorized: path != '/api/v1/auth/login');
    }
  }

  Future<void> postNoContent(
    String path, {
    Map<String, dynamic>? data,
    String? idempotencyKey,
  }) async {
    final csrf = await _ensureCsrf();
    try {
      await _dio.post<void>(
        path,
        data: data,
        options: Options(
          headers: {
            csrf.headerName: csrf.token,
            if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
          },
        ),
      );
    } on DioException catch (e) {
      throw _mapAndNotify(e, notifyUnauthorized: path != '/api/v1/auth/logout');
    }
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? data,
    String? idempotencyKey,
  }) async {
    final csrf = await _ensureCsrf();
    try {
      final response = await _dio.patch<dynamic>(
        path,
        data: data,
        options: Options(
          headers: {
            csrf.headerName: csrf.token,
            if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
          },
        ),
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapAndNotify(e);
    }
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? data,
    String? idempotencyKey,
  }) async {
    final csrf = await _ensureCsrf();
    try {
      final response = await _dio.put<dynamic>(
        path,
        data: data,
        options: Options(
          headers: {
            csrf.headerName: csrf.token,
            if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
          },
        ),
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapAndNotify(e);
    }
  }

  Future<String> getText(
    String path, {
    Map<String, dynamic>? queryParameters,
    String accept = 'text/csv',
  }) async {
    try {
      final response = await _dio.get<String>(
        path,
        queryParameters: queryParameters,
        options: Options(
          responseType: ResponseType.plain,
          headers: {'Accept': accept},
        ),
      );
      return response.data ?? '';
    } on DioException catch (e) {
      throw _mapAndNotify(e);
    }
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required String fieldName,
    required String filename,
    required Uint8List bytes,
    String mimeType = 'text/csv',
  }) async {
    final csrf = await _ensureCsrf();
    final formData = FormData.fromMap({
      fieldName: MultipartFile.fromBytes(
        bytes,
        filename: filename,
        contentType: DioMediaType.parse(mimeType),
      ),
    });
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: formData,
        options: Options(
          contentType: Headers.multipartFormDataContentType,
          headers: {csrf.headerName: csrf.token},
        ),
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapAndNotify(e);
    }
  }

  Future<void> delete(String path) async {
    final csrf = await _ensureCsrf();
    try {
      await _dio.delete<void>(
        path,
        options: Options(headers: {csrf.headerName: csrf.token}),
      );
    } on DioException catch (e) {
      throw _mapAndNotify(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const <String, dynamic>{};
  }
}
