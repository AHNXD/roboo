import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/skewed_icon_widget.dart';
import 'package:roboo/features/app/my-school/data/models/homework_model.dart';

import 'homework_status.dart';

class HomeworkListItem extends StatelessWidget {
  final HomeworkModel homework;
  final VoidCallback onTap;

  const HomeworkListItem({
    super.key,
    required this.homework,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dueDate = homework.dueDate;
    final languageCode = Localizations.localeOf(context).languageCode;
    final progress = homework.progress;
    final submission = homework.mySubmission;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            SkewedIcon(
              icon: homework.typeIcon,
              color: progress.color,
              iconSize: 28,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homework.titleFor(languageCode),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      height: 1.35,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  if (dueDate.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.event_outlined,
                          size: 14,
                          color: homework.isOverdue
                              ? AppColors.red
                              : AppColors.textColor,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            "${"due_on".tr(context)} $dueDate",
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              color: homework.isOverdue
                                  ? AppColors.red
                                  : AppColors.textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  HomeworkStatusChip(progress: progress),
                ],
              ),
            ),
            if (progress == HomeworkProgress.marked && submission != null) ...[
              const SizedBox(width: 10),
              HomeworkScoreBadge(
                score: submission.score,
                maxScore: homework.maxScore,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
