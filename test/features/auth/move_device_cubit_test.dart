import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/features/auth/data/models/login_response_model.dart';
import 'package:roboo/features/auth/data/repos/device_change_repo/device_change_repo.dart';
import 'package:roboo/features/auth/presentation/view-model/move_device_cubit/move_device_cubit.dart';

class _FakeRepo implements DeviceChangeRepo {
  Either<Failure, String> requestResult = right('ch-1');
  Either<Failure, LoginResponseModel> confirmResult = right(
    LoginResponseModel.fromJson({
      'success': true,
      'data': {
        'token': 't',
        'user': {'id': 1},
      },
    }),
  );

  final List<String> calls = [];

  @override
  Future<Either<Failure, String>> requestCode({
    required String email,
    required String password,
  }) async {
    calls.add('request $email $password');
    return requestResult;
  }

  @override
  Future<Either<Failure, LoginResponseModel>> confirm({
    required String challenge,
    required String code,
  }) async {
    calls.add('confirm $challenge $code');
    return confirmResult;
  }
}

void main() {
  late _FakeRepo repo;
  late MoveDeviceCubit cubit;

  setUp(() {
    repo = _FakeRepo();
    cubit = MoveDeviceCubit(repo);
  });

  tearDown(() => cubit.close());

  test('password, then code, signs in', () async {
    await cubit.requestCode(email: 'a@b.c', password: 'pw');
    expect(cubit.state, const MoveDeviceCodeSent());

    await cubit.confirm('123456');
    expect(cubit.state, isA<MoveDeviceSuccess>());
    expect(repo.calls, ['request a@b.c pw', 'confirm ch-1 123456']);
  });

  test('resend reuses the first step\'s details', () async {
    await cubit.requestCode(email: 'a@b.c', password: 'pw');
    await cubit.resendCode();

    expect(cubit.state, const MoveDeviceCodeSent(resent: true));
    expect(repo.calls.last, 'request a@b.c pw');
  });

  test('a wrong password shows the login screen\'s sentence', () async {
    repo.requestResult = left(
      const UnauthorizedFailure('auth.invalid_credentials'),
    );

    await cubit.requestCode(email: 'a@b.c', password: 'x');

    expect(
      cubit.state,
      const MoveDeviceError(
        errorMsg: 'login_invalid_credentials',
        onCodeStep: false,
      ),
    );
  });

  test('a wrong code stays on the code step and passes the wait', () async {
    await cubit.requestCode(email: 'a@b.c', password: 'pw');
    repo.confirmResult = left(
      const RateLimitedFailure(
        'auth.too_many_attempts',
        retryAfter: Duration(seconds: 60),
      ),
    );

    await cubit.confirm('000000');

    expect(
      cubit.state,
      const MoveDeviceError(
        errorMsg: 'auth.too_many_attempts',
        onCodeStep: true,
        retryAfter: Duration(seconds: 60),
      ),
    );
  });

  test('confirm without a challenge does nothing', () async {
    await cubit.confirm('123456');
    expect(cubit.state, isA<MoveDeviceInitial>());
    expect(repo.calls, isEmpty);
  });
}
