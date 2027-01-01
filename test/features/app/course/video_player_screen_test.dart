import 'dart:async';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/video/saved_video_server.dart';
import 'package:roboo/core/widgets/app_video_player.dart';
import 'package:roboo/features/app/course/data/models/course_details_model.dart';
import 'package:roboo/features/app/course/data/models/lesson_model.dart';
import 'package:roboo/features/app/course/data/repos/course_repo.dart';
import 'package:roboo/features/app/course/presentation/view/video_player_screen.dart';
import 'package:roboo/features/app/saved-lessons/data/local/saved_lessons_store.dart';
import 'package:roboo/features/app/saved-lessons/data/models/saved_lesson_model.dart';
import 'package:roboo/features/app/saved-lessons/data/repos/lesson_downloads_repo.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view/widgets/saved_lesson_video.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/localized_app.dart';

class _Repo implements CourseRepo, LessonDownloadsRepo {
  int refreshes = 0;
  bool isOnline = false;

  @override
  Future<Either<Failure, CourseDetailsModel>> getCourseDetails({
    required int courseId,
  }) async {
    refreshes++;
    return isOnline
        ? right(CourseDetailsModel.fromJson(const {'id': 1}))
        : left(const NetworkFailure('noInternet'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Saved extends SavedLessonsCubit {
  _Saved(_Repo repo)
    : super(
        downloadsRepo: repo,
        courseRepo: repo,
        store: SavedLessonsStore(userId: 1),
        deviceKey: () async => Uint8List(32),
      ) {
    emit(const SavedLessonsEmpty());
  }

  String? problem;
  int checks = 0;

  void show(SavedLessonStatus status) => emit(
    SavedLessonsLoaded([
      SavedLessonModel(
        lessonId: 7,
        courseId: 1,
        quality: '720p',
        title: 'Motors',
        titleAr: '',
        courseTitle: '',
        courseTitleAr: '',
        durationSeconds: 60,
        order: 1,
        addedAt: DateTime(2027),
        status: status,
      ),
    ]),
  );

  void clear() => emit(const SavedLessonsEmpty());

  @override
  Future<String?> playProblem(int id) async {
    checks++;
    return problem;
  }

  /// Never ready: these tests are about which source the page picks.
  @override
  Future<SavedVideoServer> openVideo(int id) =>
      Completer<SavedVideoServer>().future;
}

void main() {
  late _Repo repo;
  late _Saved saved;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
    await getit.reset();
    repo = _Repo();
    saved = _Saved(repo);
    getit.registerSingleton<CourseRepo>(repo);
    getit.registerSingleton<SavedLessonsCubit>(saved);
  });
  tearDown(() async {
    await saved.close();
    await getit.reset();
  });

  /// There is no video plugin in tests, so the stream fails as it does without
  /// a connection.
  Future<void> open(WidgetTester tester) async {
    await pumpLocalized(tester, const SizedBox());
    final context = tester.element(find.byType(SizedBox).first);
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const VideoPlayerScreen(
            args: VideoPlayerArgs(
              courseId: 1,
              lessons: [
                LessonModel(
                  id: 7,
                  title: 'Motors',
                  videoUrl: 'https://example.com/v.mp4',
                  whatWillLearn: [],
                  whatWillLearnAr: [],
                  durationSeconds: 60,
                  isFreePreview: false,
                  isLocked: false,
                  isWatched: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  final button = find.text('Watch without internet');
  final onPhone = find.byType(SavedLessonVideo);
  final stream = find.byType(AppVideoPlayer);

  testWidgets('a lesson saved while it streams can be switched to the phone', (
    tester,
  ) async {
    await open(tester);
    expect(stream, findsOneWidget);
    saved.show(SavedLessonStatus.downloading);
    await tester.pump();
    expect(button, findsNothing);

    saved.show(SavedLessonStatus.complete);
    await tester.pump();
    expect(stream, findsOneWidget, reason: 'not interrupted by itself');
    await tester.tap(button);
    await tester.pump();
    expect(onPhone, findsOneWidget);
    expect(stream, findsNothing);
    expect(button, findsNothing);
    expect(find.text('Playing from your phone, without internet'), findsOne);

    // The copy may be in a low quality: back to the stream, and back again.
    await tester.tap(find.text('Watch online and choose the quality'));
    await tester.pump();
    expect(stream, findsOneWidget);
    expect(onPhone, findsNothing);
    await tester.tap(button);
    await tester.pump();
    expect(onPhone, findsOneWidget);

    saved.clear();
    await tester.pump();
    await tester.pump();
    expect(stream, findsOneWidget, reason: 'deleted while it was playing');
    await close(tester);
  });

  testWidgets('the saved copy takes over only without a connection', (
    tester,
  ) async {
    repo.isOnline = true;
    await open(tester);
    saved.show(SavedLessonStatus.complete);
    await tester.pump();
    final fail = tester.widget<AppVideoPlayer>(stream).onFailed!;
    fail();
    await tester.pump();
    expect(stream, findsOneWidget, reason: 'only its link had expired');

    repo.isOnline = false;
    fail();
    await tester.pump();
    await tester.pump();
    expect(onPhone, findsOneWidget);
    expect(stream, findsNothing);
    expect(find.textContaining('No connection.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a saved lesson opens from the phone at once', (tester) async {
    saved.show(SavedLessonStatus.complete);
    await open(tester);
    expect(onPhone, findsOneWidget);
    expect(stream, findsNothing);
    await close(tester);
  });

  testWidgets('a copy that cannot play gives way to the stream, once', (
    tester,
  ) async {
    saved
      ..problem = 'saved_lesson_needs_internet'
      ..show(SavedLessonStatus.complete);
    await open(tester);
    await tester.pump();
    expect(find.textContaining('Connect to the internet once'), findsOne);
    expect(stream, findsOneWidget);

    // The stream fails too; the two must not take turns for ever.
    await tester.pump(const Duration(seconds: 5));
    expect(saved.checks, 1);
    expect(repo.refreshes, 1);
    expect(button, findsOneWidget);
    await close(tester);
  });
}
