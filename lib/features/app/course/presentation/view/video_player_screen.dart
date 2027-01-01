import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/functions.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/app_video_player.dart';
import 'package:roboo/core/widgets/secure_screen.dart';
import 'package:roboo/core/widgets/video_frame.dart';
import 'package:roboo/features/app/course/data/models/lesson_model.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view/widgets/lesson_download_card.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view/widgets/saved_lesson_video.dart';
import 'package:roboo/features/app/course/presentation/view-model/lesson_player_cubit/lesson_player_cubit.dart';
import 'package:roboo/features/app/course/presentation/view/widgets/next_video_bottom_bar_widget.dart';
import 'package:roboo/features/app/course/presentation/view/widgets/video_content_body_widget.dart';
import 'package:roboo/features/app/course/presentation/view/widgets/video_top_nav_widget.dart';

class VideoPlayerArgs {
  final int courseId;
  final List<LessonModel> lessons;
  final int initialIndex;

  /// False while the course is only being previewed. Progress on a course the
  /// student does not own means nothing, so neither the button nor the
  /// automatic call on completion is offered.
  final bool canMarkWatched;

  /// The course's topic icon, for the badge above the player. Empty when the
  /// topic has no picture — the badge is then not drawn.
  final String topicImageUrl;

  /// The topic's colour for that badge; null keeps the neutral default.
  final Color? topicColor;

  /// Kept with a lesson saved for offline, to group the saved lessons by.
  final String courseTitle;
  final String courseTitleAr;

  const VideoPlayerArgs({
    required this.courseId,
    required this.lessons,
    this.initialIndex = 0,
    this.canMarkWatched = true,
    this.topicImageUrl = '',
    this.topicColor,
    this.courseTitle = '',
    this.courseTitleAr = '',
  });
}

/// Plays a course's lessons in order. Pops `true` when at least one lesson was
/// marked watched, so the course details screen knows to re-fetch its progress.
class VideoPlayerScreen extends StatelessWidget {
  final VideoPlayerArgs args;

  const VideoPlayerScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    // Course video is paid content, so capture is blocked for as long as this
    // screen is on top and restored the moment it leaves.
    return SecureScreen(
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => LessonPlayerCubit(
              courseRepo: getit.get(),
              courseId: args.courseId,
              lessons: args.lessons,
              initialIndex: args.initialIndex,
            ),
          ),
          BlocProvider.value(value: getit.get<SavedLessonsCubit>()),
        ],
        child: _VideoPlayerView(args: args),
      ),
    );
  }
}

class _VideoPlayerView extends StatelessWidget {
  final VideoPlayerArgs args;

  const _VideoPlayerView({required this.args});

  bool get canMarkWatched => args.canMarkWatched;

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;

    return BlocConsumer<LessonPlayerCubit, LessonPlayerState>(
      listenWhen: (previous, current) => current.actionErrorMsg != null,
      listener: (context, state) {
        showErrorMessage(context, state.actionErrorMsg!.tr(context));
        context.read<LessonPlayerCubit>().clearActionError();
        if (state.isGone) Navigator.pop(context, state.hasMarkedAnyWatched);
      },
      builder: (context, state) {
        final cubit = context.read<LessonPlayerCubit>();
        final lesson = state.currentLesson;
        final nextLesson = state.nextLesson;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            Navigator.pop(context, state.hasMarkedAnyWatched);
          },
          child: Scaffold(
            backgroundColor: Colors.white,
            bottomNavigationBar: nextLesson == null
                ? null
                : NextVideoBottomBar(
                    nextVideoTitle: nextLesson.titleFor(languageCode),
                    onNextTap: cubit.playNext,
                  ),
            body: Column(
              children: [
                // Above the video, not over it: the player owns its whole
                // surface for its own controls, and a back button floating on
                // top of them competes for the same taps.
                SafeArea(
                  bottom: false,
                  child: VideoTopNav(
                    onBack: () =>
                        Navigator.pop(context, state.hasMarkedAnyWatched),
                    topicImageUrl: args.topicImageUrl,
                    topicColor: args.topicColor,
                  ),
                ),

                VideoFrame(child: _buildPlayerArea(context, cubit, lesson)),

                if (lesson != null)
                  Expanded(
                    child: VideoContentBody(
                      lesson: lesson,
                      isWatched: cubit.isWatched(lesson),
                      isMarkingWatched: state.isMarkingWatched,
                      onMarkWatched: canMarkWatched
                          ? cubit.markCurrentWatched
                          : null,
                      onQuizClosed: cubit.reloadAfterQuiz,
                      downloadCard: LessonDownloadCard(
                        lesson: lesson,
                        courseId: args.courseId,
                        courseTitle: args.courseTitle,
                        courseTitleAr: args.courseTitleAr,
                        canMarkWatched: canMarkWatched,
                        isWatched: cubit.isWatched(lesson),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlayerArea(
    BuildContext context,
    LessonPlayerCubit cubit,
    LessonModel? lesson,
  ) {
    if (lesson == null) {
      return _placeholder(context, "no_lessons_available".tr(context));
    }

    if (!lesson.hasVideo) {
      return _placeholder(context, "video_not_available".tr(context));
    }

    final onCompleted = canMarkWatched ? cubit.markCurrentWatched : null;
    final stream = AppVideoPlayer(
      // One player per lesson. A new url under the same key is a renewed link
      // to the same video, and keeps its position.
      key: ValueKey(lesson.id ?? lesson.videoUrl),
      url: lesson.videoUrl!,
      thumbnailUrl: lesson.videoThumbnail,
      // The signed url may simply have expired; refetching replaces it and the
      // player carries on from where it was.
      onFailed: cubit.refreshExpiredUrls,
      onCompleted: onCompleted,
    );
    return _LessonVideo(
      key: ValueKey('source-${lesson.id ?? lesson.videoUrl}'),
      lessonId: lesson.id,
      stream: stream,
      onCompleted: onCompleted,
    );
  }

  Widget _placeholder(BuildContext context, String message) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.videocam_off_outlined,
            color: Colors.white54,
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

/// Plays the copy saved on this phone when there is one, which costs no data,
/// and the stream otherwise.
///
/// Decided once per lesson: a download that finishes while the lesson streams
/// must not restart it.
class _LessonVideo extends StatefulWidget {
  final int? lessonId;
  final Widget stream;
  final VoidCallback? onCompleted;

  const _LessonVideo({
    super.key,
    required this.lessonId,
    required this.stream,
    required this.onCompleted,
  });

  @override
  State<_LessonVideo> createState() => _LessonVideoState();
}

class _LessonVideoState extends State<_LessonVideo> {
  late bool _isFromDevice = _isSaved(context.read<SavedLessonsCubit>().state);

  bool _isSaved(SavedLessonsState state) =>
      state.lesson(widget.lessonId)?.isComplete ?? false;

  @override
  Widget build(BuildContext context) {
    final lessonId = widget.lessonId;
    if (!_isFromDevice || lessonId == null) return widget.stream;

    return BlocListener<SavedLessonsCubit, SavedLessonsState>(
      // Deleted while it was playing.
      listenWhen: (_, state) => !_isSaved(state),
      listener: (_, _) => setState(() => _isFromDevice = false),
      child: SavedLessonVideo(
        lessonId: lessonId,
        onCompleted: widget.onCompleted,
        fallback: widget.stream,
      ),
    );
  }
}
