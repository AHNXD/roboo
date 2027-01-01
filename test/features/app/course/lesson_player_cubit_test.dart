import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/features/app/course/data/models/course_details_model.dart';
import 'package:roboo/features/app/course/data/models/lesson_model.dart';
import 'package:roboo/features/app/course/data/repos/course_repo.dart';
import 'package:roboo/features/app/course/presentation/view-model/lesson_player_cubit/lesson_player_cubit.dart';

Map<String, dynamic> _lesson(String token) => {
  'id': 7,
  'title': 'Motors',
  'video_url': 'https://api.example.com/7/playlist.m3u8?token=$token',
};

class _FakeCourseRepo implements CourseRepo {
  int calls = 0;

  @override
  Future<Either<Failure, CourseDetailsModel>> getCourseDetails({
    required int courseId,
  }) async => right(
    CourseDetailsModel.fromJson({
      'id': courseId,
      'lessons': [_lesson('renewed${++calls}')],
    }),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('the link of one lesson can be renewed more than once', () async {
    final repo = _FakeCourseRepo();
    final cubit = LessonPlayerCubit(
      courseRepo: repo,
      courseId: 1,
      lessons: [LessonModel.fromJson(_lesson('old'))],
      initialIndex: 0,
    );
    addTearDown(cubit.close);

    await cubit.refreshExpiredUrls();
    expect(cubit.state.currentLesson?.videoUrl, endsWith('renewed1'));

    // A lesson left open for hours outlives the second link as well.
    await cubit.refreshExpiredUrls();
    expect(cubit.state.currentLesson?.videoUrl, endsWith('renewed2'));
  });

  test('two requests at once fetch the course once', () async {
    final repo = _FakeCourseRepo();
    final cubit = LessonPlayerCubit(
      courseRepo: repo,
      courseId: 1,
      lessons: [LessonModel.fromJson(_lesson('old'))],
      initialIndex: 0,
    );
    addTearDown(cubit.close);

    await Future.wait([cubit.refreshExpiredUrls(), cubit.refreshExpiredUrls()]);
    expect(repo.calls, 1);
  });
}
