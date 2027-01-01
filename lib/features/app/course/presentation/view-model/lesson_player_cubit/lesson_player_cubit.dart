import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/errors/failuer.dart';
import '../../../../../../core/utils/safe_emit.dart';
import '../../../data/models/lesson_model.dart';
import '../../../data/repos/course_repo.dart';

part 'lesson_player_state.dart';

/// Owns which lesson is playing and reports finished lessons to the backend.
class LessonPlayerCubit extends Cubit<LessonPlayerState>
    with SafeEmit<LessonPlayerState> {
  final CourseRepo _courseRepo;
  final int courseId;

  LessonPlayerCubit({
    required CourseRepo courseRepo,
    required this.courseId,
    required List<LessonModel> lessons,
    required int initialIndex,
  }) : _courseRepo = courseRepo,
       super(
         LessonPlayerState(
           lessons: lessons,
           currentIndex: initialIndex.clamp(
             0,
             lessons.isEmpty ? 0 : lessons.length - 1,
           ),
         ),
       );

  void selectLesson(int index) {
    if (index < 0 || index >= state.lessons.length) return;
    if (index == state.currentIndex) return;
    safeEmit(state.copyWith(currentIndex: index));
  }

  void playNext() => selectLesson(state.currentIndex + 1);

  bool isWatched(LessonModel lesson) {
    final id = lesson.id;
    return lesson.isWatched ||
        (id != null && state.watchedLessonIds.contains(id));
  }

  bool _isRefreshingUrls = false;

  /// Re-fetches the course to replace expired video urls. They are signed for
  /// two hours from when the response was built, so a player opened long after
  /// the course was loaded fails until the urls are renewed.
  ///
  /// The player asks once per outage (and again when the student taps retry),
  /// so a stream that is genuinely broken cannot turn this into a loop.
  ///
  /// False when the server could not be reached.
  Future<bool> refreshExpiredUrls() => _reloadLessons();

  /// Called when the student returns from a lesson quiz. `solved` is computed
  /// server-side and travels with the lesson, so without this the quiz card
  /// still says "open" and lets them back into a quiz they just finished.
  Future<void> reloadAfterQuiz() => _reloadLessons();

  Future<bool> _reloadLessons() async {
    if (_isRefreshingUrls) return true;
    _isRefreshingUrls = true;

    final result = await _courseRepo.getCourseDetails(courseId: courseId);
    _isRefreshingUrls = false;

    result.fold(_leaveIfGone, (course) {
      if (course.lessons.isEmpty) return;

      // Keep the student on the same lesson; only the urls should change.
      final refreshed = [
        for (final lesson in state.lessons)
          course.lessons.firstWhere(
            (fresh) => fresh.id == lesson.id,
            orElse: () => lesson,
          ),
      ];

      safeEmit(state.copyWith(lessons: refreshed));
    });
    return result.isRight();
  }

  /// A hidden course answers `404` for its lessons: say so and leave.
  void _leaveIfGone(Failure failure) {
    if (failure is! NotFoundFailure) return;
    safeEmit(
      state.copyWith(actionErrorMsg: 'item_no_longer_available', isGone: true),
    );
  }

  void clearActionError() {
    if (state.actionErrorMsg == null) return;
    safeEmit(state.copyWith(clearActionError: true));
  }

  /// Called both by the "mark as watched" button and automatically when
  /// playback reaches the end. The endpoint is idempotent — re-sending keeps
  /// the lesson watched rather than toggling it off — so a duplicate call is
  /// harmless, but it is skipped anyway.
  Future<void> markCurrentWatched() async {
    final lesson = state.currentLesson;
    final lessonId = lesson?.id;
    if (lesson == null || lessonId == null) return;
    if (isWatched(lesson) || state.isMarkingWatched) return;

    // Optimistic: the tick appears at once, and is taken back if the request
    // fails, so the screen never claims progress the server did not record.
    safeEmit(
      state.copyWith(
        watchedLessonIds: {...state.watchedLessonIds, lessonId},
        isMarkingWatched: true,
        clearActionError: true,
      ),
    );

    final result = await _courseRepo.markLessonWatched(
      courseId: courseId,
      lessonId: lessonId,
    );

    result.fold(
      (failure) => safeEmit(
        state.copyWith(
          watchedLessonIds: {...state.watchedLessonIds}..remove(lessonId),
          isMarkingWatched: false,
          actionErrorMsg: failure is NotFoundFailure
              ? 'item_no_longer_available'
              : failure.message,
          isGone: failure is NotFoundFailure,
        ),
      ),
      (_) => safeEmit(state.copyWith(isMarkingWatched: false)),
    );
  }
}
