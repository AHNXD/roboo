import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failuer.dart';
import '../../../../../core/session/session_store.dart';
import '../../../../../core/utils/safe_emit.dart';
import '../../../data/models/login_response_model.dart';
import '../../../data/repos/token_repo/token_repo.dart';

part 'token_state.dart';

/// Startup check of the stored session.
///
/// Only an explicit 401 from `auth/me` ends the session. When the check
/// cannot complete (offline, timeout, server error) the user stays signed in
/// and each screen reports its own loading error, instead of an offline app
/// start silently logging them out.
class TokenCubit extends Cubit<TokenState> with SafeEmit<TokenState> {
  final TokenRepo _tokenRepo;
  final SessionStore _session;

  TokenCubit(this._tokenRepo, this._session) : super(TokenInitial());

  Future<void> cheackToken() async {
    emit(TokenLoadingState());

    if (!_session.hasSession) {
      emit(IsNotVaildToken());
      return;
    }

    final result = await _tokenRepo.cheackToken();
    final failure = result.fold<Failure?>((failure) => failure, (_) => null);

    if (failure is UnauthorizedFailure) {
      await _session.clear();
      emit(IsNotVaildToken());
      return;
    }

    if (failure is MaintenanceFailure ||
        failure is DeviceMismatchFailure ||
        failure is AppUpdateRequiredFailure) {
      emit(TokenBlocked());
      return;
    }

    emit(IsVaildToken(user: result.fold((_) => null, (user) => user)));
  }
}
