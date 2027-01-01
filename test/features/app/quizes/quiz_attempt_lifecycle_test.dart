import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/features/app/profile/data/repos/profile_repo.dart';
import 'package:roboo/features/app/quizes/data/local/quiz_attempt_store.dart';
import 'package:roboo/features/app/quizes/data/models/quiz_result_model.dart';
import 'package:roboo/features/app/quizes/presentation/view-model/quiz_result_cubit/quiz_result_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_quiz.dart';

/// Only [getProfile] is reached, and only after points were earned.
class _UnusedProfileRepo implements ProfileRepo {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future.value(left(const UnknownFailure('unused')));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PrefsQuizAttemptStore', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'other': 'kept'});
      await CacheHelper.init();
    });

    test('saves, loads and clears one quiz', () async {
      final store = PrefsQuizAttemptStore();
      final attempt = QuizAttempt(
        startedAt: DateTime(2027, 1, 1, 10),
        answers: const {1: 11},
      );

      await store.save(7, attempt);
      expect(store.load(7)?.answers, {1: 11});
      expect(store.load(8), isNull);

      await store.clear(7);
      expect(store.load(7), isNull);
    });

    test('clearAll removes every attempt and nothing else', () async {
      final store = PrefsQuizAttemptStore();
      await store.save(7, QuizAttempt(startedAt: DateTime(2027)));
      await store.save(8, QuizAttempt(startedAt: DateTime(2027)));

      await store.clearAll();

      expect(store.load(7), isNull);
      expect(store.load(8), isNull);
      expect(CacheHelper.getData(key: 'other'), 'kept');
    });
  });

  group('QuizResultCubit and the saved attempt', () {
    late FakeQuizAttemptStore store;

    setUp(() {
      store = FakeQuizAttemptStore()
        ..saved[7] = QuizAttempt(startedAt: DateTime(2027));
    });

    Future<void> submitWith(Either<Failure, QuizResultModel> result) async {
      final cubit = QuizResultCubit(
        FakeQuizzesRepo(submitResult: result),
        _UnusedProfileRepo(),
        attempts: store,
      );
      await cubit.submitQuiz(quizId: 7, answers: const {1: 11});
      await cubit.close();
    }

    test('is forgotten once the quiz is graded', () async {
      await submitWith(
        right(
          const QuizResultModel(
            isSuccess: true,
            score: 1,
            total: 3,
            pointsEarned: 0,
            isPerfect: false,
          ),
        ),
      );
      expect(store.saved, isEmpty);
    });

    test('is forgotten when the server refuses it', () async {
      await submitWith(left(const ValidationFailure('quiz.already_solved')));
      expect(store.saved, isEmpty);
    });

    test('is kept when the request did not get through', () async {
      await submitWith(left(const NetworkFailure('no_internet')));
      expect(store.saved, contains(7));
    });
  });
}
