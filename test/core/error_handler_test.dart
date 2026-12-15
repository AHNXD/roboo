import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/error_handler.dart';
import 'package:roboo/core/errors/failuer.dart';

DioException _badResponse(int status, Object? body) {
  final options = RequestOptions(path: 'x');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: status, data: body),
  );
}

void main() {
  group('ErrorHandler', () {
    test('401 is an UnauthorizedFailure carrying the server message', () {
      final failure = ErrorHandler.handle(
        _badResponse(401, {'success': false, 'message': 'auth.failed'}),
      );
      expect(failure, isA<UnauthorizedFailure>());
      expect(failure.message, 'auth.failed');
    });

    test('an HTML 503 page does not make the handler throw', () {
      final failure = ErrorHandler.handle(
        _badResponse(503, '<html>Service Unavailable</html>'),
      );
      expect(failure, isA<ServerFailure>());
      expect(failure.message, ErrorHandler.serverError);
    });

    test('an HTML 500 page falls back to the generic key', () {
      final failure = ErrorHandler.handle(_badResponse(500, '<html/>'));
      expect(failure.message, ErrorHandler.internalServerError);
    });

    test('a JSON 503 keeps the server message', () {
      final failure = ErrorHandler.handle(
        _badResponse(503, {'message': 'maintenance'}),
      );
      expect(failure.message, 'maintenance');
    });

    test('a non-string message is stringified instead of throwing', () {
      final failure = ErrorHandler.handle(_badResponse(500, {'message': 42}));
      expect(failure.message, '42');
    });

    test('422 joins the validation messages', () {
      final failure = ErrorHandler.handle(
        _badResponse(422, {
          'message': 'validation',
          'data': {
            'errors': {
              'email': ['email taken'],
              'password': ['too short'],
            },
          },
        }),
      );
      expect(failure, isA<ValidationFailure>());
      expect(failure.message, 'email taken, too short');
    });

    test('transform timeout maps to the receive-timeout message', () {
      final failure = ErrorHandler.handle(
        DioException(
          requestOptions: RequestOptions(path: 'x'),
          type: DioExceptionType.transformTimeout,
        ),
      );
      expect(failure, isA<NetworkFailure>());
      expect(failure.message, ErrorHandler.receiveTimeout);
    });
  });
}
