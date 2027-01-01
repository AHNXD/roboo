import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/utils/google_auth_service.dart';
import 'package:roboo/features/auth/data/models/login_response_model.dart';
import 'package:roboo/features/auth/data/repos/login_repo/login_repo.dart';
import 'package:roboo/features/auth/presentation/view-model/login_cubit/login_cubit.dart';

class _FakeLoginRepo implements LoginRepo {
  _FakeLoginRepo(this.result);

  final Either<Failure, LoginResponseModel> result;

  @override
  Future<Either<Failure, LoginResponseModel>> login({
    required String email,
    required String password,
  }) async => result;

  @override
  Future<Either<Failure, LoginResponseModel>> loginWithGoogle({
    required String idToken,
  }) async => result;
}

Future<LoginState> _loginWith(Failure failure) async {
  final cubit = LoginCubit(_FakeLoginRepo(left(failure)), GoogleAuthService());
  await cubit.login(email: 'a@b.c', password: 'x');
  final state = cubit.state;
  await cubit.close();
  return state;
}

void main() {
  test('wrong credentials show one generic, translated message', () async {
    final state = await _loginWith(const UnauthorizedFailure('auth.whatever'));
    expect(state, isA<LoginError>());
    expect((state as LoginError).errorMsg, 'login_invalid_credentials');
  });

  test('other failures keep their own message key', () async {
    final state = await _loginWith(const NetworkFailure('noInternet'));
    expect((state as LoginError).errorMsg, 'noInternet');
  });

  test('an account bound to another phone offers to move it', () async {
    final state = await _loginWith(const DeviceMismatchFailure());
    expect(state, isA<LoginDeviceMismatch>());
    final mismatch = state as LoginDeviceMismatch;
    expect(mismatch.email, 'a@b.c');
    expect(mismatch.password, 'x');
  });
}
