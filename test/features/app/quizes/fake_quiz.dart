import 'package:dartz/dartz.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/models/pagination_model.dart';
import 'package:roboo/features/app/quizes/data/local/quiz_attempt_store.dart';
import 'package:roboo/features/app/quizes/data/models/answer_model.dart';
import 'package:roboo/features/app/quizes/data/models/question_model.dart';
import 'package:roboo/features/app/quizes/data/models/quiz_model.dart';
import 'package:roboo/features/app/quizes/data/models/quiz_result_model.dart';
import 'package:roboo/features/app/quizes/data/repos/quizzes_repo.dart';

/// Three questions; question `n` has id `n` and answers `n*10 + 1`, `n*10 + 2`.
QuizModel sampleQuiz({int id = 7, int? timeLimit = 5}) => QuizModel(
  id: id,
  title: 'Sample',
  timeLimit: timeLimit,
  points: 10,
  questions: [
    for (var n = 1; n <= 3; n++)
      QuestionModel(
        id: n,
        questionText: 'Q$n',
        answers: [
          AnswerModel(id: n * 10 + 1, answerText: 'A'),
          AnswerModel(id: n * 10 + 2, answerText: 'B'),
        ],
      ),
  ],
);

class FakeQuizzesRepo implements QuizzesRepo {
  FakeQuizzesRepo({QuizModel? quiz, this.submitResult})
    : quiz = quiz ?? sampleQuiz();

  QuizModel quiz;
  Either<Failure, QuizResultModel>? submitResult;
  final List<Map<int, int>> submitted = [];

  @override
  Future<Either<Failure, QuizModel>> getQuizDetails({
    required int quizId,
  }) async => right(quiz);

  @override
  Future<Either<Failure, PagedResult<QuizModel>>> getQuizzes({
    int page = 1,
  }) async => left(const UnknownFailure('x'));

  @override
  Future<Either<Failure, QuizResultModel>> submitQuiz({
    required int quizId,
    required Map<int, int> answers,
  }) async {
    submitted.add(answers);
    return submitResult ?? left(const UnknownFailure('x'));
  }
}

/// In-memory [QuizAttemptStore].
class FakeQuizAttemptStore implements QuizAttemptStore {
  final Map<int, QuizAttempt> saved = {};

  @override
  QuizAttempt? load(int quizId) => saved[quizId];

  @override
  Future<void> save(int quizId, QuizAttempt attempt) async {
    saved[quizId] = attempt;
  }

  @override
  Future<void> clear(int quizId) async {
    saved.remove(quizId);
  }

  @override
  Future<void> clearAll() async => saved.clear();
}
