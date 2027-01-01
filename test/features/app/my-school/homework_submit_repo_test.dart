import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/api_services.dart';
import 'package:roboo/core/Api_services/urls.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/features/app/my-school/data/repos/homework_repo.dart';
import 'package:roboo/features/app/my-school/data/repos/homework_repo_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_http.dart';
import '../../../helpers/fake_session.dart';

void main() {
  late SessionStore session;
  late FakeHttpAdapter adapter;
  late Directory dir;

  HomeworkRepoImpl repoWith(FakeReply reply) {
    adapter = FakeHttpAdapter({Urls.homeworkSubmit(5): reply});
    return HomeworkRepoImpl(
      ApiServices(
        Dio()..httpClientAdapter = adapter,
        session,
        logRequests: false,
      ),
    );
  }

  String file(String name) {
    final f = File('${dir.path}/$name')..writeAsStringSync('x');
    return f.path;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
    session = SessionStore(FakeTokenVault('token'));
    await session.load();
    dir = await Directory.systemTemp.createTemp('hw_test');
  });

  tearDown(() => dir.delete(recursive: true));

  test('sends content, files[] and per-question answers in one form', () async {
    final repo = repoWith(const FakeReply(200, {'success': true}));

    final result = await repo.submitHomework(
      homeworkId: 5,
      content: '  my notes ',
      filePaths: [file('a.pdf'), file('b.png')],
      answers: [
        const HomeworkAnswerInput(questionId: 1, optionId: 11),
        const HomeworkAnswerInput(questionId: 2, text: 'because'),
        HomeworkAnswerInput(questionId: 3, filePath: file('c.jpg')),
      ],
    );

    expect(result.isRight(), isTrue);
    final form = adapter.requests.single.data as FormData;
    expect(Map.fromEntries(form.fields), {
      'content': 'my notes',
      'answers[0][question_id]': '1',
      'answers[0][option_id]': '11',
      'answers[1][question_id]': '2',
      'answers[1][text]': 'because',
      'answers[2][question_id]': '3',
    });
    expect(form.files.map((entry) => entry.key), [
      'files[]',
      'files[]',
      'answers[2][file]',
    ]);
    expect(form.files.last.value.filename, 'c.jpg');
  });

  test('never sends more than six files', () async {
    final repo = repoWith(const FakeReply(200, {'success': true}));

    await repo.submitHomework(
      homeworkId: 5,
      filePaths: [for (var i = 0; i < 8; i++) file('f$i.pdf')],
    );

    final form = adapter.requests.single.data as FormData;
    expect(form.files, hasLength(HomeworkRepoImpl.maxFiles));
  });

  test('a refused file type shows the app\'s own message', () async {
    final repo = repoWith(
      const FakeReply(422, {
        'success': false,
        'message': 'validation',
        'data': {
          'errors': {
            'files.0': ['This file type is not allowed.'],
          },
        },
      }),
    );

    final result = await repo.submitHomework(
      homeworkId: 5,
      filePaths: [file('page.html')],
    );

    final failure = result.fold((f) => f, (_) => null);
    expect(failure, isA<ValidationFailure>());
    expect(failure!.message, HomeworkRepoImpl.fileRefusedKey);
  });

  test('other file errors keep the server text', () async {
    final repo = repoWith(
      const FakeReply(422, {
        'success': false,
        'message': 'validation',
        'data': {
          'errors': {
            'answers.0.file': ['A video upload is required.'],
          },
        },
      }),
    );

    final result = await repo.submitHomework(
      homeworkId: 5,
      answers: [const HomeworkAnswerInput(questionId: 1, text: 'x')],
    );

    final message = result.fold((f) => f.message, (_) => null);
    expect(message, isNot(HomeworkRepoImpl.fileRefusedKey));
  });
}
