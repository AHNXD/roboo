import 'package:dio/dio.dart';

import 'urls.dart';

/// Turns a 401 on an authenticated request into "your session is over": the
/// stored session is cleared and [onUnauthorized] sends the user to login.
///
/// A 401 from an endpoint in [credentialEndpoints] means "these credentials or
/// this token are wrong" (the API answers a wrong password with 401). Those
/// errors are passed through untouched so the screen that sent them can show
/// the server's message, instead of the user being bounced to a fresh login
/// screen with their input lost.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.onUnauthorized, required this.clearSession});

  final void Function() onUnauthorized;
  final Future<void> Function() clearSession;

  static const Set<String> credentialEndpoints = {
    Urls.authLogin,
    Urls.authGoogle,
    Urls.authRegister,
    Urls.authVerifyCode,
    Urls.authResendVerification,
    Urls.authForgotPassword,
    Urls.authResetPassword,
    // The startup token check handles its own 401 (TokenCubit).
    Urls.authMe,
  };

  static bool isCredentialEndpoint(String path) {
    var normalized = Uri.parse(path).path;
    final apiPrefix = Uri.parse(Urls.baseUrl).path;
    if (normalized.startsWith(apiPrefix)) {
      normalized = normalized.substring(apiPrefix.length);
    }
    while (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }
    return credentialEndpoints.contains(normalized);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final isUnauthorized = err.response?.statusCode == 401;
    if (!isUnauthorized || isCredentialEndpoint(err.requestOptions.path)) {
      handler.next(err);
      return;
    }

    await clearSession();
    onUnauthorized();

    // Callers already treat this resolved 401 as a failure (logout treats it
    // as "already signed out"), so the contract stays as it was.
    handler.resolve(
      Response(
        requestOptions: err.requestOptions,
        statusCode: 401,
        data: {'success': false, 'message': 'error_tryAgain'},
      ),
    );
  }
}
