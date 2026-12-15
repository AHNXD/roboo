import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/models/pagination_model.dart';
import 'package:roboo/features/app/courses/data/models/course_model.dart';
import 'package:roboo/features/app/courses/data/repos/courses_repo.dart';
import 'package:roboo/features/app/courses/presentation/view-model/courses_cubit/courses_cubit.dart';
import 'package:roboo/features/shared/topics/data/models/topic_model.dart';
import 'package:roboo/features/shared/topics/data/repos/topics_repo.dart';

typedef _Courses = Either<Failure, PagedResult<CourseModel>>;

class _FakeTopicsRepo implements TopicsRepo {
  @override
  Future<Either<Failure, List<TopicModel>>> getTopics({
    bool refresh = false,
  }) async => right(const [
    TopicModel(id: 10, slug: 'ai'),
    TopicModel(id: 20, slug: 'robotics'),
  ]);
}

/// Each request stays open until the test answers it, keyed by topic id.
class _FakeCoursesRepo implements CoursesRepo {
  final Map<int?, Completer<_Courses>> pending = {};

  @override
  Future<_Courses> getCourses({int? topicId, int page = 1}) =>
      (pending[topicId] = Completer<_Courses>()).future;

  void answer(int? topicId, int courseId) => pending[topicId]!.complete(
    right(
      PagedResult(
        items: [
          CourseModel.fromJson({'id': courseId}),
        ],
        pagination: PaginationModel.single,
      ),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeCoursesRepo courses;
  setUp(() => courses = _FakeCoursesRepo());

  test('a topic asked for up front is the only list requested', () async {
    final cubit = CoursesCubit(
      courses,
      _FakeTopicsRepo(),
      initialTopicSlug: 'robotics',
    );
    addTearDown(cubit.close);
    final loading = cubit.getCoursesData();
    await pumpEventQueue();

    expect(courses.pending.keys, [20]);
    courses.answer(20, 1);
    await loading;
    expect((cubit.state as CoursesLoaded).selectedIndex, 2);
  });

  test(
    'a topic asked for while the list is loading is applied after',
    () async {
      final cubit = CoursesCubit(courses, _FakeTopicsRepo());
      addTearDown(cubit.close);
      final loading = cubit.getCoursesData();
      await pumpEventQueue(); // topics are in, courses are not
      await cubit.selectTopicBySlug('robotics');
      courses.answer(null, 1);
      await pumpEventQueue();
      courses.answer(20, 200);
      await loading;

      final state = cubit.state as CoursesLoaded;
      expect(state.selectedIndex, 2);
      expect(state.courses.single.id, 200);
    },
  );

  test('an unknown topic falls back to all courses', () async {
    final cubit = CoursesCubit(
      courses,
      _FakeTopicsRepo(),
      initialTopicSlug: 'gone',
    );
    addTearDown(cubit.close);
    final loading = cubit.getCoursesData();
    await pumpEventQueue();
    courses.answer(null, 1);
    await loading;
    expect((cubit.state as CoursesLoaded).selectedIndex, 0);
  });

  test('a slow answer for a topic already left is ignored', () async {
    final cubit = CoursesCubit(courses, _FakeTopicsRepo());
    addTearDown(cubit.close);
    final loading = cubit.getCoursesData();
    await pumpEventQueue();
    courses.answer(null, 1);
    await loading;

    final first = cubit.selectTopic(1);
    final second = cubit.selectTopic(2);
    courses.answer(20, 200);
    await second;
    courses.answer(10, 100);
    await first;

    final state = cubit.state as CoursesLoaded;
    expect(state.selectedIndex, 2);
    expect(state.courses.single.id, 200);
  });
}
