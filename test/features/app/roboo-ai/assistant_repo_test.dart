import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/api_services.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/locale/locale_cubit.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/features/app/roboo-ai/data/models/assistant_reply_model.dart';
import 'package:roboo/features/app/roboo-ai/data/repos/assistant_repo_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_http.dart';
import '../../../helpers/fake_session.dart';

/// The contract in `docs/mobile-api-update-2027-01.md`, section 3.
void main() {
  late FakeHttpAdapter adapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
  });

  Future<Object> ask(FakeReply reply) async {
    adapter = FakeHttpAdapter({'assistant/chat': reply});
    final repo = AssistantRepoImpl(
      ApiServices(
        Dio()..httpClientAdapter = adapter,
        SessionStore(FakeTokenVault()),
        logRequests: false,
      ),
    );
    final result = await repo.ask('شو الدورات الموجودة؟');
    return result.fold((failure) => failure, (answer) => answer);
  }

  FakeReply refusal(
    int status,
    String message, {
    Map<String, String> headers = const {},
  }) => FakeReply(status, {
    'success': false,
    'message': message,
    'data': null,
  }, headers: headers);

  test('a request carries the language chosen in the app', () async {
    const reply = FakeReply(200, {
      'success': true,
      'data': {'reply': 'Hi', 'on_topic': true},
    });
    for (final language in ['ar', 'en']) {
      await LocaleCubit().changeLanguage(language);
      await ask(reply);
      expect(adapter.requests.single.headers['Accept-Language'], language);
    }
  });

  test('sends the question and reads the reply', () async {
    final answer =
        await ask(
              const FakeReply(200, {
                'success': true,
                'message': 'Assistant replied successfully',
                'data': {
                  'reply': 'عنا ثلاث دورات.',
                  'on_topic': true,
                  'remaining_today': 17,
                },
              }),
            )
            as AssistantReplyModel;
    expect(answer.reply, 'عنا ثلاث دورات.');
    expect(answer.remainingToday, 17);

    final request = adapter.requests.single;
    expect(request.data, {'message': 'شو الدورات الموجودة؟'});
    // Giving up early would cost the student a counted question.
    expect(request.receiveTimeout, greaterThan(const Duration(seconds: 30)));
  });

  test('an off-topic answer is a reply like any other', () async {
    final answer = await ask(
      const FakeReply(200, {
        'success': true,
        'data': {'reply': 'بقدر ساعدك بمحتوى روبو.', 'on_topic': false},
      }),
    );
    expect((answer as AssistantReplyModel).reply, 'بقدر ساعدك بمحتوى روبو.');
    expect(answer.remainingToday, isNull);
  });

  test('a 200 without a reply is an error', () async {
    for (final data in [
      null,
      {'reply': ' '},
    ]) {
      final result = await ask(FakeReply(200, {'success': true, 'data': data}));
      expect(result, isA<ServerFailure>());
    }
  });

  test('the daily limit keeps the server\'s sentence and its wait', () async {
    const sentence = 'استخدمت كل أسئلتك لهذا اليوم. عُد غداً.';
    final failure =
        await ask(refusal(429, sentence, headers: {'retry-after': '3600'}))
            as RateLimitedFailure;
    expect(failure.message, sentence);
    expect(failure.retryAfter, const Duration(hours: 1));
  });

  test('422, 502 and 503 show the server\'s sentence', () async {
    expect(await ask(refusal(422, 'السؤال طويل.')), isA<ValidationFailure>());
    for (final status in [422, 502, 503]) {
      final failure = await ask(refusal(status, 'المساعد متوقف حالياً.'));
      expect((failure as Failure).message, 'المساعد متوقف حالياً.');
    }
  });

  test('a 502 page from the proxy falls back to our own message', () async {
    final failure = await ask(const FakeReply(502, '<html>Bad Gateway</html>'));
    expect((failure as Failure).message, 'serverError');
  });
}
