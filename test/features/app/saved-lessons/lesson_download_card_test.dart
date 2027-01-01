import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/features/app/course/data/models/lesson_download_option.dart';
import 'package:roboo/features/app/course/data/models/lesson_model.dart';
import 'package:roboo/features/app/course/data/repos/course_repo.dart';
import 'package:roboo/features/app/saved-lessons/data/local/saved_lessons_store.dart';
import 'package:roboo/features/app/saved-lessons/data/models/saved_lesson_model.dart';
import 'package:roboo/features/app/saved-lessons/data/repos/lesson_downloads_repo.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view/widgets/lesson_download_card.dart';

import '../../../helpers/localized_app.dart';

class _NoRepo implements LessonDownloadsRepo, CourseRepo {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records what the card asks for; the states are set by hand.
class _Cubit extends SavedLessonsCubit {
  _Cubit({bool signedIn = true})
    : super(
        downloadsRepo: _NoRepo(),
        courseRepo: _NoRepo(),
        store: signedIn ? SavedLessonsStore(userId: 1) : null,
        deviceKey: () async => Uint8List(32),
      ) {
    emit(const SavedLessonsEmpty());
  }

  final calls = <String>[];

  void show(SavedLessonModel lesson) => emit(SavedLessonsLoaded([lesson]));

  @override
  Future<void> download(SavedLessonModel lesson) async {
    calls.add('download ${lesson.lessonId} ${lesson.quality}');
    show(lesson);
  }

  @override
  void pause(int id) => calls.add('pause');

  @override
  void resume(int id) => calls.add('resume');

  @override
  Future<void> delete(int id) async => calls.add('delete');
}

LessonModel _lesson(List<LessonDownloadOption> options) => LessonModel(
  id: 7,
  title: 'Motors',
  whatWillLearn: const [],
  whatWillLearnAr: const [],
  durationSeconds: 60,
  isFreePreview: false,
  isLocked: false,
  isWatched: false,
  downloadOptions: options,
);

void main() {
  const options = [
    LessonDownloadOption(quality: '360p', sizeBytes: 20 * 1024 * 1024),
    LessonDownloadOption(quality: '720p', sizeBytes: 48 * 1024 * 1024),
  ];

  Future<void> pump(
    WidgetTester tester,
    _Cubit cubit, {
    List<LessonDownloadOption> options = options,
  }) async {
    addTearDown(cubit.close);
    await pumpLocalized(
      tester,
      BlocProvider<SavedLessonsCubit>.value(
        value: cubit,
        child: LessonDownloadCard(
          lesson: _lesson(options),
          courseId: 1,
          courseTitle: 'Robots',
          courseTitleAr: 'روبوتات',
          canMarkWatched: true,
          isWatched: false,
        ),
      ),
    );
  }

  testWidgets('the student picks a quality and the download starts', (
    tester,
  ) async {
    final cubit = _Cubit();
    await pump(tester, cubit);
    await tester.tap(find.text('Save for offline'));
    await tester.pumpAndSettle();
    expect(find.text('20 MB'), findsOneWidget);
    await tester.tap(find.text('720p'));
    await tester.pumpAndSettle();

    expect(cubit.calls, ['download 7 720p']);
    expect(find.text('Waiting its turn'), findsOneWidget);
    expect(find.text('Save for offline'), findsNothing);
  });

  testWidgets('nothing is offered without options or an account', (
    tester,
  ) async {
    await pump(tester, _Cubit(), options: const []);
    expect(find.byType(Text), findsNothing);
    await pump(tester, _Cubit(signedIn: false));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('each state shows its own buttons', (tester) async {
    final cubit = _Cubit();
    // Saved earlier, and no longer offered: it must stay reachable.
    await pump(tester, cubit, options: const []);
    await tester.runAsync(
      () => cubit.download(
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
          receivedBytes: 512,
          totalBytes: 1024,
        ),
      ),
    );
    final lesson = cubit.state.lesson(7)!;
    cubit.calls.clear();

    cubit.show(lesson.copyWith(status: SavedLessonStatus.downloading));
    await tester.pump();
    expect(find.textContaining('50%'), findsOneWidget);
    await tester.tap(find.byTooltip('Pause download'));

    cubit.show(lesson.copyWith(status: SavedLessonStatus.paused));
    await tester.pump();
    await tester.tap(find.byTooltip('Continue download'));

    cubit.show(
      lesson.copyWith(
        status: SavedLessonStatus.failed,
        errorMsg: 'download_storage_full',
      ),
    );
    await tester.pump();
    expect(find.textContaining('not enough space'), findsOneWidget);
    await tester.tap(find.byTooltip('Retry'));
    expect(cubit.calls, ['pause', 'resume', 'resume']);

    cubit.show(lesson.copyWith(status: SavedLessonStatus.complete));
    await tester.pumpAndSettle();
    expect(find.text('Saved on your phone'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete saved lesson'));
    await tester.pumpAndSettle();
    expect(cubit.calls, hasLength(3), reason: 'asks first');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(cubit.calls.last, 'delete');
  });
}
