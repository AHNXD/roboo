import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/errors/error_handler.dart';
import '../../../../../../core/errors/failuer.dart';
import '../../../data/models/homework_model.dart';
import '../../../data/models/homework_question_model.dart';
import '../../../data/repos/homework_repo.dart';
import '../../../../../../core/utils/safe_emit.dart';

part 'homework_details_state.dart';

class HomeworkDetailsCubit extends Cubit<HomeworkDetailsState>
    with SafeEmit<HomeworkDetailsState> {
  final HomeworkRepo _homeworkRepo;

  HomeworkDetailsCubit(this._homeworkRepo)
    : super(const HomeworkDetailsInitial());

  int? _homeworkId;
  HomeworkModel? _homework;

  /// question id -> chosen option id
  final Map<int, int> _answers = {};

  Future<void> getHomeworkDetails(int? homeworkId) async {
    if (homeworkId == null) {
      safeEmit(HomeworkDetailsError(errorMsg: ErrorHandler.defaultMessage()));
      return;
    }

    _homeworkId = homeworkId;
    safeEmit(const HomeworkDetailsLoading());

    final result = await _homeworkRepo.getHomeworkDetails(
      homeworkId: homeworkId,
    );
    result.fold(
      (failure) => safeEmit(
        HomeworkDetailsError(
          errorMsg: failure.message,
          isGone: failure is NotFoundFailure,
        ),
      ),
      (homework) {
        _homework = homework;
        _answers.clear();
        _emitLoaded();
      },
    );
  }

  void selectOption({required int questionId, required int optionId}) {
    if (_homework?.isAnswerable != true) return;

    _answers[questionId] = optionId;
    _emitLoaded();
  }

  Future<void> submitMcq() async {
    final homework = _homework;
    final homeworkId = _homeworkId;
    if (homework == null || homeworkId == null) return;

    // Every question has to be answered before anything is sent; a partial
    // submission cannot be taken back.
    if (_answers.length != homework.questions.length) return;

    await _runSubmit(
      () => _homeworkRepo.submitMcqHomework(
        homeworkId: homeworkId,
        answers: Map<int, int>.from(_answers),
      ),
    );
  }

  /// Everything that is not plain multiple choice: written answers, files,
  /// and question-by-question homework.
  ///
  /// [texts] and [questionFiles] are keyed by question id. The screen only
  /// sends what the homework asks for; this re-checks it and reports what is
  /// missing instead of sending a hand-in the backend would refuse.
  Future<void> submitAnswers({
    String? content,
    List<String> filePaths = const [],
    Map<int, String> texts = const {},
    Map<int, String> questionFiles = const {},
  }) async {
    final homework = _homework;
    final homeworkId = _homeworkId;
    if (homework == null || homeworkId == null) return;

    // Only multiple choice, even if answered question by question: the
    // backend wants ordinary MCQ for that.
    if (homework.isAllMcq &&
        (homework.perQuestion || homework.type == HomeworkType.mcq)) {
      if (_answers.length != homework.questions.length) {
        _reject('answer_all_questions');
        return;
      }
      await submitMcq();
      return;
    }

    final answers = <HomeworkAnswerInput>[];
    var missing = false;
    for (final question in homework.questions) {
      final id = question.id;
      if (id == null) continue;
      final input = switch (question.answerType) {
        HomeworkAnswerType.mcq =>
          _answers[id] == null
              ? null
              : HomeworkAnswerInput(questionId: id, optionId: _answers[id]),
        HomeworkAnswerType.text =>
          (texts[id]?.trim().isNotEmpty ?? false)
              ? HomeworkAnswerInput(questionId: id, text: texts[id]!.trim())
              : null,
        HomeworkAnswerType.image || HomeworkAnswerType.video =>
          (questionFiles[id]?.isNotEmpty ?? false)
              ? HomeworkAnswerInput(questionId: id, filePath: questionFiles[id])
              : null,
      };
      if (input == null) {
        missing = true;
      } else {
        answers.add(input);
      }
    }

    final trimmedContent = content?.trim() ?? '';

    if (homework.perQuestion) {
      if (missing || answers.isEmpty) {
        _reject('answer_all_questions');
        return;
      }
    } else {
      // A written task is satisfied by `content` or by at least one written
      // answer; multiple-choice questions on it still all need a choice.
      final hasWritten = answers.any((answer) => answer.text != null);
      if (homework.type.needsText && trimmedContent.isEmpty && !hasWritten) {
        _reject('this_field_is_required');
        return;
      }
      final mcqMissing = homework.questions.any(
        (q) =>
            q.answerType == HomeworkAnswerType.mcq &&
            q.id != null &&
            _answers[q.id] == null,
      );
      if (mcqMissing) {
        _reject('answer_all_questions');
        return;
      }
      if (homework.type.needsFile && filePaths.isEmpty) {
        _reject(
          homework.type.needsVideo
              ? 'homework_video_required'
              : 'homework_image_required',
        );
        return;
      }
    }

    await _runSubmit(
      () => _homeworkRepo.submitHomework(
        homeworkId: homeworkId,
        content: trimmedContent.isEmpty ? null : trimmedContent,
        filePaths: homework.perQuestion ? const [] : filePaths,
        answers: answers,
      ),
    );
  }

  void _reject(String messageKey) {
    safeEmit(HomeworkSubmitError(errorMsg: messageKey));
    _emitLoaded();
  }

  Future<void> _runSubmit(Future<dynamic> Function() submit) async {
    _emitLoaded(isSubmitting: true);

    final result = await submit();
    await result.fold(
      (failure) async {
        safeEmit(HomeworkSubmitError(errorMsg: failure.message));
        _emitLoaded();
      },
      (_) async {
        safeEmit(const HomeworkSubmitSuccess());
        // Re-fetch so the status, score and feedback come from the server.
        await getHomeworkDetails(_homeworkId);
      },
    );
  }

  void _emitLoaded({bool isSubmitting = false}) {
    final homework = _homework;
    if (homework == null) return;

    safeEmit(
      HomeworkDetailsLoaded(
        homework: homework,
        selectedAnswers: Map<int, int>.unmodifiable(_answers),
        isSubmitting: isSubmitting,
      ),
    );
  }
}
