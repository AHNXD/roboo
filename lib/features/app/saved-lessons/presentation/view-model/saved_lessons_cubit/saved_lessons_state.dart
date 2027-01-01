part of 'saved_lessons_cubit.dart';

sealed class SavedLessonsState extends Equatable {
  const SavedLessonsState();

  List<SavedLessonModel> get lessons => const [];

  SavedLessonModel? lesson(int? id) =>
      lessons.where((lesson) => lesson.lessonId == id).firstOrNull;

  @override
  List<Object?> get props => [lessons];
}

/// The folder has not been read yet.
final class SavedLessonsLoading extends SavedLessonsState {
  const SavedLessonsLoading();
}

final class SavedLessonsEmpty extends SavedLessonsState {
  const SavedLessonsEmpty();
}

final class SavedLessonsLoaded extends SavedLessonsState {
  /// By course, then in the course's own order.
  @override
  final List<SavedLessonModel> lessons;

  const SavedLessonsLoaded(this.lessons);
}
