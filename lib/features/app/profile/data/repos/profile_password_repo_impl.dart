import 'package:dartz/dartz.dart';

import '../../../../../core/Api_services/api_services.dart';
import '../../../../../core/Api_services/urls.dart';
import '../../../../../core/errors/error_handler.dart';
import '../../../../../core/errors/failuer.dart';
import '../../../../../core/session/session_store.dart';
import '../models/profile_password_update_response_model.dart';
import 'profile_password_repo.dart';

class ProfilePasswordRepoImpl implements ProfilePasswordRepo {
  final ApiServices _apiServices;

  final SessionStore _session;

  ProfilePasswordRepoImpl(this._apiServices, this._session);

  @override
  Future<Either<Failure, String>> requestPasswordUpdateCode() async {
    try {
      final resp = await _apiServices.post(
        endPoint: Urls.authRequestPasswordUpdate,
        data: <String, dynamic>{},
      );

      if (resp.statusCode == 200 && resp.data['success'] == true) {
        return right(resp.data['message']?.toString() ?? '');
      }

      return left(
        ServerFailure(
          resp.data['message']?.toString() ?? ErrorHandler.defaultMessage(),
        ),
      );
    } catch (e) {
      return left(ErrorHandler.handle(e));
    }
  }

  @override
  Future<Either<Failure, ProfilePasswordUpdateResponseModel>> updatePassword({
    required String code,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      final resp = await _apiServices.post(
        endPoint: Urls.authUpdatePassword,
        data: {
          'code': code,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      );

      if (resp.statusCode == 200 && resp.data['success'] == true) {
        final response = ProfilePasswordUpdateResponseModel.fromJson(resp.data);

        if (response.token.isEmpty) {
          return left(ServerFailure(ErrorHandler.defaultMessage()));
        }

        await _session.save(
          token: response.token,
          userJson: response.user.toJson(),
        );

        return right(response);
      }

      return left(
        ServerFailure(
          resp.data['message']?.toString() ?? ErrorHandler.defaultMessage(),
        ),
      );
    } catch (e) {
      return left(ErrorHandler.handle(e));
    }
  }
}
