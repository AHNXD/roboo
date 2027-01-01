import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/functions.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/custom_back_button.dart';
import 'package:roboo/core/models/question_media_model.dart';
import 'package:roboo/core/widgets/dot_background.dart';
import 'package:roboo/core/widgets/exit_app_dialog.dart';
import 'package:roboo/core/widgets/media_preview_widget.dart';
import 'package:roboo/core/widgets/primary_button.dart';
import 'package:roboo/core/widgets/robot_message_bubble.dart';
import 'package:roboo/core/widgets/secure_screen.dart';
import 'package:roboo/core/widgets/status_display_widget.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/features/app/quizes/data/models/quiz_model.dart';
import 'package:roboo/features/app/quizes/presentation/view-model/quiz_cubit/quiz_cubit.dart';
import 'package:roboo/features/app/quizes/presentation/view/quiz_result_screen.dart';
import 'package:roboo/features/app/quizes/presentation/view/widgets/quiz_review_view.dart';
import 'package:roboo/features/app/quizes/presentation/view/widgets/quize_option_item_widget.dart';

import '../../../../auth/presentation/views/widgets/step_progress_bar.dart';

class QuizArgs {
  final int quizId;

  const QuizArgs({required this.quizId});

  static int? quizIdFrom(Object? args) {
    if (args is QuizArgs) return args.quizId;
    if (args is int) return args;
    if (args is Map && args['quizId'] is int) {
      return args['quizId'] as int;
    }
    return null;
  }
}

class QuizScreen extends StatelessWidget {
  static const String routeName = '/quiz';

  final int? quizId;

  const QuizScreen({super.key, required this.quizId});

  factory QuizScreen.fromRouteArgs(Object? args) {
    return QuizScreen(quizId: QuizArgs.quizIdFrom(args));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          QuizCubit(getit.get(), attempts: getit.get())..getQuiz(quizId),
      // Questions must not be passed on to those who have not taken it yet.
      child: SecureScreen(child: _page()),
    );
  }

  Widget _page() {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(child: DotBackground()),

            BlocConsumer<QuizCubit, QuizState>(
              listener: (context, state) {
                if (state is QuizCompleted ||
                    state is QuizTimeExpired ||
                    state is QuizError) {
                  _closeWhatIsOnTop(context);
                }
                if (state is QuizCompleted) {
                  if (state.isTimeUp) {
                    showErrorMessage(context, "quiz_time_up".tr(context));
                  }
                  _openResult(context, state);
                } else if (state is QuizError && state.isGone) {
                  showErrorMessage(
                    context,
                    "item_no_longer_available".tr(context),
                  );
                  Navigator.pop(context);
                } else if (state is QuizTimeExpired) {
                  // Nothing was answered, so there is no result to show.
                  showErrorMessage(context, "quiz_time_up".tr(context));
                  Navigator.pop(context);
                }
              },
              builder: (context, state) {
                return Column(
                  children: [
                    const SizedBox(height: 10),

                    if (state is QuizReady)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24.0,
                          vertical: 10,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: CustomBackButton(
                            onTap: () => Navigator.pop(context),
                            isWhite: true,
                          ),
                        ),
                      ),

                    if (state is QuizRunning)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24.0,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            CustomBackButton(
                              onTap: () => Navigator.pop(context),
                              isWhite: true,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: switch (state) {
                                QuizQuestionLoaded() => StepProgressBar(
                                  currentStep: state.questionIndex + 1,
                                  totalSteps: state.totalQuestions,
                                ),
                                QuizReviewing() => Text(
                                  'quiz_review'.tr(context),
                                  style: GoogleFonts.cairo(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryTwoColors,
                                  ),
                                ),
                              },
                            ),
                            if (state.isTimed) ...[
                              const SizedBox(width: 12),
                              _CountdownPill(state: state),
                            ],
                          ],
                        ),
                      ),

                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0),
                        child: _buildBody(context, state),
                      ),
                    ),

                    const SizedBox(height: 20),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// The time can run out under a question's full-screen picture or the
  /// "finish?" dialog. Left open, they would be what the next step replaces or
  /// closes, and the finished quiz would stay behind the result.
  void _closeWhatIsOnTop(BuildContext context) {
    final quizRoute = ModalRoute.of(context);
    if (quizRoute == null) return;
    Navigator.popUntil(context, (route) => route == quizRoute);
  }

  /// Replaces the quiz so the finished attempt is not left on the back stack.
  void _openResult(BuildContext context, QuizCompleted state) {
    final id = quizId;
    if (id == null) return;

    Navigator.pushReplacementNamed(
      context,
      QuizResultScreen.routeName,
      arguments: QuizResultArgs(
        quizId: id,
        answers: state.answers,
        questions: state.questions,
      ),
    );
  }

  Widget _buildBody(BuildContext context, QuizState state) {
    return switch (state) {
      // QuizCompleted only lives long enough for the listener to navigate.
      QuizInitial() ||
      QuizLoading() ||
      QuizCompleted() ||
      QuizTimeExpired() => StatusDisplayWidget(
        message: "quiz_loading".tr(context),
        withAnimation: true,
      ),
      QuizError(:final errorMsg) => StatusDisplayWidget(
        message: errorMsg.tr(context),
      ),
      QuizEmpty() => StatusDisplayWidget(
        message: "no_questions_available".tr(context),
      ),
      QuizReady(:final quiz) => _ReadyView(
        quiz: quiz,
        onStart: context.read<QuizCubit>().start,
      ),
      QuizQuestionLoaded() => _QuestionView(state: state),
      QuizReviewing() => QuizReviewView(
        state: state,
        onEdit: context.read<QuizCubit>().editQuestion,
        onFinish: context.read<QuizCubit>().finish,
      ),
    };
  }
}

class _QuestionView extends StatelessWidget {
  final QuizQuestionLoaded state;

  const _QuestionView({required this.state});

  /// "Next", or on the last question "finish", which hands the quiz in: the
  /// student is asked first, since answers cannot be changed afterwards.
  Future<void> _next(BuildContext context, QuizCubit quizCubit) async {
    if (state.selectedAnswerId == null) return;
    if (!state.isLastQuestion || state.isReviewing) {
      quizCubit.goToNextQuestion();
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'quiz_finish_title'.tr(context),
      message: 'quiz_finish_message'.tr(context),
      confirmLabel: 'finish_quiz'.tr(context),
      cancelLabel: 'quiz_finish_review'.tr(context),
      icon: Icons.flag_rounded,
    );
    confirmed ? quizCubit.goToNextQuestion() : quizCubit.review();
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final quizCubit = context.read<QuizCubit>();

    final media = state.question.media;

    // A question with a picture and four long answers can be taller than a
    // small phone, so the page scrolls instead of overflowing; when it fits,
    // the spacers keep the original layout.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(
            child: _column(context, languageCode, quizCubit, media),
          ),
        ),
      ),
    );
  }

  Widget _column(
    BuildContext context,
    String languageCode,
    QuizCubit quizCubit,
    QuestionMediaModel? media,
  ) {
    return Column(
      children: [
        const Spacer(),
        // Question Bubble
        Hero(
          tag: 'message_bubble',
          child: RobotMessageBubble(
            message: state.question.questionTextFor(languageCode),
          ),
        ),
        if (media != null) ...[
          const SizedBox(height: 16),
          MediaPreview(
            // A new question's media must not reuse the previous one's state.
            key: ValueKey(media.url),
            url: media.url,
            isVideo: media.isVideo,
            height: MediaQuery.sizeOf(context).height * 0.22,
          ),
        ],
        const Spacer(),

        // Options List
        ...state.question.answers.map((answer) {
          return QuizOptionItem(
            text: answer.answerTextFor(languageCode),
            isSelected: state.selectedAnswerId == answer.id,
            onTap: () => quizCubit.selectAnswer(answer.id),
          );
        }),

        const Spacer(),

        // Answers are no longer graded here — the backend stopped sending the
        // key — so picking one and moving on is the whole interaction.
        PrimaryButton(
          text: state.isReviewing
              ? "quiz_back_to_review".tr(context)
              : state.isLastQuestion
              ? "finish_quiz".tr(context)
              : "next".tr(context),
          backgroundColor: state.selectedAnswerId == null
              ? Colors.grey
              : AppColors.primaryColors,
          mainColor: state.selectedAnswerId == null
              ? Colors.grey.shade400
              : AppColors.primaryTwoColors,
          enterButton: true,
          onTap: () => _next(context, quizCubit),
        ),

        const SizedBox(height: 20),
      ],
    );
  }
}

/// The remaining time. Turns red for the last minute so the student notices
/// before the quiz submits itself.
class _CountdownPill extends StatelessWidget {
  final QuizRunning state;

  const _CountdownPill({required this.state});

  @override
  Widget build(BuildContext context) {
    final isUrgent = state.isRunningOut;
    final color = isUrgent ? AppColors.red : AppColors.primaryColors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUrgent ? Icons.timer : Icons.timer_outlined,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            state.formattedTimeLeft,
            style: GoogleFonts.cairo(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.bold,
              // Keeps the pill from twitching as the digits change.
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Ready?" before the quiz starts: what it holds, and that the clock keeps
/// running once started, even if the student leaves the quiz or the app.
class _ReadyView extends StatelessWidget {
  final QuizModel quiz;
  final VoidCallback onStart;

  const _ReadyView({required this.quiz, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final minutes = quiz.timeLimit ?? 0;
    final questions = quiz.questionsCount ?? quiz.questions.length;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(
            child: Column(
              children: [
                const Spacer(),
                RobotMessageBubble(message: 'quiz_ready_message'.tr(context)),
                const SizedBox(height: 24),
                Text(
                  quiz.titleFor(languageCode),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryTwoColors,
                  ),
                ),
                const SizedBox(height: 20),
                _ReadyFact(
                  icon: Icons.help_outline_rounded,
                  text: '${'quiz_ready_questions'.tr(context)}: $questions',
                ),
                if (minutes > 0)
                  _ReadyFact(
                    icon: Icons.timer_outlined,
                    text:
                        '${'quiz_ready_time'.tr(context)}: $minutes '
                        '${'quiz_ready_minutes'.tr(context)}',
                  ),
                if (quiz.points > 0)
                  _ReadyFact(
                    icon: Icons.star_outline_rounded,
                    text: '${'quiz_ready_points'.tr(context)}: ${quiz.points}',
                  ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Text(
                    (minutes > 0
                            ? 'quiz_ready_timer_note'
                            : 'quiz_ready_once_note')
                        .tr(context),
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.lightTextColor,
                    ),
                  ),
                ),
                const Spacer(),
                PrimaryButton(
                  text: 'quiz_start'.tr(context),
                  backgroundColor: AppColors.primaryColors,
                  mainColor: AppColors.primaryTwoColors,
                  enterButton: true,
                  onTap: onStart,
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadyFact extends StatelessWidget {
  final IconData icon;
  final String text;

  const _ReadyFact({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: AppColors.primaryColors),
          const SizedBox(width: 8),
          Text(
            text,
            style: GoogleFonts.cairo(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.lightTextColor,
            ),
          ),
        ],
      ),
    );
  }
}
