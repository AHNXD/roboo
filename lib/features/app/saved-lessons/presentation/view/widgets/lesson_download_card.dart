import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/file_size.dart';
import 'package:roboo/features/app/course/data/models/lesson_download_option.dart';
import 'package:roboo/features/app/course/data/models/lesson_model.dart';

import '../../../data/models/saved_lesson_model.dart';
import '../../view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
import 'saved_lesson_status.dart';

/// "Save for offline" on the lesson page, then the state of that download.
/// Draws nothing for a lesson that cannot be saved and is not saved already.
class LessonDownloadCard extends StatelessWidget {
  final LessonModel lesson;
  final int courseId;
  final String courseTitle;
  final String courseTitleAr;
  final bool canMarkWatched;
  final bool isWatched;

  /// Whether the page is playing the saved copy right now.
  final bool isPlayingFromDevice;

  /// Plays the saved copy instead of the stream.
  final VoidCallback? onPlayFromDevice;

  /// Plays the stream instead of the saved copy, e.g. for a higher quality.
  /// Null hides the button.
  final VoidCallback? onPlayOnline;

  const LessonDownloadCard({
    super.key,
    required this.lesson,
    required this.courseId,
    required this.courseTitle,
    required this.courseTitleAr,
    required this.canMarkWatched,
    required this.isWatched,
    this.isPlayingFromDevice = false,
    this.onPlayFromDevice,
    this.onPlayOnline,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SavedLessonsCubit, SavedLessonsState>(
      builder: (context, state) {
        final saved = state.lesson(lesson.id);
        final canSave =
            lesson.id != null &&
            lesson.downloadOptions.isNotEmpty &&
            state is! SavedLessonsLoading &&
            context.read<SavedLessonsCubit>().isSignedIn;
        if (saved == null && !canSave) return const SizedBox.shrink();

        return Container(
          margin: const EdgeInsets.only(top: 16),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: saved != null
              ? Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SavedLessonStatusRow(lesson: saved),
                      if (saved.isComplete) _watch(context),
                    ],
                  ),
                )
              : _offer(context),
        );
      },
    );
  }

  /// Says what is playing, and switches between the saved copy and the stream.
  Widget _watch(BuildContext context) {
    if (!isPlayingFromDevice) {
      return _switchButton(
        context,
        icon: Icons.offline_pin_outlined,
        label: 'watch_offline',
        onPressed: onPlayFromDevice,
      );
    }
    return Column(
      children: [
        Row(
          children: [
            const Icon(
              Icons.offline_pin_outlined,
              size: 16,
              color: AppColors.primaryTwoColors,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'saved_lesson_playing'.tr(context),
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryTwoColors,
                ),
              ),
            ),
          ],
        ),
        if (onPlayOnline != null)
          _switchButton(
            context,
            icon: Icons.wifi_rounded,
            label: 'watch_online',
            onPressed: onPlayOnline,
          ),
      ],
    );
  }

  Widget _switchButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return Padding(
      // The row above keeps its buttons' space to the card's edge.
      padding: const EdgeInsetsDirectional.only(top: 4, end: 10),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryTwoColors,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: Icon(icon),
          label: Text(
            label.tr(context),
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _offer(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _chooseQuality(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(
                Icons.download_for_offline_outlined,
                color: AppColors.primaryTwoColors,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'download_lesson'.tr(context),
                      style: GoogleFonts.cairo(
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      'download_lesson_hint'.tr(context),
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: AppColors.textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseQuality(BuildContext context) async {
    final cubit = context.read<SavedLessonsCubit>();
    final option = await showModalBottomSheet<LessonDownloadOption>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _QualitySheet(options: lesson.downloadOptions),
    );
    if (option == null) return;

    unawaited(
      cubit.download(
        SavedLessonModel(
          lessonId: lesson.id!,
          courseId: courseId,
          quality: option.quality,
          title: lesson.title ?? '',
          titleAr: lesson.titleAr ?? '',
          courseTitle: courseTitle,
          courseTitleAr: courseTitleAr,
          durationSeconds: lesson.durationSeconds,
          order: lesson.order ?? 0,
          addedAt: DateTime.now(),
          totalBytes: option.sizeBytes,
          canMarkWatched: canMarkWatched,
          isWatched: isWatched,
        ),
      ),
    );
  }
}

class _QualitySheet extends StatelessWidget {
  final List<LessonDownloadOption> options;

  const _QualitySheet({required this.options});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'download_choose_quality'.tr(context),
              style: GoogleFonts.cairo(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'download_keep_open'.tr(context),
              style: GoogleFonts.cairo(
                fontSize: 13,
                color: AppColors.textColor,
              ),
            ),
            const SizedBox(height: 8),
            for (final option in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.download_rounded,
                  color: AppColors.primaryTwoColors,
                ),
                title: Text(
                  option.quality,
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                ),
                trailing: option.sizeBytes == null
                    ? null
                    : Text(
                        formatMegabytes(context, option.sizeBytes!),
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          color: AppColors.textColor,
                        ),
                      ),
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      ),
    );
  }
}
