import 'package:equatable/equatable.dart';

enum SavedLessonStatus {
  /// Waiting for the lesson before it.
  queued,
  downloading,

  /// Its turn, but there is no connection. Carries on by itself.
  offline,

  /// Stopped by the student.
  paused,
  failed,
  complete,
}

/// A lesson saved on this phone, or on its way there.
///
/// Stored as `<lessonId>.json` beside the video, with all the texts the saved
/// lessons screen needs without a connection.
class SavedLessonModel extends Equatable {
  final int lessonId;
  final int courseId;
  final String quality;
  final String title;
  final String titleAr;
  final String courseTitle;
  final String courseTitleAr;
  final int durationSeconds;
  final int order;
  final DateTime addedAt;

  final SavedLessonStatus status;

  /// A translation key, set when [status] is failed.
  final String? errorMsg;

  /// Read from the video file, not stored.
  final int receivedBytes;
  final int? totalBytes;

  /// The copy does not play after this; null means without a limit.
  final DateTime? offlineUntil;

  /// False for a free preview of a course the student does not own.
  final bool canMarkWatched;
  final bool isWatched;

  /// Watched without a connection: the server still has to be told.
  final bool isWatchedPending;

  const SavedLessonModel({
    required this.lessonId,
    required this.courseId,
    required this.quality,
    required this.title,
    required this.titleAr,
    required this.courseTitle,
    required this.courseTitleAr,
    required this.durationSeconds,
    required this.order,
    required this.addedAt,
    this.status = SavedLessonStatus.queued,
    this.errorMsg,
    this.receivedBytes = 0,
    this.totalBytes,
    this.offlineUntil,
    this.canMarkWatched = true,
    this.isWatched = false,
    this.isWatchedPending = false,
  });

  bool get isComplete => status == SavedLessonStatus.complete;

  /// 0 to 1; null while the size is unknown.
  double? get progress {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (receivedBytes / total).clamp(0, 1).toDouble();
  }

  String titleFor(String languageCode) => _pick(languageCode, title, titleAr);

  String courseTitleFor(String languageCode) =>
      _pick(languageCode, courseTitle, courseTitleAr);

  static String _pick(String languageCode, String en, String ar) {
    if (languageCode == 'ar' && ar.isNotEmpty) return ar;
    return en.isNotEmpty ? en : ar;
  }

  /// Null for a file that is damaged or from a version that is not understood.
  static SavedLessonModel? fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) return null;
    final lessonId = json['lesson_id'];
    final courseId = json['course_id'];
    final quality = json['quality'];
    if (lessonId is! int || courseId is! int || quality is! String) return null;
    String text(String key) => json[key]?.toString() ?? '';
    int number(String key) => json[key] is int ? json[key] as int : 0;
    return SavedLessonModel(
      lessonId: lessonId,
      courseId: courseId,
      quality: quality,
      title: text('title'),
      titleAr: text('title_ar'),
      courseTitle: text('course_title'),
      courseTitleAr: text('course_title_ar'),
      durationSeconds: number('duration_seconds'),
      order: number('order'),
      addedAt: DateTime.tryParse(text('added_at')) ?? DateTime(2027),
      status:
          SavedLessonStatus.values.asNameMap()[text('status')] ??
          SavedLessonStatus.queued,
      errorMsg: json['error']?.toString(),
      totalBytes: json['total_bytes'] is int
          ? json['total_bytes'] as int
          : null,
      offlineUntil: DateTime.tryParse(text('offline_until')),
      canMarkWatched: json['can_mark_watched'] == true,
      isWatched: json['is_watched'] == true,
      isWatchedPending: json['is_watched_pending'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'lesson_id': lessonId,
    'course_id': courseId,
    'quality': quality,
    'title': title,
    'title_ar': titleAr,
    'course_title': courseTitle,
    'course_title_ar': courseTitleAr,
    'duration_seconds': durationSeconds,
    'order': order,
    'added_at': addedAt.toIso8601String(),
    'status': status.name,
    'error': errorMsg,
    'total_bytes': totalBytes,
    'offline_until': offlineUntil?.toIso8601String(),
    'can_mark_watched': canMarkWatched,
    'is_watched': isWatched,
    'is_watched_pending': isWatchedPending,
  };

  /// [errorMsg] belongs to one status, so it is cleared unless given.
  SavedLessonModel copyWith({
    SavedLessonStatus? status,
    String? errorMsg,
    int? receivedBytes,
    int? totalBytes,
    DateTime? Function()? offlineUntil,
    bool? isWatched,
    bool? isWatchedPending,
  }) => SavedLessonModel(
    lessonId: lessonId,
    courseId: courseId,
    quality: quality,
    title: title,
    titleAr: titleAr,
    courseTitle: courseTitle,
    courseTitleAr: courseTitleAr,
    durationSeconds: durationSeconds,
    order: order,
    addedAt: addedAt,
    status: status ?? this.status,
    errorMsg: errorMsg ?? (status == null ? this.errorMsg : null),
    receivedBytes: receivedBytes ?? this.receivedBytes,
    totalBytes: totalBytes ?? this.totalBytes,
    offlineUntil: offlineUntil == null ? this.offlineUntil : offlineUntil(),
    canMarkWatched: canMarkWatched,
    isWatched: isWatched ?? this.isWatched,
    isWatchedPending: isWatchedPending ?? this.isWatchedPending,
  );

  @override
  List<Object?> get props => [
    lessonId,
    courseId,
    quality,
    title,
    titleAr,
    courseTitle,
    courseTitleAr,
    durationSeconds,
    order,
    addedAt,
    status,
    errorMsg,
    receivedBytes,
    totalBytes,
    offlineUntil,
    canMarkWatched,
    isWatched,
    isWatchedPending,
  ];
}
