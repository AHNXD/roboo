import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/features/app/roboo-ai/data/models/assistant_reply_model.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view-model/assistant_cubit/assistant_cubit.dart';

import 'fake_assistant_repo.dart';

void main() {
  late FakeAssistantRepo repo;
  late DateTime now;
  late AssistantCubit cubit;

  setUp(() {
    repo = FakeAssistantRepo();
    now = DateTime(2027);
    cubit = AssistantCubit(repo, now: () => now);
  });
  tearDown(() => cubit.close());

  List<String> texts() => [for (final m in cubit.state.messages) m.text];

  test('a question waits for its reply before the next one', () async {
    final asking = cubit.ask('  one ');
    expect(cubit.state, isA<AssistantAnswering>());
    await cubit.ask('two');
    await cubit.ask('   ');
    expect(repo.asked, ['one']);

    repo.reply('answer', remaining: 4);
    await asking;
    expect(cubit.state, isA<AssistantReady>());
    expect(texts(), ['one', 'answer']);
    expect(cubit.state.remainingToday, 4);
  });

  test('retry sends the same question without repeating it', () async {
    final asking = cubit.ask('one');
    repo.fail(const ServerFailure('المساعد متوقف حالياً.'));
    await asking;
    final failed = cubit.state as AssistantFailed;
    expect(failed.errorMsg, 'المساعد متوقف حالياً.');
    expect(failed.canRetry && failed.canAsk, isTrue);

    final again = cubit.retry();
    repo.reply('answer');
    await again;
    expect(repo.asked, ['one', 'one']);
    expect(texts(), ['one', 'answer']);
  });

  test('a question the server calls invalid is not offered again', () async {
    final asking = cubit.ask('one');
    repo.fail(const ValidationFailure('too long'));
    await asking;
    expect((cubit.state as AssistantFailed).canRetry, isFalse);
    await cubit.retry();
    expect(repo.asked, ['one']);
    expect(cubit.state.canAsk, isTrue);
  });

  testWidgets('a 429 blocks questions for as long as the server asks', (
    tester,
  ) async {
    unawaited(cubit.ask('one'));
    repo.fail(
      const RateLimitedFailure('wait', retryAfter: Duration(seconds: 30)),
    );
    await tester.pump();
    expect((cubit.state as AssistantFailed).secondsLeft, 30);
    await cubit.ask('two');
    await cubit.retry();
    expect(repo.asked, ['one']);

    // The timer stood still for 20 s in the background; the clock did not.
    now = now.add(const Duration(seconds: 21));
    await tester.pump(const Duration(seconds: 1));
    expect((cubit.state as AssistantFailed).secondsLeft, 9);

    now = now.add(const Duration(seconds: 9));
    await tester.pump(const Duration(seconds: 1));
    expect(cubit.state.canAsk, isTrue);
    final again = cubit.retry();
    repo.reply('answer');
    await again;
    expect(texts(), ['one', 'answer']);
  });

  test('a reply that lands after sign-out is dropped', () async {
    final asking = cubit.ask('one');
    await cubit.close();
    repo.answers.single.complete(
      right(const AssistantReplyModel(reply: 'late')),
    );
    await asking;
    expect(texts(), ['one']);
  });
}
