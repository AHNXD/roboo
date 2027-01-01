import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/features/app/quizes/data/local/quiz_attempt_store.dart';
import 'package:roboo/features/app/quizes/data/repos/quizzes_repo.dart';
import 'package:roboo/features/app/quizes/presentation/view/quiz_result_screen.dart';
import 'package:roboo/features/app/quizes/presentation/view/quiz_screen.dart';

import '../../../helpers/localized_app.dart';
import 'fake_quiz.dart';

void main() {
  const capture = MethodChannel('com.flutterplaza.no_screenshot_methods');
  late FakeQuizAttemptStore store;
  late List<String> captureCalls;
  late QuizResultArgs? handedIn;

  setUp(() async {
    await getit.reset();
    store = FakeQuizAttemptStore();
    getit.registerSingleton<QuizzesRepo>(FakeQuizzesRepo());
    getit.registerSingleton<QuizAttemptStore>(store);
    handedIn = null;
    captureCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(capture, (call) async {
          captureCalls.add(call.method);
          return true;
        });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(capture, null);
    await getit.reset();
  });

  Future<void> open(WidgetTester tester) async {
    await pumpLocalized(
      tester,
      const Text('home'),
      routes: {
        QuizResultScreen.routeName: (context) {
          handedIn = QuizResultArgs.from(
            ModalRoute.of(context)!.settings.arguments,
          );
          return const Scaffold(body: Text('result'));
        },
      },
    );
    unawaited(
      Navigator.of(tester.element(find.text('home'))).push(
        MaterialPageRoute<void>(builder: (_) => const QuizScreen(quizId: 7)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('answers are checked and changed before handing in', (
    tester,
  ) async {
    store.saved[7] = QuizAttempt(
      startedAt: DateTime.now(),
      answers: const {1: 11, 2: 21},
      questionIndex: 2,
    );
    await open(tester);
    await tap(tester, 'A');
    await tap(tester, 'Finish');
    await tap(tester, 'Review answers');
    expect(find.text('Answer review'), findsOneWidget);
    expect(find.text('A'), findsNWidgets(3));

    await tap(tester, 'Q1');
    await tap(tester, 'B');
    await tap(tester, 'Back to review');
    expect(find.text('B'), findsOneWidget);
    expect(handedIn, isNull);

    await tap(tester, 'Finish');
    await tester.tap(find.text('Finish').last);
    await tester.pumpAndSettle();
    expect(handedIn!.answers, {1: 12, 2: 21, 3: 31});
  });

  testWidgets('a quiz cannot be captured, and leaving it lifts that', (
    tester,
  ) async {
    await open(tester);
    expect(captureCalls, ['screenshotOff']);
    Navigator.of(tester.element(find.byType(QuizScreen))).pop();
    await tester.pumpAndSettle();
    expect(captureCalls, ['screenshotOff', 'screenshotOn']);
  });

  testWidgets('time running out under the "finish?" dialog leaves no quiz '
      'behind the result', (tester) async {
    store.saved[7] = QuizAttempt(
      startedAt: DateTime.now().subtract(
        const Duration(minutes: 4, seconds: 57),
      ),
      answers: const {1: 11, 2: 21},
      questionIndex: 2,
    );
    await open(tester);
    await tap(tester, 'A');
    await tap(tester, 'Finish');
    expect(find.text('Review answers'), findsOneWidget);

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 3100)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(handedIn!.answers, {1: 11, 2: 21, 3: 31});
    expect(find.text('result'), findsOneWidget);

    Navigator.of(tester.element(find.text('result'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(QuizScreen), findsNothing);
  });
}
