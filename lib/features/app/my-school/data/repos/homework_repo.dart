import 'package:dartz/dartz.dart';

import '../../../../../core/errors/failuer.dart';
import '../../../../../core/models/pagination_model.dart';
import '../models/homework_model.dart';

abstract class HomeworkRepo {
  /// [page] is 1-based; the backend fixes the page size at 25.
  Future<Either<Failure, PagedResult<HomeworkModel>>> getHomework({
    int page = 1,
  });

  Future<Either<Failure, HomeworkModel>> getHomeworkDetails({
    required int homeworkId,
  });

  /// [answers] maps a question id to the chosen option id.
  Future<Either<Failure, Unit>> submitMcqHomework({
    required int homeworkId,
    required Map<int, int> answers,
  });

  /// Everything that is not plain multiple choice, as one multipart form:
  ///
  /// - [content]: the written answer of a `text` / `*_text` homework;
  /// - [filePaths]: up to 6 `files[]` for the image and video types;
  /// - [answers]: one entry per question, `answers[i][question_id]` plus
  ///   `option_id`, `text` or `file` — question-by-question homework, and
  ///   written questions on any type.
  ///
  /// Re-submitting replaces the answers sent again. A refused file type comes
  /// back as `homework_file_refused`.
  Future<Either<Failure, Unit>> submitHomework({
    required int homeworkId,
    String? content,
    List<String> filePaths = const [],
    List<HomeworkAnswerInput> answers = const [],
  });
}

/// One question's answer on the hand-in form. Exactly one of [optionId],
/// [text] and [filePath] is set.
class HomeworkAnswerInput {
  final int questionId;
  final int? optionId;
  final String? text;
  final String? filePath;

  const HomeworkAnswerInput({
    required this.questionId,
    this.optionId,
    this.text,
    this.filePath,
  });
}
