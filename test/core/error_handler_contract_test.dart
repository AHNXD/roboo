import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/error_handler.dart';
import 'package:roboo/core/errors/failuer.dart';

DioException _badResponse(
  int status,
  Object? body, {
  Map<String, List<String>> headers = const {},
}) {
  final options = RequestOptions(path: 'x');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: options,
      statusCode: status,
      data: body,
      headers: Headers.fromMap(headers),
    ),
  );
}

void main() {
  group('403 answers of the device / profile contract', () {
    test('auth.device_mismatch is a DeviceMismatchFailure', () {
      final failure = ErrorHandler.handle(
        _badResponse(403, {
          'success': false,
          'message': 'auth.device_mismatch',
        }),
      );
      expect(failure, isA<DeviceMismatchFailure>());
      expect(failure.message, 'auth.device_mismatch');
    });

    test('auth.app_update_required is an AppUpdateRequiredFailure', () {
      final failure = ErrorHandler.handle(
        _badResponse(403, {
          'success': false,
          'message': 'auth.app_update_required',
        }),
      );
      expect(failure, isA<AppUpdateRequiredFailure>());
    });

    test('profile.incomplete carries the missing fields', () {
      final failure = ErrorHandler.handle(
        _badResponse(403, {
          'success': false,
          'message': 'profile.incomplete',
          'data': {
            'missing_fields': ['birthdate', 'gender'],
          },
        }),
      );
      expect(failure, isA<ProfileIncompleteFailure>());
      expect((failure as ProfileIncompleteFailure).missingFields, [
        'birthdate',
        'gender',
      ]);
    });

    test('any other 403 keeps the server key and is not typed', () {
      final failure = ErrorHandler.handle(
        _badResponse(403, {'success': false, 'message': 'quiz.locked'}),
      );
      expect(failure.runtimeType, ServerFailure);
      expect(failure.message, 'quiz.locked');
    });
  });

  test('404 is a NotFoundFailure', () {
    final failure = ErrorHandler.handle(
      _badResponse(404, {'success': false, 'message': 'Not found'}),
    );
    expect(failure, isA<NotFoundFailure>());
    expect(failure.message, ErrorHandler.notFound);
  });

  group('429', () {
    test('reads Retry-After and keeps an auth.* key', () {
      final failure = ErrorHandler.handle(
        _badResponse(
          429,
          {'success': false, 'message': 'auth.too_many_attempts'},
          headers: {
            'retry-after': ['42'],
          },
        ),
      );
      expect(failure, isA<RateLimitedFailure>());
      expect(failure.message, 'auth.too_many_attempts');
      expect(
        (failure as RateLimitedFailure).retryAfter,
        const Duration(seconds: 42),
      );
    });

    test('an untranslated message falls back to too_many_requests', () {
      final failure = ErrorHandler.handle(
        _badResponse(429, {'message': 'Too Many Attempts.'}),
      );
      expect(failure.message, ErrorHandler.tooManyRequests);
      expect((failure as RateLimitedFailure).retryAfter, isNull);
    });
  });

  test('503 app.maintenance carries both messages', () {
    final failure = ErrorHandler.handle(
      _badResponse(503, {
        'success': false,
        'message': 'app.maintenance',
        'data': {'message': 'Back soon', 'message_ar': 'نعود قريباً'},
      }),
    );
    expect(failure, isA<MaintenanceFailure>());
    final maintenance = failure as MaintenanceFailure;
    expect(maintenance.messageEn, 'Back soon');
    expect(maintenance.messageAr, 'نعود قريباً');
  });
}
