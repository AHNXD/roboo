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

class _VideoPlayerView extends StatefulWidget {
  final VideoPlayerArgs args;

  const _VideoPlayerView({required this.args});

  @override
  State<_VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends State<_VideoPlayerView> {
  VideoPlayerArgs get args => widget.args;
  bool get canMarkWatched => args.canMarkWatched;

  /// The lesson the fields below are about.
  Object? _openedLesson;

  /// Plays the copy saved on this phone, which costs no data, instead of the
  /// stream. Decided when the lesson opens, then up to the student: the copy
  /// may be in a lower quality than the stream.
  bool _isFromDevice = false;

  /// The saved copy would not play, so it is not tried again by itself.
  bool _isCopyUnusable = false;

  /// Shared by both, so switching carries on at the same second.
  var _position = ValueNotifier(Duration.zero);

  static Object? _keyOf(LessonModel? lesson) => lesson?.id ?? lesson?.videoUrl;

  bool _isSaved(LessonModel? lesson) =>
      context.read<SavedLessonsCubit>().state.lesson(lesson?.id)?.isComplete ??
      false;

  void _openLesson(LessonModel? lesson) {
    final key = _keyOf(lesson);
    if (key == _openedLesson) return;
    _openedLesson = key;
    _isFromDevice = _isSaved(lesson);
    _isCopyUnusable = false;
    // Not reset in place: the player of the lesson before still writes to it.
    _position = ValueNotifier(Duration.zero);
  }

  void _playFromDevice() => setState(() => _isFromDevice = true);

  void _playOnline() => setState(() => _isFromDevice = false);

  void _onCopyUnusable(String problem) {
    showErrorMessage(context, problem.tr(context));
    setState(() {
      _isFromDevice = false;
      _isCopyUnusable = true;
    });
  }

  /// The signed url may simply have expired; refetching replaces it and the
  /// player carries on from where it was. When there is no connection to fetch
  /// it with, the saved copy takes over.
  Future<void> _onStreamFailed(
    LessonPlayerCubit cubit,
    LessonModel lesson,
  ) async {
    final isOnline = await cubit.refreshExpiredUrls();
    if (!mounted ||
        isOnline ||
        _isFromDevice ||
        _isCopyUnusable ||
        _openedLesson != _keyOf(lesson) ||
        !_isSaved(lesson)) {
      return;
    }
    showErrorMessage(context, 'watch_online_failed'.tr(context));
    _playFromDevice();
  }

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
        _openLesson(lesson);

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
                        isPlayingFromDevice: _isFromDevice,
                        onPlayFromDevice: _playFromDevice,
                        onPlayOnline: lesson.hasVideo ? _playOnline : null,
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

    final onCompleted = canMarkWatched ? cubit.markCurrentWatched : null;
    final lessonId = lesson.id;
    if (_isFromDevice && lessonId != null) {
      return BlocListener<SavedLessonsCubit, SavedLessonsState>(
        // Deleted while it was playing.
        listenWhen: (_, _) => !_isSaved(lesson),
        listener: (_, _) => setState(() => _isFromDevice = false),
        child: SavedLessonVideo(
          key: ValueKey('saved-$lessonId'),
          lessonId: lessonId,
          position: _position,
          onCompleted: onCompleted,
          onUnavailable: _onCopyUnusable,
        ),
      );
    }

    if (!lesson.hasVideo) {
      return _placeholder(context, "video_not_available".tr(context));
    }

    return AppVideoPlayer(
      // One player per lesson. A new url under the same key is a renewed link
      // to the same video, and keeps its position.
      key: ValueKey(_keyOf(lesson)),
      url: lesson.videoUrl!,
      thumbnailUrl: lesson.videoThumbnail,
      position: _position,
      onFailed: () => _onStreamFailed(cubit, lesson),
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
