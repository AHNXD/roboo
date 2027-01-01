import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/errors/failuer.dart';
import '../../../data/models/login_response_model.dart';
import '../../../../../core/utils/google_auth_service.dart';
import '../../../data/repos/login_repo/login_repo.dart';
import '../../../../../core/utils/safe_emit.dart';

part 'login_state.dart';

class LoginCubit extends Cubit<LoginState> with SafeEmit<LoginState> {
  final LoginRepo _loginRepo;
  final GoogleAuthService _googleAuthService;

  LoginCubit(this._loginRepo, this._googleAuthService) : super(LoginInitial());

  Future<void> login({required String email, required String password}) async {
    emit(LoginLoading());
    final resp = await _loginRepo.login(email: email, password: password);
    resp.fold(
      (failure) {
        if (failure is DeviceMismatchFailure) {
          emit(LoginDeviceMismatch(email: email, password: password));
          return;
        }
        // The API answers wrong credentials with 401 and a message that must
        // not reveal whether the email exists; show one fixed sentence.
        emit(
          LoginError(
            errorMsg: failure is UnauthorizedFailure
                ? 'login_invalid_credentials'
                : failure.message,
          ),
        );
      },
      (loginResponse) {
        if (loginResponse.mustVerify) {
          final verifiedEmail = loginResponse.user.email;
          emit(
            LoginNeedsVerification(
              email: verifiedEmail?.isNotEmpty == true ? verifiedEmail! : email,
            ),
          );
          return;
        }

        emit(LoginSuccess(loginResponse: loginResponse));
      },
    );
  }

  /// Google account picker first, then the ID token goes to `auth/google`.
  Future<void> loginWithGoogle() async {
    emit(LoginLoading());

    final googleResult = await _googleAuthService.signIn();
    switch (googleResult) {
      case GoogleAuthCancelled():
        // Dismissing the sheet is not a failure; just return to the form.
        emit(LoginInitial());
        return;
      case GoogleAuthFailure(:final messageKey):
        emit(LoginError(errorMsg: messageKey));
        return;
      case GoogleAuthSuccess(:final idToken):
        final resp = await _loginRepo.loginWithGoogle(idToken: idToken);
        resp.fold(
          (failure) => emit(
            failure is DeviceMismatchFailure
                ? const LoginDeviceMismatch()
                : LoginError(errorMsg: failure.message),
          ),
          (loginResponse) {
            if (loginResponse.mustVerify) {
              final verifiedEmail = loginResponse.user.email;
              emit(LoginNeedsVerification(email: verifiedEmail ?? ''));
              return;
            }

            emit(LoginSuccess(loginResponse: loginResponse));
          },
        );
    }
  }
}
