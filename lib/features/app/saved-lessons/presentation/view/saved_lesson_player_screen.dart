import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/secure_screen.dart';
import 'package:roboo/core/widgets/video_frame.dart';
import 'package:roboo/features/app/course/presentation/view/widgets/video_top_nav_widget.dart';

import '../../data/models/saved_lesson_model.dart';
import '../view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
import 'widgets/saved_lesson_video.dart';

/// A saved lesson on its own page. Needs no connection.
class SavedLessonPlayerScreen extends StatelessWidget {
  final SavedLessonModel lesson;

  const SavedLessonPlayerScreen({super.key, required this.lesson});

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;

    // Paid content, as on the lesson page.
    return SecureScreen(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SafeArea(bottom: false, child: VideoTopNav()),
            VideoFrame(
              child: SavedLessonVideo(
                lessonId: lesson.lessonId,
                onCompleted: () => context
                    .read<SavedLessonsCubit>()
                    .markWatched(lesson.lessonId),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lesson.titleFor(languageCode),
                      style: GoogleFonts.cairo(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      lesson.courseTitleFor(languageCode),
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        color: AppColors.textColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Icon(
                          Icons.offline_pin_outlined,
                          size: 18,
                          color: AppColors.primaryTwoColors,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'saved_lesson_playing'.tr(context),
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryTwoColors,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
