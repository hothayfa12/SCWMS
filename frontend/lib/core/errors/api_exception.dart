import 'package:dio/dio.dart';

class FieldValidationError {
  const FieldValidationError({required this.field, required this.message});

  final String field;
  final String message;

  factory FieldValidationError.fromJson(Map<String, dynamic> json) {
    return FieldValidationError(
      field: (json['field'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
    );
  }
}

/// Centralized typed exception matching backend `GlobalErrors.java` and `SecurityConfig.java`.
class ApiFailure implements Exception {
  const ApiFailure({
    required this.statusCode,
    required this.code,
    required this.message,
    this.fieldErrors = const [],
    this.details,
    this.traceId,
    this.isNetworkError = false,
  });

  final int statusCode;
  final String code;
  final String message;
  final List<FieldValidationError> fieldErrors;
  final Map<String, dynamic>? details;
  final String? traceId;
  final bool isNetworkError;

  bool get isUnauthorized => statusCode == 401 || code == 'INVALID_SESSION';
  bool get isPasswordChangeRequired =>
      statusCode == 403 && code == 'PASSWORD_CHANGE_REQUIRED';
  bool get isAccessDenied =>
      statusCode == 403 && code != 'PASSWORD_CHANGE_REQUIRED';
  bool get isNotFound => statusCode == 404 || code == 'NOT_FOUND';
  bool get isConflict => statusCode == 409;
  bool get isRateLimited => statusCode == 429;
  bool get isServerError => statusCode >= 500;

  String? fieldErrorFor(String field) {
    for (final fe in fieldErrors) {
      if (fe.field == field) return fe.message;
    }
    return null;
  }

  factory ApiFailure.fromDioException(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.connectionError) {
      return const ApiFailure(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message:
            'Unable to reach the SCWMS server. Verify that the backend is running and accessible.',
        isNetworkError: true,
      );
    }

    final status = e.response?.statusCode ?? 0;
    final data = e.response?.data;
    if (data is Map<String, dynamic>) {
      final rawFields = data['fieldErrors'];
      final parsedFields =
          rawFields is List
              ? rawFields
                  .whereType<Map<String, dynamic>>()
                  .map(FieldValidationError.fromJson)
                  .toList()
              : const <FieldValidationError>[];
      return ApiFailure(
        statusCode: status,
        code: (data['code'] ?? _defaultCode(status)).toString(),
        message: (data['message'] ?? _defaultMessage(status)).toString(),
        fieldErrors: parsedFields,
        details:
            data['details'] is Map<String, dynamic>
                ? data['details'] as Map<String, dynamic>
                : null,
        traceId: data['traceId']?.toString(),
      );
    }

    return ApiFailure(
      statusCode: status,
      code: _defaultCode(status),
      message: _defaultMessage(status),
    );
  }

  static String _defaultCode(int status) {
    return switch (status) {
      400 => 'VALIDATION_ERROR',
      401 => 'INVALID_SESSION',
      403 => 'ACCESS_DENIED',
      404 => 'NOT_FOUND',
      409 => 'CONFLICT',
      429 => 'TOO_MANY_REQUESTS',
      >= 500 => 'INTERNAL_ERROR',
      _ => 'UNKNOWN_ERROR',
    };
  }

  static String _defaultMessage(int status) {
    return switch (status) {
      400 => 'Please check the entered fields and try again.',
      401 => 'Your session has expired. Please sign in again.',
      403 => 'You do not have permission to perform this action.',
      404 => 'The requested record could not be found.',
      409 => 'This record was updated by another action. Reload and retry.',
      429 => 'Too many requests. Please wait a moment and try again.',
      >= 500 => 'An unexpected server error occurred. Please try again later.',
      _ => 'An unexpected error occurred.',
    };
  }

  @override
  String toString() => 'ApiFailure($statusCode, $code: $message)';
}
