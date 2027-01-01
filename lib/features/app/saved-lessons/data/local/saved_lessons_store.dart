import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../../core/video/saved_video_cipher.dart';
import '../models/saved_lesson_model.dart';

/// One student's saved lessons on disk: `offline_lessons/<userId>/`, holding
/// `<lessonId>.json` (the details) and `<lessonId>.rbv` (the encrypted video).
///
/// The files are the only record. There is no separate list that could get lost
/// or disagree with them, and another account on this phone has its own folder.
class SavedLessonsStore {
  SavedLessonsStore({
    required this.userId,
    Future<Directory> Function() root = getApplicationSupportDirectory,
  }) : _root = root;

  /// Counterpart: `AppDelegate.swift`.
  static const _channel = MethodChannel('roboo/storage');

  final int userId;
  final Future<Directory> Function() _root;
  Future<Directory>? _folder;

  /// Writes run one after another, so an older one never lands last.
  Future<void> _writes = Future.value();

  Future<Directory> _open() => _folder ??= _create().onError((error, stack) {
    _folder = null;
    Error.throwWithStackTrace(error!, stack);
  });

  Future<Directory> _create() async {
    // Built from today's folder each time: iOS moves it with every update.
    final all = Directory('${(await _root()).path}/offline_lessons');
    final folder = await Directory(
      '${all.path}/$userId',
    ).create(recursive: true);
    if (Platform.isIOS) {
      // Apple rejects apps that send gigabytes they can download again to
      // iCloud.
      try {
        await _channel.invokeMethod<void>('excludeFromBackup', all.path);
      } on PlatformException catch (error) {
        log('Saved lessons are not excluded from backup: ${error.code}');
      } on MissingPluginException {
        // Tests, and hosts without the channel.
      }
    }
    return folder;
  }

  Future<File> videoFile(int lessonId) async =>
      File('${(await _open()).path}/$lessonId.rbv');

  /// Every saved lesson, with its real state taken from its video file.
  Future<List<SavedLessonModel>> load() async {
    final lessons = <SavedLessonModel>[];
    final videos = <File>[];
    await for (final entry in (await _open()).list()) {
      if (entry is! File) continue;
      if (entry.path.endsWith('.rbv')) videos.add(entry);
      if (!entry.path.endsWith('.json')) continue;
      final lesson = await _read(entry);
      if (lesson != null) lessons.add(lesson);
    }

    // A video nobody can name cannot be listed or deleted by the student.
    final known = {for (final lesson in lessons) '${lesson.lessonId}.rbv'};
    for (final video in videos) {
      if (known.contains(video.uri.pathSegments.last)) continue;
      await _deleteIfThere(video);
    }
    return lessons;
  }

  Future<SavedLessonModel?> _read(File details) async {
    final SavedLessonModel? lesson;
    try {
      lesson = SavedLessonModel.fromJson(
        jsonDecode(await details.readAsString()),
      );
    } catch (_) {
      return null;
    }
    if (lesson == null) return null;

    final video = await videoFile(lesson.lessonId);
    final header = SavedVideoHeader.read(video);
    final received = header == null
        ? 0
        : await video.length() - SavedVideoHeader.length;
    final isWhole = header != null && received == header.videoSize;

    final status = switch (lesson.status) {
      _ when isWhole => SavedLessonStatus.complete,
      SavedLessonStatus.complete => SavedLessonStatus.failed,
      // The app was closed during the download: it goes on.
      SavedLessonStatus.downloading ||
      SavedLessonStatus.offline => SavedLessonStatus.queued,
      final other => other,
    };
    return lesson.copyWith(
      status: status,
      errorMsg: status != SavedLessonStatus.failed
          ? null
          : lesson.errorMsg ?? 'saved_lesson_damaged',
      receivedBytes: received,
      totalBytes: header?.videoSize,
    );
  }

  Future<void> save(SavedLessonModel lesson) => _enqueue(() async {
    final folder = await _open();
    // Written aside and renamed, so a crash leaves the old one and not half of
    // the new one.
    final draft = File('${folder.path}/${lesson.lessonId}.json.tmp');
    await draft.writeAsString(jsonEncode(lesson.toJson()), flush: true);
    await draft.rename('${folder.path}/${lesson.lessonId}.json');
  });

  Future<void> delete(int lessonId) => _enqueue(() async {
    final folder = await _open();
    await _deleteIfThere(File('${folder.path}/$lessonId.json'));
    await _deleteIfThere(await videoFile(lessonId));
  });

  Future<void> _enqueue(Future<void> Function() write) =>
      _writes = _writes.then((_) => write()).catchError((Object error) {
        log('Saved lessons: ${error.runtimeType}');
      });

  static Future<void> _deleteIfThere(File file) async {
    if (await file.exists()) await file.delete();
  }
}
