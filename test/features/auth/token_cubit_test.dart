import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/features/auth/data/models/login_response_model.dart';
import 'package:roboo/features/auth/data/repos/token_repo/token_repo.dart';
import 'package:roboo/features/auth/presentation/view-model/token_cubit/token_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_session.dart';

class _FakeTokenRepo implements TokenRepo {
  _FakeTokenRepo(this.result);

  final Either<Failure, LoginUserModel> result;
  int calls = 0;

  @override
  Future<Either<Failure, LoginUserModel>> cheackToken() async {
    calls++;
    return result;
  }
}

Future<(TokenState, FakeTokenVault, _FakeTokenRepo)> _run({
  required String? storedToken,
  required Either<Failure, LoginUserModel> repoResult,
}) async {
  final vault = FakeTokenVault(storedToken);
  final session = SessionStore(vault);
  await session.load();
  final repo = _FakeTokenRepo(repoResult);
  final cubit = TokenCubit(repo, session);
  await cubit.cheackToken();
  final state = cubit.state;
  await cubit.close();
  return (state, vault, repo);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
  });

  test(
    'no stored token goes straight to signed-out, without a request',
    () async {
      final (state, _, repo) = await _run(
        storedToken: null,
        repoResult: right(const LoginUserModel()),
      );
      expect(state, isA<IsNotVaildToken>());
      expect(repo.calls, 0);
    },
  );

  test('a valid token keeps the session', () async {
    final (state, vault, _) = await _run(
      storedToken: 't',
      repoResult: right(const LoginUserModel()),
    );
    expect(state, isA<IsVaildToken>());
    expect(vault.stored, 't');
  });

  test('a rejected token (401) ends the session', () async {
    final (state, vault, _) = await _run(
      storedToken: 't',
      repoResult: left(const UnauthorizedFailure('auth.unauthenticated')),
    );
    expect(state, isA<IsNotVaildToken>());
    expect(vault.stored, isNull);
  });

  test('being offline at startup does not log the user out', () async {
    final (state, vault, _) = await _run(
      storedToken: 't',
      repoResult: left(const NetworkFailure('noInternet')),
    );
    expect(state, isA<IsVaildToken>());
    expect(vault.stored, 't');
  });

  test('a server error at startup does not log the user out', () async {
    final (state, vault, _) = await _run(
      storedToken: 't',
      repoResult: left(const ServerFailure('serverError')),
    );
    expect(state, isA<IsVaildToken>());
    expect(vault.stored, 't');
  });
}
