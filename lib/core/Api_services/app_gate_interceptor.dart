import 'package:dio/dio.dart';

import '../errors/error_handler.dart';
import '../errors/failuer.dart';
import 'auth_interceptor.dart';
import 'urls.dart';

/// What the app does when an answer takes over the whole app, whatever screen
/// sent the request. Implemented by `AppGate`.
abstract interface class AppGateHandler {
  /// `503 app.maintenance`: full-screen maintenance page. Never signs out.
  void onMaintenance(MaintenanceFailure info);

  /// `403 auth.device_mismatch` / `403 auth.app_update_required` on a
  /// signed-in request: this phone cannot use the session.
  void onDeviceBlocked(ServerFailure failure);

  /// `403 profile.incomplete`: ask for the missing details.
  void onProfileIncomplete(List<String> missingFields);
}

/// Spots the answers listed in the API's "Errors any request can return" and
/// hands them to [AppGateHandler]. The error still reaches the caller
/// unchanged, so the screen that sent the request ends in its error state.
class AppGateInterceptor extends Interceptor {
  AppGateInterceptor(this._gate);

  final AppGateHandler _gate;

  /// A device answer here belongs to the sign-in screen that sent it (it
  /// offers "move the account to this phone" itself).
  static const Set<String> signInEndpoints = {
    Urls.authLogin,
    Urls.authGoogle,
    Urls.authRegister,
    Urls.authVerifyCode,
    Urls.authResendVerification,
    Urls.authForgotPassword,
    Urls.authResetPassword,
    Urls.authDeviceChangeRequest,
    Urls.authDeviceChange,
  };

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final response = err.response;
    final status = response?.statusCode;
    final data = response?.data;

    if (status == 503 && ErrorHandler.isMaintenance(data)) {
      _gate.onMaintenance(ErrorHandler.maintenanceFrom(data));
    } else if (status == 403) {
      final endpoint = apiEndpointOf(err.requestOptions.path);
      final failure = ErrorHandler.handle(err);
      if ((failure is DeviceMismatchFailure ||
              failure is AppUpdateRequiredFailure) &&
          !signInEndpoints.contains(endpoint)) {
        _gate.onDeviceBlocked(failure as ServerFailure);
      } else if (failure is ProfileIncompleteFailure &&
          endpoint != Urls.authProfile) {
        _gate.onProfileIncomplete(failure.missingFields);
      }
    }

    handler.next(err);
  }
}
