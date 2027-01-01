import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/features/app/roboo-ai/data/models/assistant_reply_model.dart';
import 'package:roboo/features/app/roboo-ai/data/repos/assistant_repo.dart';

/// Answers when the test says so.
class FakeAssistantRepo implements AssistantRepo {
  final asked = <String>[];
  final answers = <Completer<Either<Failure, AssistantReplyModel>>>[];

  @override
  Future<Either<Failure, AssistantReplyModel>> ask(String question) {
    asked.add(question);
    answers.add(Completer());
    return answers.last.future;
  }

  void reply(String text, {int? remaining}) => answers.last.complete(
    right(AssistantReplyModel(reply: text, remainingToday: remaining)),
  );

  void fail(Failure failure) => answers.last.complete(left(failure));
}
