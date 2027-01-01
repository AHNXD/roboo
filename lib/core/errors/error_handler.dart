import 'package:dio/dio.dart';
import 'dart:io';
import 'failuer.dart';

class ErrorHandler {
  static const String connectionTimeout = "connectionTimeout";
  static const String sendTimeout = "sendTimeout";
  static const String receiveTimeout = "receiveTimeout";
  static const String cancel = "request_canceled";
  static const String noInternet = "noInternet";
  static const String unknownError = "unknownError";
  static const String badCertificate = "badCertificate";
  static const String connectionError = "connectionError";
  static const String serverError = "serverError";
  static const String notFound = "notFound";
  static const String payloadTooLarge = "payloadTooLarge";
  static const String internalServerError = "internalServerError";
  static const String validationError = "validationError";
  static const String errorTryAgain = "error_tryAgain";
  static const String tooManyRequests = "too_many_requests";

  static String defaultMessage() => errorTryAgain;

  /// [keepRateLimitText] shows the server's own sentence on a `429`, for the
  /// endpoints that send one written for the user in their language.
  static Failure handle(dynamic error, {bool keepRateLimitText = false}) {
    if (error is DioException) {
      return _handleDioError(error, keepRateLimitText);
    }
    if (error is SocketException) {
      return NetworkFailure(noInternet);
    }
    return UnknownFailure(errorTryAgain);
  }

  static Failure _handleDioError(DioException error, bool keepRateLimitText) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
        return NetworkFailure(connectionTimeout);
      case DioExceptionType.sendTimeout:
        return NetworkFailure(sendTimeout);
      case DioExceptionType.receiveTimeout:
      // The response arrived but decoding it timed out: to the user this is
      // the same as a slow response.
      case DioExceptionType.transformTimeout:
        return NetworkFailure(receiveTimeout);
      case DioExceptionType.cancel:
        return NetworkFailure(cancel);
      case DioExceptionType.unknown:
        return error.error is SocketException
            ? NetworkFailure(noInternet)
            : UnknownFailure(unknownError);
      case DioExceptionType.badCertificate:
        return NetworkFailure(badCertificate);
      case DioExceptionType.connectionError:
        return NetworkFailure(connectionError);
      case DioExceptionType.badResponse:
        return _handleResponseError(error, keepRateLimitText);
    }
  }

  static Failure _handleResponseError(
    DioException error,
    bool keepRateLimitText,
  ) {
    final response = error.response;
    if (response == null) return ServerFailure(serverError);
    final data = response.data;
    switch (response.statusCode) {
      case 401:
        return UnauthorizedFailure(_messageFrom(data, errorTryAgain));
      case 400:
        return ServerFailure(_messageFrom(data, errorTryAgain));
      case 403:
        return _forbidden(data);
      case 404:
        return NotFoundFailure(notFound);
      // The correct answer to an over-sized upload. Worth naming rather than
      // falling through to a generic server error, so the user is told the file
      // is too big instead of being left to guess.
      case 413:
        return ServerFailure(payloadTooLarge);
      case 422:
        return ValidationFailure(_handleValidationErrors(data));
      case 429:
        return RateLimitedFailure(
          keepRateLimitText
              ? _messageFrom(data, tooManyRequests)
              : _rateLimitMessage(data),
          retryAfter: retryAfterOf(response.headers),
        );
      case 500:
        return ServerFailure(_messageFrom(data, internalServerError));
      case 502:
        return ServerFailure(_messageFrom(data, serverError));
      case 503:
        if (isMaintenance(data)) return maintenanceFrom(data);
        return ServerFailure(_messageFrom(data, serverError));
      default:
        return ServerFailure(serverError);
    }
  }

  /// 403 carries a message key; some of them need more than a message.
  static Failure _forbidden(dynamic data) {
    final message = _messageFrom(data, errorTryAgain);
    switch (message) {
      case DeviceMismatchFailure.messageKey:
        return const DeviceMismatchFailure();
      case AppUpdateRequiredFailure.messageKey:
        return const AppUpdateRequiredFailure();
      case ProfileIncompleteFailure.messageKey:
        return ProfileIncompleteFailure(missingFieldsOf(data));
      case DownloadNotAllowedFailure.messageKey:
        return const DownloadNotAllowedFailure();
    }
    return ServerFailure(message);
  }

  /// `data.missing_fields` of a `403 profile.incomplete`.
  static List<String> missingFieldsOf(dynamic data) {
    if (data is! Map) return const [];
    final inner = data['data'];
    final fields = inner is Map ? inner['missing_fields'] : null;
    if (fields is! List) return const [];
    return fields.map((field) => field.toString()).toList();
  }

  static bool isMaintenance(dynamic data) =>
      data is Map && data['message'] == MaintenanceFailure.messageKey;

  static MaintenanceFailure maintenanceFrom(dynamic data) {
    final inner = data is Map ? data['data'] : null;
    String text(String key) =>
        inner is Map ? (inner[key]?.toString().trim() ?? '') : '';
    return MaintenanceFailure(
      messageEn: text('message'),
      messageAr: text('message_ar'),
    );
  }

  /// The server's own key when it is one the app translates
  /// (`auth.too_many_attempts`); otherwise a generic "too many tries".
  static String _rateLimitMessage(dynamic data) {
    final message = _messageFrom(data, tooManyRequests);
    return message.startsWith('auth.') ? message : tooManyRequests;
  }

  /// `Retry-After` in seconds (the API never sends the HTTP-date form).
  static Duration? retryAfterOf(Headers headers) {
    final value = headers.value('retry-after');
    final seconds = int.tryParse(value?.trim() ?? '');
    if (seconds == null || seconds < 0) return null;
    return Duration(seconds: seconds);
  }

  /// The API envelope's `message`, or [fallback] when the body is not the
  /// envelope: nginx answers some failures with an HTML page, and the error
  /// handler itself must never throw.
  static String _messageFrom(dynamic data, String fallback) {
    if (data is! Map) return fallback;
    final message = data['message'];
    if (message == null) return fallback;
    final text = message.toString();
    return text.isEmpty ? fallback : text;
  }

  static String _handleValidationErrors(dynamic data) {
    if (data is! Map<String, dynamic>) {
      return validationError;
    }

    final responseData = data['data'];
    final errors = responseData is Map<String, dynamic>
        ? responseData['errors']
        : data['message'];

    if (errors is! Map<String, dynamic>) {
      return data['message']?.toString() ?? validationError;
    }

    final messages = errors.values
        .expand((e) {
          if (e is List) return e.map((v) => v.toString());
          return [e.toString()];
        })
        .join(', ');

    return messages.isNotEmpty ? messages : validationError;
  }
}
