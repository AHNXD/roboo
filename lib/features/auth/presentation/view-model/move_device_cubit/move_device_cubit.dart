import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failuer.dart';
import '../../../../../core/utils/safe_emit.dart';
import '../../../data/models/login_response_model.dart';
import '../../../data/repos/device_change_repo/device_change_repo.dart';

part 'move_device_state.dart';

/// The two-step "move the account to this phone": password → e-mailed code.
class MoveDeviceCubit extends Cubit<MoveDeviceState>
    with SafeEmit<MoveDeviceState> {
  MoveDeviceCubit(this._repo) : super(MoveDeviceInitial());

  final DeviceChangeRepo _repo;

  String? _challenge;
  String _email = '';
  String _password = '';

  bool get hasChallenge => _challenge != null;

  Future<void> requestCode({
    required String email,
    required String password,
  }) async {
    _email = email;
    _password = password;
    await _request(resent: false);
  }

  /// Sends the code again with the details from step 1.
  Future<void> resendCode() => _request(resent: true);

  Future<void> _request({required bool resent}) async {
    emit(MoveDeviceRequesting());
    final result = await _repo.requestCode(email: _email, password: _password);
    result.fold(
      (failure) => emit(
        MoveDeviceError(
          errorMsg: _messageOf(failure),
          onCodeStep: resent,
          retryAfter: failure is RateLimitedFailure ? failure.retryAfter : null,
        ),
      ),
      (challenge) {
        _challenge = challenge;
        emit(MoveDeviceCodeSent(resent: resent));
      },
    );
  }

  Future<void> confirm(String code) async {
    final challenge = _challenge;
    if (challenge == null) return;

    emit(MoveDeviceConfirming());
    final result = await _repo.confirm(challenge: challenge, code: code);
    result.fold(
      (failure) => emit(
        MoveDeviceError(
          errorMsg: _messageOf(failure),
          onCodeStep: true,
          retryAfter: failure is RateLimitedFailure ? failure.retryAfter : null,
        ),
      ),
      (response) => emit(MoveDeviceSuccess(response.user)),
    );
  }

  /// A wrong password answers 401 with a key that does not say whether the
  /// e-mail exists; show the same sentence as the login screen.
  static String _messageOf(Failure failure) => failure is UnauthorizedFailure
      ? 'login_invalid_credentials'
      : failure.message;
}
