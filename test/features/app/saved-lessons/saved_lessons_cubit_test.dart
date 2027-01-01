import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/video/saved_video_cipher.dart';
import 'package:roboo/core/video/saved_video_download.dart';
import 'package:roboo/features/app/course/data/repos/course_repo.dart';
import 'package:roboo/features/app/saved-lessons/data/local/saved_lessons_store.dart';
import 'package:roboo/features/app/saved-lessons/data/models/lesson_download_link_model.dart';
import 'package:roboo/features/app/saved-lessons/data/models/saved_lesson_model.dart';
import 'package:roboo/features/app/saved-lessons/data/repos/lesson_downloads_repo.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view-model/saved_lessons_cubit/saved_lessons_cubit.dart';

final _key = Uint8List(32);
const _size = 1000;

/// Writes a real encrypted file, so the store's own checks run on it.
void _write(String path, int bytes, {Uint8List? key}) {
  final header = SavedVideoHeader.create(key ?? _key, _size);
  File(path).writeAsBytesSync([...header.toBytes(), ...Uint8List(bytes)]);
}

class _Transfer implements VideoTransfer {
  _Transfer(this.url, this.path, this.onProgress);

  final String url;
  final String path;
  final void Function(int received, int total) onProgress;
  final _outcome = Completer<TransferOutcome>();
  bool stopped = false;

  @override
  Future<TransferOutcome> get outcome => _outcome.future;

  @override
  void stop() {
    stopped = true;
    if (!_outcome.isCompleted) _outcome.complete(TransferOutcome.stopped);
  }

  void receive(int bytes) {
    _write(path, bytes);
    onProgress(bytes, _size);
  }

  void end(TransferOutcome outcome) => _outcome.complete(outcome);

  void finish() {
    receive(_size);
    end(TransferOutcome.complete);
  }
}

class _Downloader implements VideoDownloader {
  final transfers = <_Transfer>[];
  _Transfer get last => transfers.last;

  @override
  Future<VideoTransfer> start({
    required String url,
    required String path,
    required Uint8List deviceKey,
    required void Function(int received, int total) onProgress,
  }) async {
    transfers.add(_Transfer(url, path, onProgress));
    return last;
  }
}

class _Links implements LessonDownloadsRepo {
  Either<Failure, LessonDownloadLinkModel> Function() answer = () =>
      right(const LessonDownloadLinkModel(url: 'https://cdn.example.com/v'));
  final asked = <(int, String)>[];

  @override
  Future<Either<Failure, LessonDownloadLinkModel>> getLink({
    required int lessonId,
    required String quality,
  }) async {
    asked.add((lessonId, quality));
    return answer();
  }
}

class _Courses implements CourseRepo {
  Either<Failure, Unit> answer = right(unit);
  final watched = <int>[];

  @override
  Future<Either<Failure, Unit>> markLessonWatched({
    required int courseId,
    required int lessonId,
  }) async {
    watched.add(lessonId);
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SavedLessonModel _lesson(int id, {bool canMarkWatched = true}) =>
    SavedLessonModel(
      lessonId: id,
      courseId: 1,
      quality: '720p',
      title: 'Lesson $id',
      titleAr: 'درس $id',
      courseTitle: 'Robots',
      courseTitleAr: 'روبوتات',
      durationSeconds: 60,
      order: id,
      addedAt: DateTime(2027).add(Duration(minutes: id)),
      canMarkWatched: canMarkWatched,
    );

void main() {
  late Directory root;
  late _Links links;
  late _Courses courses;
  late _Downloader downloader;
  late List<int> delays;
  late DateTime now;

  setUp(() {
    root = Directory.systemTemp.createTempSync();
    links = _Links();
    courses = _Courses();
    downloader = _Downloader();
    delays = [];
    now = DateTime(2027, 1, 10);
  });
  tearDown(() async {
    // A write the cubit did not wait for can still land in the folder while it
    // is being deleted.
    for (var tries = 0; root.existsSync(); tries++) {
      try {
        root.deleteSync(recursive: true);
      } on FileSystemException {
        if (tries == 20) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
  });

  SavedLessonsCubit open({
    int? userId = 5,
    Duration delay = Duration.zero,
    Future<Uint8List> Function()? deviceKey,
  }) {
    final cubit = SavedLessonsCubit(
      downloadsRepo: links,
      courseRepo: courses,
      store: userId == null
          ? null
          : SavedLessonsStore(userId: userId, root: () async => root),
      deviceKey: deviceKey ?? () async => _key,
      downloader: downloader,
      retryDelay: (attempt) {
        delays.add(attempt);
        return delay;
      },
      now: () => now,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  /// File work is real, so it needs real time.
  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 400 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(done(), isTrue, reason: 'did not happen in time');
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 60));

  SavedLessonStatus? statusOf(SavedLessonsCubit cubit, int id) =>
      cubit.state.lesson(id)?.status;

  File video(int id, {int userId = 5}) =>
      File('${root.path}/offline_lessons/$userId/$id.rbv');
  File details(int id) => File('${root.path}/offline_lessons/5/$id.json');

  /// The cubit does not wait for its writes. Closing the "app" before this one
  /// landed would test a lost write instead.
  Future<void> written(int id, String json) => until(
    () =>
        details(id).existsSync() &&
        details(id).readAsStringSync().contains(json),
  );

  Future<SavedLessonsCubit> withSavedLesson({DateTime? until_}) async {
    links.answer = () => right(
      LessonDownloadLinkModel(
        url: 'https://cdn.example.com/v',
        offlineUntil: until_,
      ),
    );
    final cubit = open();
    await cubit.download(_lesson(7));
    await until(() => downloader.transfers.isNotEmpty);
    downloader.last.finish();
    await until(() => statusOf(cubit, 7) == SavedLessonStatus.complete);
    await written(7, '"status":"complete"');
    links.asked.clear();
    return cubit;
  }

  test('lessons download one after another', () async {
    final cubit = open();
    await cubit.download(_lesson(1));
    await cubit.download(_lesson(2));
    await until(() => downloader.transfers.isNotEmpty);
    await settle();
    expect(downloader.transfers, hasLength(1));
    expect(statusOf(cubit, 2), SavedLessonStatus.queued);

    downloader.last.receive(500);
    expect(cubit.state.lesson(1)!.progress, 0.5);
    downloader.last.finish();
    await until(() => downloader.transfers.length == 2);
    expect(statusOf(cubit, 1), SavedLessonStatus.complete);
    expect(links.asked, [(1, '720p'), (2, '720p')]);
  });

  test('tapping twice saves the lesson once', () async {
    final cubit = open();
    await Future.wait([cubit.download(_lesson(1)), cubit.download(_lesson(1))]);
    await settle();
    expect(downloader.transfers, hasLength(1));
    expect(cubit.state.lessons, hasLength(1));
  });

  test('a lost connection is waited out, however long it takes', () async {
    final cubit = open();
    await cubit.download(_lesson(1));
    for (var i = 1; i <= 8; i++) {
      await until(() => downloader.transfers.length == i);
      downloader.last.end(TransferOutcome.offline);
    }
    await until(() => downloader.transfers.length == 9);
    expect(delays, [0, 1, 2, 3, 4, 5, 6, 7]);
    downloader.last.finish();
    await until(() => statusOf(cubit, 1) == SavedLessonStatus.complete);
  });

  test('a busy server is waited out for as long as it asks', () async {
    final link = links.answer;
    links.answer = () => left(
      const RateLimitedFailure(
        'too_many_requests',
        retryAfter: Duration(milliseconds: 5),
      ),
    );
    final cubit = open(delay: const Duration(minutes: 1));
    await cubit.download(_lesson(1));
    await until(() => links.asked.length > 6);
    expect(statusOf(cubit, 1), SavedLessonStatus.downloading);
    expect(delays, isEmpty, reason: 'the wait is the server\'s, not ours');

    links.answer = link;
    await until(() => downloader.transfers.isNotEmpty);
    downloader.last.finish();
    await until(() => statusOf(cubit, 1) == SavedLessonStatus.complete);
  });

  test('a lost connection does not use up the refusals', () async {
    final cubit = open();
    await cubit.download(_lesson(1));
    for (var i = 1; i <= 5; i++) {
      await until(() => downloader.transfers.length == i);
      downloader.last.end(TransferOutcome.offline);
    }
    await until(() => downloader.transfers.length == 6);
    downloader.last.end(TransferOutcome.refused);
    await until(() => downloader.transfers.length == 7);
    expect(statusOf(cubit, 1), isNot(SavedLessonStatus.failed));
  });

  test('a refusing server is given up on, and retry starts fresh', () async {
    final cubit = open();
    await cubit.download(_lesson(1));
    for (var i = 1; i <= 4; i++) {
      await until(() => downloader.transfers.length == i);
      downloader.last.end(TransferOutcome.refused);
    }
    await until(() => statusOf(cubit, 1) == SavedLessonStatus.failed);
    expect(cubit.state.lesson(1)!.errorMsg, 'download_failed');

    // The guides' app reused its expired link here for ever.
    links.asked.clear();
    cubit.resume(1);
    await until(() => downloader.transfers.length == 5);
    expect(links.asked, [(1, '720p')]);
    downloader.last.finish();
    await until(() => statusOf(cubit, 1) == SavedLessonStatus.complete);
    expect(cubit.state.lesson(1)!.errorMsg, isNull);
  });

  test('progress between refusals starts the count again', () async {
    final cubit = open();
    await cubit.download(_lesson(1));
    for (var i = 1; i <= 7; i++) {
      await until(() => downloader.transfers.length == i);
      downloader.last
        ..receive(i * 100)
        ..end(TransferOutcome.refused);
    }
    await until(() => downloader.transfers.length == 8);
    expect(statusOf(cubit, 1), SavedLessonStatus.downloading);
  });

  test('a full phone and a refused lesson fail at once, in words', () async {
    final cubit = open();
    await cubit.download(_lesson(1));
    await until(() => downloader.transfers.isNotEmpty);
    downloader.last.end(TransferOutcome.storageFull);
    await until(() => statusOf(cubit, 1) == SavedLessonStatus.failed);
    expect(cubit.state.lesson(1)!.errorMsg, 'download_storage_full');

    links.answer = () => left(const DownloadNotAllowedFailure());
    await cubit.download(_lesson(2));
    await until(() => statusOf(cubit, 2) == SavedLessonStatus.failed);
    expect(cubit.state.lesson(2)!.errorMsg, 'lesson.download_not_allowed');
    expect(delays, isEmpty);
  });

  test('pausing frees the line, and continuing keeps what is there', () async {
    final cubit = open();
    await cubit.download(_lesson(1));
    await cubit.download(_lesson(2));
    await until(() => downloader.transfers.isNotEmpty);
    final first = downloader.last..receive(400);

    cubit.pause(1);
    expect(statusOf(cubit, 1), SavedLessonStatus.paused);
    expect(first.stopped, isTrue);
    await until(() => downloader.transfers.length == 2);

    cubit.resume(1);
    downloader.last.finish();
    await until(() => downloader.transfers.length == 3);
    expect(cubit.state.lesson(1)!.receivedBytes, 400);
  });

  test('pausing ends the wait for a connection', () async {
    final cubit = open(delay: const Duration(hours: 1));
    await cubit.download(_lesson(1));
    await cubit.download(_lesson(2));
    await until(() => downloader.transfers.isNotEmpty);
    downloader.last.end(TransferOutcome.offline);
    await until(() => statusOf(cubit, 1) == SavedLessonStatus.offline);

    cubit.pause(1);
    await until(() => downloader.transfers.length == 2);
    expect(statusOf(cubit, 2), SavedLessonStatus.downloading);
  });

  test('cancelling removes the files, and it can be saved again', () async {
    final cubit = open();
    await cubit.download(_lesson(1));
    await until(() => downloader.transfers.isNotEmpty);
    downloader.last.receive(400);
    await settle();
    expect(video(1).existsSync(), isTrue);

    final deleting = cubit.delete(1);
    expect(cubit.state, isA<SavedLessonsEmpty>());
    await cubit.download(_lesson(1));
    await deleting;
    await until(() => downloader.transfers.length == 2);
    expect(video(1).existsSync(), isFalse, reason: 'starts from nothing');
    expect(statusOf(cubit, 1), SavedLessonStatus.downloading);
  });

  test('an unfinished download goes on after the app was closed', () async {
    final before = open();
    await before.download(_lesson(1));
    await before.download(_lesson(2));
    await until(() => downloader.transfers.isNotEmpty);
    downloader.last.receive(400);
    before.pause(2);
    await written(2, '"status":"paused"');
    await before.close();
    expect(downloader.last.stopped, isTrue);

    final after = open();
    await after.load();
    await until(() => downloader.transfers.length == 2);
    expect(after.state.lesson(1)!.receivedBytes, 400);
    expect(after.state.lesson(1)!.titleFor('ar'), 'درس 1');
    expect(statusOf(after, 2), SavedLessonStatus.paused);
  });

  test('the files decide what is saved, not the notes beside them', () async {
    final before = await withSavedLesson();
    await before.close();

    // Cut short behind the app's back.
    _write(video(7).path, 10);
    // A video without details, and details that are not JSON.
    _write(video(8).path, _size);
    details(9).writeAsStringSync('{broken');

    final after = open();
    await after.load();
    expect(after.state.lessons.map((l) => l.lessonId), [7]);
    expect(statusOf(after, 7), SavedLessonStatus.failed);
    expect(after.state.lesson(7)!.errorMsg, 'saved_lesson_damaged');
    expect(video(8).existsSync(), isFalse);
  });

  test('another account on this phone sees none of it', () async {
    await (await withSavedLesson()).close();

    final other = open(userId: 6);
    await other.load();
    expect(other.state, isA<SavedLessonsEmpty>());

    final guest = open(userId: null);
    await guest.download(_lesson(1));
    expect(guest.state, isA<SavedLessonsEmpty>());

    final owner = open();
    await owner.load();
    expect(statusOf(owner, 7), SavedLessonStatus.complete);
  });

  test('a saved lesson plays without asking the server', () async {
    final cubit = await withSavedLesson();
    expect(await cubit.playProblem(7), isNull);
    expect(links.asked, isEmpty);
    expect(await cubit.playProblem(99), 'saved_lesson_damaged');
  });

  test('after its time a lesson needs the server once', () async {
    final cubit = await withSavedLesson(until_: DateTime(2027, 2, 10));
    expect(await cubit.playProblem(7), isNull);
    expect(links.asked, isEmpty);

    now = DateTime(2027, 2, 11);
    links.answer = () => left(const NetworkFailure('noInternet'));
    expect(await cubit.playProblem(7), 'saved_lesson_needs_internet');

    links.answer = () => left(const ServerFailure('serverError'));
    expect(await cubit.playProblem(7), 'serverError');

    links.answer = () => left(const DownloadNotAllowedFailure());
    expect(await cubit.playProblem(7), 'saved_lesson_access_ended');

    links.answer = () => right(
      LessonDownloadLinkModel(
        url: 'https://cdn.example.com/v',
        offlineUntil: DateTime(2027, 3, 10),
      ),
    );
    expect(await cubit.playProblem(7), isNull);
    links.asked.clear();
    expect(await cubit.playProblem(7), isNull);
    expect(links.asked, isEmpty, reason: 'the new date is kept');
  });

  test('a copy about to run out is renewed while online', () async {
    final cubit = await withSavedLesson(until_: DateTime(2027, 2, 10));
    await cubit.syncWithServer();
    expect(links.asked, isEmpty);

    now = DateTime(2027, 2, 5);
    await cubit.syncWithServer();
    expect(links.asked, [(7, '720p')]);
  });

  test('a file under a lost key asks to be downloaded again', () async {
    final before = await withSavedLesson();
    await before.close();
    final after = open(deviceKey: () async => Uint8List(32)..[0] = 1);
    await after.load();
    expect(await after.playProblem(7), 'saved_lesson_damaged');
    expect(statusOf(after, 7), SavedLessonStatus.failed);
  });

  test('a key that cannot be read now does not condemn the file', () async {
    await (await withSavedLesson()).close();
    final after = open(deviceKey: () async => throw StateError('keystore'));
    await after.load();
    expect(await after.playProblem(7), 'error_tryAgain');
    expect(statusOf(after, 7), SavedLessonStatus.complete);
  });

  test('a lesson watched offline is reported once there is a line', () async {
    final before = await withSavedLesson();
    courses.answer = left(const NetworkFailure('noInternet'));
    await before.markWatched(7);
    expect(before.state.lesson(7)!.isWatched, isTrue);
    await written(7, '"is_watched_pending":true');
    await before.close();

    courses
      ..answer = right(unit)
      ..watched.clear();
    final after = open();
    await after.load();
    await until(() => courses.watched.isNotEmpty);
    await settle();
    await after.syncWithServer();
    expect(courses.watched, [7], reason: 'sent once');
  });

  test('a free preview is never reported as watched', () async {
    final cubit = open();
    await cubit.download(_lesson(1, canMarkWatched: false));
    await cubit.markWatched(1);
    expect(courses.watched, isEmpty);
  });
}
