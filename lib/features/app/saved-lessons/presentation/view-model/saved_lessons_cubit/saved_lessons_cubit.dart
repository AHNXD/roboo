import 'dart:async';
import 'dart:developer';
import 'dart:math' show min, pow;
import 'dart:typed_data';

import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/errors/error_handler.dart';
import '../../../../../../core/errors/failuer.dart';
import '../../../../../../core/utils/safe_emit.dart';
import '../../../../../../core/video/saved_video_cipher.dart';
import '../../../../../../core/video/saved_video_download.dart';
import '../../../../../../core/video/saved_video_server.dart';
import '../../../../course/data/repos/course_repo.dart';
import '../../../data/local/saved_lessons_store.dart';
import '../../../data/models/lesson_download_link_model.dart';
import '../../../data/models/saved_lesson_model.dart';
import '../../../data/repos/lesson_downloads_repo.dart';

part 'saved_lessons_state.dart';

/// Why an attempt ended without the whole video.
class _Problem {
  final String message;

  /// No connection: tried again for as long as it takes.
  final bool isOffline;

  /// Trying again cannot help.
  final bool isFinal;

  /// The server is busy, not refusing: waited out like a lost connection.
  final bool isRateLimited;

  /// How long the server asked to wait, when it said.
  final Duration? retryAfter;

  const _Problem(
    this.message, {
    this.isOffline = false,
    this.isFinal = false,
    this.isRateLimited = false,
    this.retryAfter,
  });
}

/// Downloads lessons, one at a time, and knows what is saved on this phone.
///
/// App-wide and tied to the signed-in student: signing out closes it, which
/// stops the running download and leaves the files for their return.
class SavedLessonsCubit extends Cubit<SavedLessonsState>
    with SafeEmit<SavedLessonsState> {
  /// Refusals in a row, without a byte in between, before giving up.
  static const _maxRefusals = 4;

  /// Copies that run out this soon are renewed while there is a connection.
  static const _renewWithin = Duration(days: 7);

  final LessonDownloadsRepo _downloadsRepo;
  final CourseRepo _courseRepo;

  /// Null while nobody is signed in.
  final SavedLessonsStore? _store;
  final VideoDownloader _downloader;
  final Future<Uint8List> Function() _deviceKey;
  final Duration Function(int attempt) _retryDelay;
  final DateTime Function() _now;

  final Map<int, SavedLessonModel> _lessons = {};
  final Map<int, Future<void>> _deletions = {};

  /// The one download slot, taken before the first `await`.
  int? _activeId;
  Future<void> _running = Future.value();
  VideoTransfer? _transfer;
  Completer<void>? _delay;
  Future<void>? _loading;
  bool _isSyncing = false;

  SavedLessonsCubit({
    required LessonDownloadsRepo downloadsRepo,
    required CourseRepo courseRepo,
    required SavedLessonsStore? store,
    required Future<Uint8List> Function() deviceKey,
    VideoDownloader downloader = const IsolateVideoDownloader(),
    Duration Function(int attempt) retryDelay = _defaultDelay,
    DateTime Function() now = DateTime.now,
  }) : _downloadsRepo = downloadsRepo,
       _courseRepo = courseRepo,
       _store = store,
       _deviceKey = deviceKey,
       _downloader = downloader,
       _retryDelay = retryDelay,
       _now = now,
       super(const SavedLessonsLoading());

  /// 3, 6, 12, 24, 48, then 60 seconds.
  static Duration _defaultDelay(int attempt) =>
      Duration(seconds: min(60, 3 * pow(2, min(attempt, 5)).toInt()));

  bool get isSignedIn => _store != null;

  /// Reads what is on the phone and carries on with unfinished downloads.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      for (final lesson in await _store?.load() ?? const []) {
        _lessons[lesson.lessonId] = lesson;
      }
    } catch (error) {
      log('Saved lessons could not be read: ${error.runtimeType}');
    }
    _publish();
    _startNext();
    unawaited(syncWithServer());
  }

  void _publish() {
    final lessons = _lessons.values.toList()
      ..sort((a, b) {
        final byCourse = a.courseId.compareTo(b.courseId);
        if (byCourse != 0) return byCourse;
        final byOrder = a.order.compareTo(b.order);
        return byOrder != 0 ? byOrder : a.lessonId.compareTo(b.lessonId);
      });
    emit(
      lessons.isEmpty ? const SavedLessonsEmpty() : SavedLessonsLoaded(lessons),
    );
  }

  /// Progress alone is not written: it is the size of the video file.
  void _put(SavedLessonModel lesson, {bool write = true}) {
    if (isClosed) return;
    _lessons[lesson.lessonId] = lesson;
    _publish();
    if (write) unawaited(_store?.save(lesson));
  }

  void _setStatus(int id, SavedLessonStatus status, {String? errorMsg}) {
    final lesson = _lessons[id];
    if (lesson == null || lesson.status == status) return;
    _put(lesson.copyWith(status: status, errorMsg: errorMsg));
  }

  // --- What the student does ---

  /// Queues [lesson]. Does nothing if it is already there in any state.
  Future<void> download(SavedLessonModel lesson) async {
    await load();
    await _deletions[lesson.lessonId];
    if (isClosed || !isSignedIn || _lessons.containsKey(lesson.lessonId)) {
      return;
    }
    _put(lesson);
    _startNext();
  }

  void pause(int id) {
    final status = _lessons[id]?.status;
    if (status != SavedLessonStatus.queued &&
        status != SavedLessonStatus.downloading &&
        status != SavedLessonStatus.offline) {
      return;
    }
    _setStatus(id, SavedLessonStatus.paused);
    if (_activeId == id) _stopActive();
  }

  /// Continues a paused lesson or retries a failed one, from where it stopped.
  void resume(int id) {
    final status = _lessons[id]?.status;
    if (status != SavedLessonStatus.paused &&
        status != SavedLessonStatus.failed) {
      return;
    }
    _setStatus(id, SavedLessonStatus.queued);
    _startNext();
  }

  /// Cancels the download, or deletes the saved copy.
  Future<void> delete(int id) async {
    if (_lessons.remove(id) == null) return;
    _publish();
    final erasing = _erase(id);
    _deletions[id] = erasing;
    await erasing;
    unawaited(_deletions.remove(id));
  }

  Future<void> _erase(int id) async {
    if (_activeId == id) {
      _stopActive();
      // It may still be writing the file.
      await _running;
    }
    await _store?.delete(id);
  }

  // --- The queue ---

  void _startNext() {
    if (_activeId != null || isClosed) return;
    final waiting =
        _lessons.values
            .where((lesson) => lesson.status == SavedLessonStatus.queued)
            .toList()
          ..sort((a, b) => a.addedAt.compareTo(b.addedAt));
    if (waiting.isEmpty) return;
    final id = waiting.first.lessonId;
    _activeId = id;
    _running = _run(id).whenComplete(() {
      _activeId = null;
      _startNext();
    });
  }

  /// Still this one's turn: not paused, deleted or signed out meanwhile.
  bool _isActive(int id) {
    final status = _lessons[id]?.status;
    return !isClosed &&
        (status == SavedLessonStatus.downloading ||
            status == SavedLessonStatus.offline);
  }

  void _stopActive() {
    _transfer?.stop();
    final delay = _delay;
    if (delay != null && !delay.isCompleted) delay.complete();
  }

  Future<void> _run(int id) async {
    _setStatus(id, SavedLessonStatus.downloading);
    var attempt = 0;
    var refusals = 0;
    while (_isActive(id)) {
      final before = _lessons[id]!.receivedBytes;
      _Problem? problem;
      try {
        problem = await _attempt(id);
      } catch (error) {
        log('Lesson download: ${error.runtimeType}');
        problem = const _Problem('download_failed');
      }
      if (problem == null || !_isActive(id)) return;

      if (_lessons[id]!.receivedBytes > before) attempt = refusals = 0;
      if (!problem.isOffline && !problem.isRateLimited) refusals++;
      if (problem.isFinal || refusals >= _maxRefusals) {
        _setStatus(id, SavedLessonStatus.failed, errorMsg: problem.message);
        return;
      }
      if (problem.isOffline) _setStatus(id, SavedLessonStatus.offline);
      await _wait(problem.retryAfter ?? _retryDelay(attempt));
      attempt++;
    }
  }

  Future<void> _wait(Duration duration) async {
    final delay = _delay = Completer<void>();
    final timer = Timer(duration, () {
      if (!delay.isCompleted) delay.complete();
    });
    await delay.future;
    timer.cancel();
  }

  /// Null when the video is complete, or when it is no longer wanted.
  Future<_Problem?> _attempt(int id) async {
    // Asked for every time, so an expired link never gets in the way.
    final answer = await _getLink(_lessons[id]!);
    if (!_isActive(id)) return null;
    final link = answer.fold((_) => null, (link) => link);
    if (link == null) {
      return answer.fold(_problemOf, (_) => null);
    }
    _put(_lessons[id]!.copyWith(offlineUntil: () => link.offlineUntil));

    final path = (await _store!.videoFile(id)).path;
    final transfer = await _downloader.start(
      url: link.url,
      path: path,
      deviceKey: await _deviceKey(),
      onProgress: (received, total) => _onProgress(id, received, total),
    );
    _transfer = transfer;
    if (!_isActive(id)) transfer.stop();
    final outcome = await transfer.outcome;
    _transfer = null;
    if (!_isActive(id)) return null;

    switch (outcome) {
      case TransferOutcome.complete:
        final lesson = _lessons[id]!;
        _put(
          lesson.copyWith(
            status: SavedLessonStatus.complete,
            receivedBytes: lesson.totalBytes,
          ),
        );
        return null;
      case TransferOutcome.stopped:
        return null;
      case TransferOutcome.offline:
        return const _Problem('noInternet', isOffline: true);
      case TransferOutcome.refused:
        return const _Problem('download_failed');
      case TransferOutcome.storageFull:
        return const _Problem('download_storage_full', isFinal: true);
      case TransferOutcome.notAVideo:
        return const _Problem('download_failed', isFinal: true);
    }
  }

  void _onProgress(int id, int received, int total) {
    if (!_isActive(id)) return;
    _put(
      _lessons[id]!.copyWith(
        status: SavedLessonStatus.downloading,
        receivedBytes: received,
        totalBytes: total,
      ),
      write: false,
    );
  }

  Future<Either<Failure, LessonDownloadLinkModel>> _getLink(
    SavedLessonModel lesson,
  ) => _downloadsRepo.getLink(
    lessonId: lesson.lessonId,
    quality: lesson.quality,
  );

  static _Problem _problemOf(Failure failure) => switch (failure) {
    NetworkFailure() => const _Problem('noInternet', isOffline: true),
    NotFoundFailure() || ValidationFailure() => const _Problem(
      'download_not_available',
      isFinal: true,
    ),
    DownloadNotAllowedFailure() => _Problem(failure.message, isFinal: true),
    RateLimitedFailure(:final retryAfter) => _Problem(
      failure.message,
      isRateLimited: true,
      retryAfter: retryAfter,
    ),
    _ => _Problem(failure.message),
  };

  // --- Watching ---

  /// Checks a saved lesson before it plays. Returns the reason it cannot, as a
  /// translation key, or null when it can.
  Future<String?> playProblem(int id) async {
    await load();
    final lesson = _lessons[id];
    final store = _store;
    if (lesson == null || store == null || !lesson.isComplete) {
      return 'saved_lesson_damaged';
    }

    final Uint8List key;
    try {
      key = await _deviceKey();
    } catch (_) {
      // The phone's storage did not answer. The file may be fine.
      return ErrorHandler.errorTryAgain;
    }
    final header = SavedVideoHeader.read(await store.videoFile(id));
    if (header == null || !header.opensWith(key)) {
      _setStatus(
        id,
        SavedLessonStatus.failed,
        errorMsg: 'saved_lesson_damaged',
      );
      return 'saved_lesson_damaged';
    }

    if (!_hasEnded(lesson)) return null;
    final failure = await _renew(lesson);
    final renewed = _lessons[id];
    return switch (failure) {
      null when renewed != null && !_hasEnded(renewed) => null,
      null ||
      NotFoundFailure() ||
      DownloadNotAllowedFailure() => 'saved_lesson_access_ended',
      NetworkFailure() => 'saved_lesson_needs_internet',
      _ => failure.message,
    };
  }

  bool _hasEnded(SavedLessonModel lesson) =>
      lesson.offlineUntil?.isBefore(_now()) ?? false;

  Future<Failure?> _renew(SavedLessonModel lesson) async {
    final answer = await _getLink(lesson);
    return answer.fold((failure) => failure, (link) {
      final current = _lessons[lesson.lessonId];
      if (current != null) {
        _put(current.copyWith(offlineUntil: () => link.offlineUntil));
      }
      return null;
    });
  }

  /// Opens the saved copy for the player. The caller closes it.
  Future<SavedVideoServer> openVideo(int id) async =>
      SavedVideoServer.open(await _store!.videoFile(id), await _deviceKey());

  /// The student reached the end of a saved lesson. Without a connection the
  /// server is told later.
  Future<void> markWatched(int id) async {
    final lesson = _lessons[id];
    if (lesson == null || !lesson.canMarkWatched || lesson.isWatched) return;
    _put(lesson.copyWith(isWatched: true, isWatchedPending: true));
    await _reportWatched(lesson);
  }

  Future<void> _reportWatched(SavedLessonModel lesson) async {
    final result = await _courseRepo.markLessonWatched(
      courseId: lesson.courseId,
      lessonId: lesson.lessonId,
    );
    final isOffline = result.fold((f) => f is NetworkFailure, (_) => false);
    final current = _lessons[lesson.lessonId];
    if (isOffline || current == null) return;
    _put(current.copyWith(isWatchedPending: false));
  }

  /// Sends what was watched offline and renews copies that are about to run
  /// out. Sends nothing when there is neither.
  Future<void> syncWithServer() async {
    await load();
    if (_isSyncing) return;
    _isSyncing = true;
    final soon = _now().add(_renewWithin);
    for (final lesson in _lessons.values.toList()) {
      if (isClosed) break;
      if (lesson.isWatchedPending) await _reportWatched(lesson);
      if (lesson.isComplete && (lesson.offlineUntil?.isBefore(soon) ?? false)) {
        await _renew(lesson);
      }
    }
    _isSyncing = false;
  }

  @override
  Future<void> close() {
    _stopActive();
    return super.close();
  }
}
