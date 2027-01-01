import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/features/app/quizes/data/local/quiz_attempt_store.dart';
import 'package:roboo/features/app/quizes/presentation/view-model/quiz_cubit/quiz_cubit.dart';

import 'fake_quiz.dart';

void main() {
  late FakeQuizzesRepo repo;
  late FakeQuizAttemptStore store;
  late DateTime clock;
  late QuizCubit cubit;

  QuizCubit makeCubit() => QuizCubit(repo, attempts: store, now: () => clock);

  setUp(() {
    repo = FakeQuizzesRepo();
    store = FakeQuizAttemptStore();
    clock = DateTime(2027, 1, 1, 10);
    cubit = makeCubit();
  });
  tearDown(() => cubit.close());

  test('opening a quiz waits on the ready page; nothing is saved', () async {
    await cubit.getQuiz(7);

    expect(cubit.state, isA<QuizReady>());
    expect(store.saved, isEmpty);
  });

  test('start shows the first question with the full time and saves the '
      'start', () async {
    await cubit.getQuiz(7);
    cubit.start();

    final state = cubit.state as QuizQuestionLoaded;
    expect(state.questionIndex, 0);
    expect(state.remainingSeconds, 5 * 60);
    expect(store.saved[7]?.startedAt, clock);
  });

  test('start does nothing before the quiz is ready', () {
    cubit.start();
    expect(cubit.state, isA<QuizInitial>());
    expect(store.saved, isEmpty);
  });

  test('answers and position are saved as the student goes', () async {
    await cubit.getQuiz(7);
    cubit.start();
    cubit.selectAnswer(11);
    cubit.goToNextQuestion();
    cubit.selectAnswer(22);

    final saved = store.saved[7]!;
    expect(saved.answers, {1: 11});
    expect(saved.questionIndex, 1);
    expect(saved.selectedAnswerId, 22);
  });

  test('coming back resumes where the student left, and the time spent away '
      'counts', () async {
    await cubit.getQuiz(7);
    cubit.start();
    cubit.selectAnswer(11);
    cubit.goToNextQuestion();
    await cubit.close();

    clock = clock.add(const Duration(minutes: 2));
    cubit = makeCubit();
    await cubit.getQuiz(7);

    final state = cubit.state as QuizQuestionLoaded;
    expect(state.questionIndex, 1);
    expect(state.remainingSeconds, 3 * 60);
  });

  test('time that ran out while away hands in what was answered', () async {
    store.saved[7] = QuizAttempt(
      startedAt: clock.subtract(const Duration(minutes: 6)),
      answers: const {1: 11},
      questionIndex: 1,
      selectedAnswerId: 21,
    );

    await cubit.getQuiz(7);

    final state = cubit.state as QuizCompleted;
    expect(state.isTimeUp, isTrue);
    expect(state.answers, {1: 11, 2: 21});
    // Kept until the result screen has handed it in.
    expect(store.saved, contains(7));
  });

  test('time that ran out with nothing answered ends the attempt', () async {
    store.saved[7] = QuizAttempt(
      startedAt: clock.subtract(const Duration(minutes: 6)),
    );

    await cubit.getQuiz(7);

    expect(cubit.state, isA<QuizTimeExpired>());
    expect(store.saved, isEmpty);
  });

  test('an untimed quiz resumes whatever the time', () async {
    repo.quiz = sampleQuiz(timeLimit: 0);
    store.saved[7] = QuizAttempt(
      startedAt: clock.subtract(const Duration(days: 3)),
      questionIndex: 2,
    );

    await cubit.getQuiz(7);

    final state = cubit.state as QuizQuestionLoaded;
    expect(state.questionIndex, 2);
    expect(state.remainingSeconds, isNull);
  });

  test(
    'a saved position past the end (the quiz changed) starts over',
    () async {
      store.saved[7] = QuizAttempt(startedAt: clock, questionIndex: 9);

      await cubit.getQuiz(7);

      expect(cubit.state, isA<QuizReady>());
    },
  );

  test('finishing the last question completes with every answer', () async {
    await cubit.getQuiz(7);
    cubit.start();
    for (final answer in [11, 21, 31]) {
      cubit.selectAnswer(answer);
      cubit.goToNextQuestion();
    }

    final state = cubit.state as QuizCompleted;
    expect(state.answers, {1: 11, 2: 21, 3: 31});
    expect(state.isTimeUp, isFalse);
  });

  group('review before handing in', () {
    Future<void> reachReview() async {
      await cubit.getQuiz(7);
      cubit.start();
      for (final answer in [11, 21]) {
        cubit.selectAnswer(answer);
        cubit.goToNextQuestion();
      }
      cubit.selectAnswer(31);
      cubit.review();
    }

    test('lists every answer, the last one included', () async {
      await reachReview();
      final state = cubit.state as QuizReviewing;
      expect(state.answers, {1: 11, 2: 21, 3: 31});
      expect(state.questions, hasLength(3));
      expect(state.remainingSeconds, 5 * 60);
    });

    test(
      'a changed answer comes back to the review and is handed in',
      () async {
        await reachReview();
        cubit.editQuestion(0);
        var question = cubit.state as QuizQuestionLoaded;
        expect(question.questionIndex, 0);
        expect(question.selectedAnswerId, 11, reason: 'shows what was chosen');
        expect(question.isReviewing, isTrue);

        cubit.selectAnswer(12);
        cubit.goToNextQuestion();
        expect((cubit.state as QuizReviewing).answers, {1: 12, 2: 21, 3: 31});

        // The last question does not hand in by itself any more.
        cubit.editQuestion(2);
        question = cubit.state as QuizQuestionLoaded;
        expect(question.isLastQuestion, isTrue);
        cubit.goToNextQuestion();
        expect(cubit.state, isA<QuizReviewing>());

        cubit.finish();
        expect((cubit.state as QuizCompleted).answers, {1: 12, 2: 21, 3: 31});
      },
    );

    test('closing the app keeps the review, and a change made in it', () async {
      await reachReview();
      cubit.editQuestion(1);
      cubit.selectAnswer(22);
      await cubit.close();

      cubit = makeCubit();
      await cubit.getQuiz(7);
      expect((cubit.state as QuizReviewing).answers, {1: 11, 2: 22, 3: 31});
    });

    test('nothing reopens a quiz whose time ran out', () async {
      store.saved[7] = QuizAttempt(
        startedAt: clock.subtract(const Duration(minutes: 6)),
        answers: const {1: 11},
      );
      await cubit.getQuiz(7);
      final done = cubit.state;
      expect(done, isA<QuizCompleted>());
      cubit
        ..review()
        ..finish()
        ..goToNextQuestion();
      expect(cubit.state, same(done));
    });
  });

  group('QuizAttempt', () {
    test('survives a JSON round trip', () {
      final attempt = QuizAttempt(
        startedAt: DateTime.fromMillisecondsSinceEpoch(1798700000000),
        answers: const {1: 11, 2: 22},
        questionIndex: 2,
        selectedAnswerId: 31,
      );

      final back = QuizAttempt.tryParse(jsonEncode(attempt.toJson()))!;

      expect(back.startedAt, attempt.startedAt);
      expect(back.answers, attempt.answers);
      expect(back.questionIndex, 2);
      expect(back.selectedAnswerId, 31);
    });

    test('anything else reads as no attempt', () {
      expect(QuizAttempt.tryParse(null), isNull);
      expect(QuizAttempt.tryParse('not json'), isNull);
      expect(QuizAttempt.tryParse('{"answers":{}}'), isNull);
      expect(QuizAttempt.tryParse(42), isNull);
    });
  });
}
