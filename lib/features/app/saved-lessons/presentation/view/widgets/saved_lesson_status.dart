import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/file_size.dart';
import 'package:roboo/core/widgets/exit_app_dialog.dart';

import '../../../data/models/saved_lesson_model.dart';
import '../../view-model/saved_lessons_cubit/saved_lessons_cubit.dart';

/// Where a lesson's download stands, with the buttons that fit: pause or
/// continue, and cancel or delete. Needs a [SavedLessonsCubit] above it.
class SavedLessonStatusRow extends StatelessWidget {
  final SavedLessonModel lesson;

  const SavedLessonStatusRow({super.key, required this.lesson});

  static (IconData, Color, String) _look(SavedLessonModel lesson) =>
      switch (lesson.status) {
        SavedLessonStatus.queued => (
          Icons.schedule_rounded,
          AppColors.textColor,
          'download_queued',
        ),
        SavedLessonStatus.downloading => (
          Icons.downloading_rounded,
          AppColors.primaryTwoColors,
          'download_running',
        ),
        SavedLessonStatus.offline => (
          Icons.wifi_off_rounded,
          AppColors.roboticCategoryShadowColor,
          'download_offline',
        ),
        SavedLessonStatus.paused => (
          Icons.pause_circle_outline_rounded,
          AppColors.textColor,
          'download_paused',
        ),
        SavedLessonStatus.failed => (
          Icons.error_outline_rounded,
          AppColors.red,
          lesson.errorMsg ?? 'download_failed',
        ),
        SavedLessonStatus.complete => (
          Icons.check_circle_rounded,
          AppColors.success,
          'saved_on_device',
        ),
      };

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SavedLessonsCubit>();
    final (icon, color, label) = _look(lesson);
    final canPause = switch (lesson.status) {
      SavedLessonStatus.queued ||
      SavedLessonStatus.downloading ||
      SavedLessonStatus.offline => true,
      _ => false,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.tr(context),
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  Text(
                    _details(context),
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: AppColors.textColor,
                    ),
                  ),
                ],
              ),
            ),
            if (canPause)
              _button(
                Icons.pause_rounded,
                'download_pause'.tr(context),
                () => cubit.pause(lesson.lessonId),
              )
            else if (!lesson.isComplete)
              _button(
                lesson.status == SavedLessonStatus.failed
                    ? Icons.refresh_rounded
                    : Icons.play_arrow_rounded,
                (lesson.status == SavedLessonStatus.failed
                        ? 'retry'
                        : 'download_resume')
                    .tr(context),
                () => cubit.resume(lesson.lessonId),
              ),
            if (lesson.isComplete)
              _button(
                Icons.delete_outline_rounded,
                'saved_lesson_delete'.tr(context),
                () => _confirmDelete(context, cubit),
                color: AppColors.red,
              )
            else
              _button(
                Icons.close_rounded,
                'download_cancel'.tr(context),
                () => cubit.delete(lesson.lessonId),
                color: AppColors.red,
              ),
          ],
        ),
        if (!lesson.isComplete) ...[
          const SizedBox(height: 4),
          Padding(
            // The buttons bring their own space to the card's edge.
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: lesson.progress ?? 0,
                minHeight: 6,
                color: color,
                backgroundColor: AppColors.cardBorder.withValues(alpha: 0.5),
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _details(BuildContext context) {
    final total = lesson.totalBytes;
    final size = total == null ? null : formatMegabytes(context, total);
    final progress = lesson.progress;
    // Each part is isolated, or Arabic mixes up "720p · 40% · 48".
    return [
      lesson.quality,
      if (!lesson.isComplete && progress != null)
        '${(progress * 100).floor()}%',
      ?size,
    ].map((part) => '\u2068$part\u2069').join(' · ');
  }

  Widget _button(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color color = AppColors.primaryTwoColors,
  }) => IconButton(
    onPressed: onTap,
    tooltip: label,
    icon: Icon(icon, color: color, size: 24),
  );

  Future<void> _confirmDelete(
    BuildContext context,
    SavedLessonsCubit cubit,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'saved_lesson_delete_title'.tr(context),
      message: 'saved_lesson_delete_message'.tr(context),
      confirmLabel: 'saved_lesson_delete_confirm'.tr(context),
      cancelLabel: 'cancel'.tr(context),
      icon: Icons.delete_outline_rounded,
    );
    if (confirmed) await cubit.delete(lesson.lessonId);
  }
}
