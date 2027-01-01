import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/errors/error_handler.dart';
import '../../../../../../core/errors/failuer.dart';
import '../../../data/local/quiz_attempt_store.dart';
import '../../../data/models/question_model.dart';
import '../../../data/models/quiz_model.dart';
import '../../../data/repos/quizzes_repo.dart';
import '../../../../../../core/utils/safe_emit.dart';

part 'quiz_state.dart';

class QuizCubit extends Cubit<QuizState> with SafeEmit<QuizState> {
  final QuizzesRepo _quizzesRepo;
  final QuizAttemptStore? _attempts;
  final DateTime Function() _now;

  /// [attempts] keeps a started quiz across leaving the screen or the app;
  /// without it every opening starts over. [now] is replaced in tests.
  QuizCubit(
    this._quizzesRepo, {
    QuizAttemptStore? attempts,
    DateTime Function()? now,
  }) : _attempts = attempts,
       _now = now ?? DateTime.now,
       super(const QuizInitial());

  int? _quizId;
  QuizModel? _quiz;
  final Map<int, int> _answers = {};
  int _questionIndex = 0;
  int? _selectedAnswerId;

  /// The student has reached the review. From then on a question leads back to
  /// it, and [_isListShown] says which of the two is on screen.
  bool _isReviewing = false;
  bool _isListShown = false;
  DateTime? _startedAt;
  Timer? _countdown;
  int? _remainingSeconds;

  Future<void> getQuiz(int? quizId) async {
    if (quizId == null) {
      safeEmit(QuizError(errorMsg: ErrorHandler.defaultMessage()));
      return;
    }
    _quizId = quizId;

    safeEmit(const QuizLoading());

    final result = await _quizzesRepo.getQuizDetails(quizId: quizId);
    result.fold(
      (failure) => safeEmit(
        QuizError(
          // `403 quiz.locked` keeps its key: "only for students of the course".
          errorMsg: failure.message,
          isGone: failure is NotFoundFailure,
        ),
      ),
      (quiz) {
        _quiz = quiz;
        _resetSession();

        if (quiz.questions.isEmpty) {
          safeEmit(const QuizEmpty());
          return;
        }

        final saved = _attempts?.load(quizId);
        if (saved != null && saved.questionIndex < quiz.questions.length) {
          _resume(quiz, saved);
          return;
        }

        // Nothing starts until the student says so on the "ready?" page.
        safeEmit(QuizReady(quiz: quiz));
      },
    );
  }

  /// The student confirmed on the "ready?" page: the clock starts now.
  void start() {
    final quiz = _quiz;
    if (quiz == null || state is! QuizReady) return;

    _startedAt = _now();
    _saveAttempt();
    _startCountdown(quiz);
    _emitCurrent();
  }

  /// Back to a quiz left half-way: same question, same answers, and the time
  /// that passed while away counts.
  void _resume(QuizModel quiz, QuizAttempt saved) {
    _startedAt = saved.startedAt;
    _answers.addAll(saved.answers);
    _questionIndex = saved.questionIndex;
    _selectedAnswerId = saved.selectedAnswerId;

    final limit = _limitSeconds(quiz);
    if (limit != null && _secondsLeft(limit) <= 0) {
      // Time ran out while the student was away.
      _finishOnTimeout();
      return;
    }

    final selected = _selectedAnswerId;
    final isAllAnswered = quiz.questions.indexed.every(
      (entry) =>
          _answers.containsKey(entry.$2.id) ||
          (entry.$1 == _questionIndex && selected != null),
    );
    if (isAllAnswered) {
      // Nothing left but to check and hand in.
      _commitSelectedAnswer(quiz);
      _isReviewing = true;
      _isListShown = true;
    }

    _startCountdown(quiz);
    _emitCurrent();
  }

  /// `time_limit` is in minutes and may be absent or zero, which means the quiz
  /// is untimed — no countdown is shown at all in that case.
  static int? _limitSeconds(QuizModel quiz) {
    final minutes = quiz.timeLimit ?? 0;
    return minutes > 0 ? minutes * 60 : null;
  }

  /// Measured from the saved start, not counted down tick by tick, so time
  /// spent outside the app (when timers may not run) is not lost.
  int _secondsLeft(int limitSeconds) {
    final started = _startedAt ?? _now();
    final elapsed = _now().difference(started).inSeconds;
    return limitSeconds - elapsed;
  }

  void _startCountdown(QuizModel quiz) {
    final limit = _limitSeconds(quiz);
    if (limit == null) return;

    _remainingSeconds = _secondsLeft(limit).clamp(0, limit);
    _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
      final remaining = _secondsLeft(limit);
      _remainingSeconds = remaining.clamp(0, limit);

      if (remaining <= 0) {
        _finishOnTimeout();
        return;
      }

      _emitCurrent();
    });
  }

  void _stopCountdown() {
    _countdown?.cancel();
    _countdown = null;
  }

  /// Time ran out: whatever the student has answered so far is submitted,
  /// including the answer selected on the question they were still on.
  void _finishOnTimeout() {
    _stopCountdown();
    _remainingSeconds = 0;

    final quiz = _quiz;
    if (quiz == null) return;

    _commitSelectedAnswer(quiz);

    if (_answers.isEmpty) {
      // Submitting an empty answer map is rejected by the backend, so there is
      // nothing to grade — the screen sends the student back instead.
      _clearAttempt();
      safeEmit(const QuizTimeExpired());
      return;
    }

    // The saved attempt stays until the result screen has handed it in, so a
    // failed submit can be tried again.
    _saveAttempt();
    safeEmit(
      QuizCompleted(
        answers: Map<int, int>.from(_answers),
        questions: quiz.questions,
        isTimeUp: true,
      ),
    );
  }

  void _commitSelectedAnswer(QuizModel quiz) {
    final selectedAnswerId = _selectedAnswerId;
    if (selectedAnswerId == null) return;

    final questionId = quiz.questions[_questionIndex].id;
    if (questionId != null) {
      _answers[questionId] = selectedAnswerId;
    }
  }

  void selectAnswer(int? answerId) {
    if (answerId == null) return;

    // Freely changeable until the student moves on: there is nothing to reveal
    // any more, so locking a choice in place would only trap a mis-tap.
    _selectedAnswerId = answerId;
    _saveAttempt();
    _emitCurrent();
  }

  /// On to the next question, or back to the review when the question was
  /// opened from there. On the last question it hands the quiz in.
  void goToNextQuestion() {
    final quiz = _quiz;
    if (quiz == null ||
        _selectedAnswerId == null ||
        state is! QuizQuestionLoaded) {
      return;
    }

    if (_isReviewing) {
      review();
      return;
    }

    _commitSelectedAnswer(quiz);
    if (_questionIndex >= quiz.questions.length - 1) {
      _complete(quiz);
      return;
    }
    _openQuestion(quiz, _questionIndex + 1);
  }

  /// Shows every question with its answer, before handing in.
  void review() {
    final quiz = _quiz;
    // The time may run out while the student is being asked.
    if (quiz == null || state is! QuizQuestionLoaded) return;

    _commitSelectedAnswer(quiz);
    _isReviewing = true;
    _isListShown = true;
    _saveAttempt();
    _emitCurrent();
  }

  /// Opens question [index] from the review, to read it or change its answer.
  void editQuestion(int index) {
    final quiz = _quiz;
    if (quiz == null || state is! QuizReviewing) return;
    _openQuestion(quiz, index);
  }

  /// Hands the quiz in from the review.
  void finish() {
    final quiz = _quiz;
    if (quiz == null || state is! QuizReviewing) return;
    _complete(quiz);
  }

  void _openQuestion(QuizModel quiz, int index) {
    _questionIndex = index;
    _selectedAnswerId = _answers[quiz.questions[index].id];
    _isListShown = false;
    _saveAttempt();
    _emitCurrent();
  }

  void _complete(QuizModel quiz) {
    _stopCountdown();
    _saveAttempt();
    // Submitting is the result screen's job, so the student watches the
    // request run there instead of on the last question.
    safeEmit(
      QuizCompleted(
        answers: Map<int, int>.from(_answers),
        questions: quiz.questions,
      ),
    );
  }

  void _saveAttempt() {
    final id = _quizId;
    final started = _startedAt;
    if (id == null || started == null) return;
    unawaited(
      _attempts?.save(
        id,
        QuizAttempt(
          startedAt: started,
          answers: Map<int, int>.from(_answers),
          questionIndex: _questionIndex,
          selectedAnswerId: _selectedAnswerId,
        ),
      ),
    );
  }

  void _clearAttempt() {
    final id = _quizId;
    if (id != null) unawaited(_attempts?.clear(id));
  }

  void _resetSession() {
    _stopCountdown();
    _remainingSeconds = null;
    _answers.clear();
    _questionIndex = 0;
    _selectedAnswerId = null;
    _isReviewing = false;
    _isListShown = false;
    _startedAt = null;
  }

  void _emitCurrent() {
    final quiz = _quiz;
    if (quiz == null || quiz.questions.isEmpty) return;

    if (_isListShown) {
      safeEmit(
        QuizReviewing(
          questions: quiz.questions,
          answers: Map<int, int>.from(_answers),
          remainingSeconds: _remainingSeconds,
        ),
      );
      return;
    }

    safeEmit(
      QuizQuestionLoaded(
        question: quiz.questions[_questionIndex],
        questionIndex: _questionIndex,
        totalQuestions: quiz.questions.length,
        selectedAnswerId: _selectedAnswerId,
        remainingSeconds: _remainingSeconds,
        isReviewing: _isReviewing,
      ),
    );
  }

  @override
  Future<void> close() {
    // A live timer would otherwise keep ticking into a closed cubit after the
    // student leaves mid-quiz. The attempt itself stays saved.
    _stopCountdown();
    return super.close();
  }
}
