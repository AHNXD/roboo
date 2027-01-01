import 'package:dartz/dartz.dart';

import '../../../../../core/errors/failuer.dart';
import '../models/assistant_reply_model.dart';

abstract class AssistantRepo {
  /// The server refuses a longer question.
  static const int maxQuestionLength = 500;

  Future<Either<Failure, AssistantReplyModel>> ask(String question);
}
