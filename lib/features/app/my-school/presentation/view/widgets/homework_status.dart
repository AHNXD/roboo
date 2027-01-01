import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/features/app/my-school/data/models/homework_model.dart';
import 'package:roboo/features/app/my-school/data/models/homework_submission_model.dart';

/// Where a homework stands for the student, as the list and the details page
/// both show it.
enum HomeworkProgress { notSubmitted, overdue, awaitingMark, marked }

extension HomeworkProgressOf on HomeworkModel {
  HomeworkProgress get progress {
    final submission = mySubmission;
    if (submission == null ||
        submission.status == SubmissionStatus.missing &&
            !submission.hasVisibleScore) {
      return isOverdue
          ? HomeworkProgress.overdue
          : HomeworkProgress.notSubmitted;
    }
    // Submitted or marked, but the teacher may not have released the score.
    return submission.hasVisibleScore
        ? HomeworkProgress.marked
        : HomeworkProgress.awaitingMark;
  }

  /// The icon of the homework's kind of answer.
  IconData get typeIcon => switch (type) {
    HomeworkType.mcq => Icons.checklist_rtl,
    HomeworkType.image || HomeworkType.imageText => Icons.photo_camera_outlined,
    HomeworkType.video || HomeworkType.videoText => Icons.videocam_outlined,
    HomeworkType.text || HomeworkType.other => Icons.edit_note,
  };
}

extension HomeworkProgressLook on HomeworkProgress {
  Color get color => switch (this) {
    HomeworkProgress.notSubmitted => AppColors.roboticCategoryShadowColor,
    HomeworkProgress.overdue => AppColors.red,
    HomeworkProgress.awaitingMark => AppColors.primaryTwoColors,
    HomeworkProgress.marked => AppColors.programmingCategoryShadowColor,
  };

  IconData get icon => switch (this) {
    HomeworkProgress.notSubmitted => Icons.hourglass_top_rounded,
    HomeworkProgress.overdue => Icons.alarm_rounded,
    HomeworkProgress.awaitingMark => Icons.pending_actions_rounded,
    HomeworkProgress.marked => Icons.verified_outlined,
  };

  String get labelKey => switch (this) {
    HomeworkProgress.notSubmitted => 'homework_not_submitted',
    HomeworkProgress.overdue => 'homework_overdue',
    HomeworkProgress.awaitingMark => 'homework_awaiting_mark',
    HomeworkProgress.marked => 'homework_marked',
  };
}

/// The status as a tinted pill, like the order status.
class HomeworkStatusChip extends StatelessWidget {
  final HomeworkProgress progress;

  const HomeworkStatusChip({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final color = progress.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(progress.icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            progress.labelKey.tr(context),
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// "9/10" in a ring of the marked colour, for a released score.
class HomeworkScoreBadge extends StatelessWidget {
  final int? score;
  final int? maxScore;
  final double size;

  const HomeworkScoreBadge({
    super.key,
    required this.score,
    required this.maxScore,
    this.size = 52,
  });

  @override
  Widget build(BuildContext context) {
    const color = AppColors.programmingCategoryShadowColor;
    final max = maxScore;
    final value = score;
    final fraction = value != null && max != null && max > 0
        ? (value / max).clamp(0.0, 1.0)
        : null;

    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: size,
            child: CircularProgressIndicator(
              value: fraction ?? 1,
              strokeWidth: size * 0.08,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
          FittedBox(
            child: Padding(
              padding: EdgeInsets.all(size * 0.16),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${value ?? '-'}',
                      style: GoogleFonts.cairo(
                        fontSize: size * 0.34,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    TextSpan(
                      text: '/${max ?? '-'}',
                      style: GoogleFonts.cairo(
                        fontSize: size * 0.22,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textColor,
                      ),
                    ),
                  ],
                ),
                textDirection: TextDirection.ltr,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
