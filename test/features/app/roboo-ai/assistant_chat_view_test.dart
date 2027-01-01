import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/widgets/custom_send_button.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view-model/assistant_cubit/assistant_cubit.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view/roboo_ai_screen.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view/widgets/suggestion_chips_list_widget.dart';

import '../../../helpers/localized_app.dart';
import 'fake_assistant_repo.dart';

void main() {
  late FakeAssistantRepo repo;
  late AssistantCubit cubit;
  late DateTime now;

  Future<void> open(WidgetTester tester, {String language = 'en'}) async {
    repo = FakeAssistantRepo();
    now = DateTime(2027);
    cubit = AssistantCubit(repo, now: () => now);
    addTearDown(cubit.close);
    await pumpLocalized(
      tester,
      BlocProvider.value(value: cubit, child: const AssistantChatView()),
      locale: Locale(language),
    );
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextFormField), text);
    await tester.tap(find.byType(CustomSendButton));
    await tester.pump();
  }

  bool canSend(WidgetTester tester) =>
      tester.widget<CustomSendButton>(find.byType(CustomSendButton)).onTap !=
      null;

  testWidgets('shows the question, the wait, the reply and what is left', (
    tester,
  ) async {
    await open(tester);
    await send(tester, 'Which courses are there?');
    expect(find.text('Which courses are there?'), findsOneWidget);
    expect(find.text('Roboo is thinking…'), findsOneWidget);
    expect(canSend(tester), isFalse);

    // Typed while waiting: kept for later.
    await tester.enterText(find.byType(TextFormField), 'next');
    repo.reply('لدينا ثلاث دورات في Python.', remaining: 17);
    await tester.pumpAndSettle();
    expect(find.text('Roboo is thinking…'), findsNothing);
    expect(find.text('Questions left today: 17'), findsOneWidget);
    expect(find.text('next'), findsOneWidget);
    expect(canSend(tester), isTrue);
    expect(
      tester
          .widget<Text>(find.text('لدينا ثلاث دورات في Python.'))
          .textDirection,
      TextDirection.rtl,
      reason: 'an Arabic reply reads right to left in the English app',
    );
  });

  testWidgets('a reply keeps its lines and emoji', (tester) async {
    await open(tester, language: 'ar');
    await send(tester, '123');
    const reply = 'أهلاً وسهلاً! 👋\n🤖 الروبوتيك للمبتدئين\n💻 بايثون';
    repo.reply(reply);
    await tester.pumpAndSettle();
    final text = find.text(reply);
    expect(text, findsOneWidget);
    expect(tester.widget<Text>(text).maxLines, isNull);
    expect(tester.widget<Text>(text).textDirection, TextDirection.rtl);
    // Three lines; one takes about 22 px (14 px text at a height of 1.6).
    expect(tester.getSize(text).height, greaterThan(2.5 * 22));
  });

  testWidgets('a suggestion is a real question', (tester) async {
    await open(tester);
    await tester.tap(find.text('How do I start learning robotics?'));
    await tester.pump();
    expect(repo.asked, ['How do I start learning robotics?']);
  });

  testWidgets('suggestions keep a gap from both screen edges', (tester) async {
    await open(tester, language: 'ar');
    final list = find.byType(SuggestionChipsList);
    final cards = find.descendant(
      of: list,
      matching: find.byType(GestureDetector),
    );
    final screen = tester.getRect(list);
    double gapLeft() => tester
        .widgetList(cards)
        .map((card) => tester.getRect(find.byWidget(card)).left - screen.left)
        .reduce(min);
    double gapRight() => tester
        .widgetList(cards)
        .map((card) => screen.right - tester.getRect(find.byWidget(card)).right)
        .reduce(min);

    final startsLeft = gapLeft() >= 0;
    expect(startsLeft ? gapLeft() : gapRight(), 16);
    await tester.drag(list, Offset(startsLeft ? -5000 : 5000, 0));
    await tester.pumpAndSettle();
    expect(startsLeft ? gapRight() : gapLeft(), 16);
  });

  testWidgets('the daily limit shows the server\'s text and blocks sending', (
    tester,
  ) async {
    await open(tester, language: 'ar');
    await send(tester, 'سؤال');
    repo.fail(
      const RateLimitedFailure(
        'استخدمت كل أسئلتك لهذا اليوم. عُد غداً.',
        retryAfter: Duration(hours: 9, seconds: 5),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(
      find.text('استخدمت كل أسئلتك لهذا اليوم. عُد غداً.'),
      findsOneWidget,
    );
    expect(find.text('يمكنك السؤال من جديد بعد 9:00:05'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsNothing);
    expect(canSend(tester), isFalse);

    now = now.add(const Duration(hours: 10));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(canSend(tester), isTrue);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });

  testWidgets('retry after an outage gets the reply', (tester) async {
    await open(tester);
    await send(tester, 'Hello');
    repo.fail(const ServerFailure('The assistant is unavailable right now.'));
    await tester.pumpAndSettle();
    expect(
      find.text('The assistant is unavailable right now.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Retry'));
    await tester.pump();
    repo.reply('Hi!');
    await tester.pumpAndSettle();
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('Hi!'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('our own error keys are translated', (tester) async {
    await open(tester, language: 'ar');
    await send(tester, 'سؤال');
    repo.fail(const NetworkFailure('noInternet'));
    await tester.pumpAndSettle();
    expect(find.text('noInternet'), findsNothing);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });

  testWidgets('a question stops at 500 characters and says so', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextFormField), 'a' * 600);
    await tester.pump();
    expect(find.text('A question can be up to 500 characters'), findsOneWidget);
    await tester.tap(find.byType(CustomSendButton));
    await tester.pump();
    expect(repo.asked.single, hasLength(500));
  });
}
