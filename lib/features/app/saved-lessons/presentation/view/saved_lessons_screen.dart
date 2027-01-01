import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/file_size.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/custom_appbar.dart';
import 'package:roboo/core/widgets/skewed_icon_widget.dart';
import 'package:roboo/core/widgets/status_display_widget.dart';

import '../../data/models/saved_lesson_model.dart';
import '../view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
import 'saved_lesson_player_screen.dart';
import 'widgets/saved_lesson_status.dart';

/// Everything saved on this phone, downloads in progress included. Works
/// without a connection.
class SavedLessonsScreen extends StatefulWidget {
  static const String routeName = '/saved-lessons';

  const SavedLessonsScreen({super.key});

  @override
  State<SavedLessonsScreen> createState() => _SavedLessonsScreenState();
}

class _SavedLessonsScreenState extends State<SavedLessonsScreen> {
  final _cubit = getit.get<SavedLessonsCubit>();

  @override
  void initState() {
    super.initState();
    unawaited(_cubit.syncWithServer());
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: CustomAppbar(title: 'saved_lessons_title'.tr(context)),
        body: BlocBuilder<SavedLessonsCubit, SavedLessonsState>(
          builder: (context, state) => switch (state) {
            SavedLessonsLoading() => StatusDisplayWidget(
              message: 'wait'.tr(context),
              withAnimation: true,
            ),
            SavedLessonsEmpty() => StatusDisplayWidget(
              message: 'saved_lessons_empty'.tr(context),
            ),
            SavedLessonsLoaded(:final lessons) => _list(context, lessons),
          },
        ),
      ),
    );
  }

  Widget _list(BuildContext context, List<SavedLessonModel> lessons) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final used = lessons.fold(0, (sum, lesson) => sum + lesson.receivedBytes);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: lessons.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            '${'saved_lessons_used'.tr(context)}: '
            '${formatMegabytes(context, used)}',
            style: GoogleFonts.cairo(fontSize: 13, color: AppColors.textColor),
          );
        }

        final lesson = lessons[index - 1];
        final startsCourse =
            index == 1 || lessons[index - 2].courseId != lesson.courseId;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (startsCourse)
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 10),
                child: Text(
                  lesson.courseTitleFor(languageCode),
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _LessonCard(lesson: lesson),
            ),
          ],
        );
      },
    );
  }
}

class _LessonCard extends StatelessWidget {
  final SavedLessonModel lesson;

  const _LessonCard({required this.lesson});

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: lesson.isComplete ? () => _play(context) : null,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 4, 12),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            SkewedIcon(
              icon: lesson.isComplete
                  ? Icons.play_arrow_rounded
                  : Icons.download_rounded,
              color: lesson.isComplete
                  ? AppColors.primaryColors
                  : AppColors.cardBorder,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.titleFor(languageCode),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  SavedLessonStatusRow(lesson: lesson),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _play(BuildContext context) {
    final cubit = context.read<SavedLessonsCubit>();
    unawaited(
      Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => BlocProvider.value(
            value: cubit,
            child: SavedLessonPlayerScreen(lesson: lesson),
          ),
        ),
      ),
    );
  }
}
