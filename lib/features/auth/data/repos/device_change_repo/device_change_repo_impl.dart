import 'package:dartz/dartz.dart';

import '../../../../../core/Api_services/api_services.dart';
import '../../../../../core/Api_services/urls.dart';
import '../../../../../core/errors/error_handler.dart';
import '../../../../../core/errors/failuer.dart';
import '../../../../../core/session/session_store.dart';
import '../../models/login_response_model.dart';
import 'device_change_repo.dart';

class DeviceChangeRepoImpl implements DeviceChangeRepo {
  final ApiServices _apiServices;
  final SessionStore _session;

  DeviceChangeRepoImpl(this._apiServices, this._session);

  @override
  Future<Either<Failure, String>> requestCode({
    required String email,
    required String password,
  }) async {
    try {
      final resp = await _apiServices.post(
        endPoint: Urls.authDeviceChangeRequest,
        data: {'email': email, 'password': password},
      );
      final body = resp.data;
      if (resp.statusCode == 200 &&
          body is Map<String, dynamic> &&
          body['success'] == true) {
        final data = body['data'];
        final challenge = data is Map ? data['challenge']?.toString() : null;
        if (challenge == null || challenge.isEmpty) {
          return left(ServerFailure(ErrorHandler.defaultMessage()));
        }
        return right(challenge);
      }
      return left(_failureFrom(resp.statusCode, body));
    } catch (e) {
      return left(ErrorHandler.handle(e));
    }
  }

  @override
  Future<Either<Failure, LoginResponseModel>> confirm({
    required String challenge,
    required String code,
  }) async {
    try {
      final resp = await _apiServices.post(
        endPoint: Urls.authDeviceChange,
        data: {'challenge': challenge, 'code': code},
      );
      final body = resp.data;
      if (resp.statusCode == 200 &&
          body is Map<String, dynamic> &&
          body['success'] == true) {
        final response = LoginResponseModel.fromJson(body);
        if (response.token.isEmpty) {
          return left(ServerFailure(ErrorHandler.defaultMessage()));
        }
        await _session.save(
          token: response.token,
          userJson: response.user.toJson(),
        );
        return right(response);
      }
      return left(_failureFrom(resp.statusCode, body));
    } catch (e) {
      return left(ErrorHandler.handle(e));
    }
  }

  static Failure _failureFrom(int? statusCode, dynamic body) {
    final message = body is Map<String, dynamic>
        ? body['message']?.toString()
        : null;
    final key = (message == null || message.isEmpty)
        ? ErrorHandler.defaultMessage()
        : message;
    return statusCode == 401 ? UnauthorizedFailure(key) : ServerFailure(key);
  }
}
