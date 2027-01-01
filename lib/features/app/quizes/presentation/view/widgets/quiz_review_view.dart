import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/exit_app_dialog.dart';
import 'package:roboo/core/widgets/primary_button.dart';
import 'package:roboo/features/app/quizes/data/models/question_model.dart';
import 'package:roboo/features/app/quizes/presentation/view-model/quiz_cubit/quiz_cubit.dart';

/// The student's own answers before handing in. Tapping one opens its question.
class QuizReviewView extends StatelessWidget {
  final QuizReviewing state;
  final ValueChanged<int> onEdit;
  final VoidCallback onFinish;

  const QuizReviewView({
    super.key,
    required this.state,
    required this.onEdit,
    required this.onFinish,
  });

  Future<void> _finish(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'quiz_finish_title'.tr(context),
      message: 'quiz_finish_message'.tr(context),
      confirmLabel: 'finish_quiz'.tr(context),
      cancelLabel: 'cancel'.tr(context),
      icon: Icons.flag_rounded,
    );
    if (confirmed) onFinish();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'quiz_review_hint'.tr(context),
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            fontSize: 14,
            color: AppColors.lightTextColor,
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            itemCount: state.questions.length,
            itemBuilder: (context, index) => _AnswerCard(
              number: index + 1,
              question: state.questions[index],
              answerId: state.answers[state.questions[index].id],
              onTap: () => onEdit(index),
            ),
          ),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          text: 'finish_quiz'.tr(context),
          backgroundColor: AppColors.primaryColors,
          mainColor: AppColors.primaryTwoColors,
          enterButton: true,
          onTap: () => _finish(context),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _AnswerCard extends StatelessWidget {
  final int number;
  final QuestionModel question;
  final int? answerId;
  final VoidCallback onTap;

  const _AnswerCard({
    required this.number,
    required this.question,
    required this.answerId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final answer = answerId == null
        ? null
        : question.answers.where((a) => a.id == answerId).firstOrNull;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.cardBorder, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: AppColors.primaryColors,
                  child: Text(
                    '$number',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        question.questionTextFor(languageCode),
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        answer?.answerTextFor(languageCode) ??
                            'quiz_not_answered'.tr(context),
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: answer == null
                              ? AppColors.red
                              : AppColors.primaryTwoColors,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: AppColors.primaryTwoColors,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
