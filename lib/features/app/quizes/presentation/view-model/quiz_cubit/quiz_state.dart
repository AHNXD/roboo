part of 'quiz_cubit.dart';

sealed class QuizState extends Equatable {
  const QuizState();

  @override
  List<Object?> get props => [];
}

final class QuizInitial extends QuizState {
  const QuizInitial();
}

final class QuizLoading extends QuizState {
  const QuizLoading();
}

final class QuizEmpty extends QuizState {
  const QuizEmpty();
}

/// Loaded and not started: the "ready?" page. The countdown starts only when
/// the student confirms.
final class QuizReady extends QuizState {
  final QuizModel quiz;

  const QuizReady({required this.quiz});

  @override
  List<Object?> get props => [quiz.id];
}

/// The clock is running: a question is open, or the list of answers.
sealed class QuizRunning extends QuizState {
  /// Null when the quiz carries no `time_limit` — an untimed quiz shows no
  /// countdown rather than a frozen one.
  final int? remainingSeconds;

  const QuizRunning({this.remainingSeconds});

  bool get isTimed => remainingSeconds != null;

  /// The last minute, when the countdown turns urgent.
  bool get isRunningOut => (remainingSeconds ?? 61) <= 60;

  String get formattedTimeLeft {
    final total = remainingSeconds ?? 0;
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

/// Every question with the chosen answer, before handing in. Any of them can
/// be opened again.
final class QuizReviewing extends QuizRunning {
  final List<QuestionModel> questions;

  /// Question id to chosen answer id.
  final Map<int, int> answers;

  const QuizReviewing({
    required this.questions,
    required this.answers,
    super.remainingSeconds,
  });

  @override
  List<Object?> get props => [questions, answers, remainingSeconds];
}

final class QuizQuestionLoaded extends QuizRunning {
  final QuestionModel question;
  final int questionIndex;
  final int totalQuestions;
  final int? selectedAnswerId;

  /// Opened from the review: the button leads back there, not to the next
  /// question.
  final bool isReviewing;

  const QuizQuestionLoaded({
    required this.question,
    required this.questionIndex,
    required this.totalQuestions,
    required this.selectedAnswerId,
    super.remainingSeconds,
    this.isReviewing = false,
  });

  bool get isLastQuestion => questionIndex >= totalQuestions - 1;

  @override
  List<Object?> get props => [
    question,
    questionIndex,
    totalQuestions,
    selectedAnswerId,
    remainingSeconds,
    isReviewing,
  ];
}

/// The last question is answered. The screen navigates to the result screen,
/// which owns the submit request.
final class QuizCompleted extends QuizState {
  final Map<int, int> answers;

  /// Carried along so the result screen can turn `question_results` ids back
  /// into question and answer text without re-fetching the quiz.
  final List<QuestionModel> questions;

  /// True when the countdown ran out rather than the student finishing.
  final bool isTimeUp;

  const QuizCompleted({
    required this.answers,
    required this.questions,
    this.isTimeUp = false,
  });

  @override
  List<Object?> get props => [answers, questions, isTimeUp];
}

final class QuizError extends QuizState {
  final String errorMsg;

  /// `404`: the quiz was deleted or hidden. The screen says so and leaves.
  final bool isGone;

  const QuizError({required this.errorMsg, this.isGone = false});

  @override
  List<Object?> get props => [errorMsg, isGone];
}

/// The countdown ran out before a single answer was given. There is nothing to
/// grade, so the screen reports it and leaves.
final class QuizTimeExpired extends QuizState {
  const QuizTimeExpired();
}
