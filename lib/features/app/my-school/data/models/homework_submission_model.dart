import '../../../../../core/utils/api_media_url_resolver.dart';
import 'enrollment_model.dart' show localizedInt;
import 'homework_question_result_model.dart';

/// Statuses seen on the API: `missing`, `submitted`, `corrected`, `returned`.
enum SubmissionStatus { missing, submitted, corrected, returned, unknown }

class HomeworkSubmissionModel {
  final int? id;
  final int? homeworkId;

  /// Free-text answer for `type: text` homework.
  final String? content;

  /// Selected option ids: the `[1, 4, 7]` form of `answers`, plus the
  /// `option_id`s of the `[{question_id, option_id, text}]` form.
  final List<int> answers;

  /// The `[{question_id, option_id, text}]` form of `answers`, used by
  /// question-by-question and written-question homework.
  final List<HomeworkAnswerEntry> answerEntries;

  final SubmissionStatus status;
  final int? score;
  final String? feedback;

  /// A mark stays hidden until the teacher releases it.
  final bool isScoreReleased;

  final String? submittedAt;
  final String? correctedAt;

  /// Per-question correction, released with the mark. Null on the wire while
  /// withheld; empty here.
  final List<HomeworkQuestionResultModel> questionResults;

  /// The first file the student uploaded (older single-file field).
  final HomeworkAttachmentModel? attachment;

  /// Every uploaded file; `question_id` says which question it answers
  /// (null for the homework as a whole).
  final List<HomeworkAttachmentModel> attachments;

  /// Uploaded videos, playable once `hls_url` is set.
  final List<HomeworkVideoModel> videos;

  const HomeworkSubmissionModel({
    this.id,
    this.homeworkId,
    this.content,
    required this.answers,
    required this.status,
    this.score,
    this.feedback,
    required this.isScoreReleased,
    this.submittedAt,
    this.correctedAt,
    this.questionResults = const [],
    this.attachment,
    this.answerEntries = const [],
    this.attachments = const [],
    this.videos = const [],
  });

  factory HomeworkSubmissionModel.fromJson(Map<String, dynamic> json) {
    final answers = json['answers'];
    final questionResults = json['question_results'];
    final entries = answers is List
        ? answers
              .whereType<Map>()
              .map(HomeworkAnswerEntry.fromJson)
              .where((entry) => entry.questionId != null)
              .toList()
        : const <HomeworkAnswerEntry>[];
    final attachments = json['attachments'];
    final videos = json['videos'];

    return HomeworkSubmissionModel(
      id: localizedInt(json['id']),
      homeworkId: localizedInt(json['homework_id']),
      content: json['content']?.toString(),
      answers: answers is List
          ? [
              ...answers
                  .where((a) => a is! Map)
                  .map(localizedInt)
                  .whereType<int>(),
              ...entries.map((entry) => entry.optionId).whereType<int>(),
            ]
          : const [],
      answerEntries: entries,
      attachments: attachments is List
          ? attachments
                .whereType<Map<String, dynamic>>()
                .map(HomeworkAttachmentModel.fromJson)
                .where((file) => file.url.isNotEmpty)
                .toList()
          : const [],
      videos: videos is List
          ? videos
                .whereType<Map<String, dynamic>>()
                .map(HomeworkVideoModel.fromJson)
                .toList()
          : const [],
      status: _parseStatus(json['status']),
      score: localizedInt(json['score']),
      feedback: json['feedback']?.toString(),
      isScoreReleased: json['is_score_released'] == true,
      attachment: json['attachment'] is Map<String, dynamic>
          ? HomeworkAttachmentModel.fromJson(
              json['attachment'] as Map<String, dynamic>,
            )
          : null,
      submittedAt: json['submitted_at']?.toString(),
      correctedAt: json['corrected_at']?.toString(),
      questionResults: questionResults is List
          ? questionResults
                .whereType<Map<String, dynamic>>()
                .map(HomeworkQuestionResultModel.fromJson)
                .toList()
          : const [],
    );
  }

  /// Correction detail only exists for MCQ homework, and only after release.
  HomeworkQuestionResultModel? resultFor(int? questionId) {
    if (questionId == null) return null;

    for (final result in questionResults) {
      if (result.questionId == questionId) return result;
    }
    return null;
  }

  /// The written answer or chosen option for [questionId], if any.
  HomeworkAnswerEntry? answerFor(int? questionId) {
    if (questionId == null) return null;
    for (final entry in answerEntries) {
      if (entry.questionId == questionId) return entry;
    }
    return null;
  }

  /// Files that belong to [questionId]; null asks for the homework-wide ones.
  /// The older single `attachment` stands in when `attachments` is absent.
  List<HomeworkAttachmentModel> filesFor(int? questionId) {
    final all = attachments.isNotEmpty
        ? attachments
        : [?attachment].where((file) => file.url.isNotEmpty).toList();
    return all.where((file) => file.questionId == questionId).toList();
  }

  List<HomeworkVideoModel> videosFor(int? questionId) =>
      videos.where((video) => video.questionId == questionId).toList();

  /// `corrected` and `returned` work is closed: the backend refuses another
  /// hand-in (422), so "hand in again" is not offered.
  bool get isClosed =>
      status == SubmissionStatus.corrected ||
      status == SubmissionStatus.returned;

  /// Never show a mark the teacher has not released. `is_score_released` is the
  /// backend's own gate, so it alone decides — also checking the status would
  /// hide a released mark if the two ever disagree.
  bool get hasVisibleScore => isScoreReleased && score != null;

  static SubmissionStatus _parseStatus(dynamic value) {
    return switch (value?.toString().toLowerCase()) {
      'missing' => SubmissionStatus.missing,
      'submitted' => SubmissionStatus.submitted,
      'corrected' => SubmissionStatus.corrected,
      'returned' => SubmissionStatus.returned,
      _ => SubmissionStatus.unknown,
    };
  }
}

/// One entry of the `[{question_id, option_id, text}]` form of `answers`.
class HomeworkAnswerEntry {
  final int? questionId;
  final int? optionId;
  final String? text;

  const HomeworkAnswerEntry({this.questionId, this.optionId, this.text});

  factory HomeworkAnswerEntry.fromJson(Map json) {
    final text = json['text']?.toString();
    return HomeworkAnswerEntry(
      questionId: localizedInt(json['question_id']),
      optionId: localizedInt(json['option_id']),
      text: (text == null || text.trim().isEmpty) ? null : text,
    );
  }
}

/// A file on a submission or a homework. The url is random, so the title
/// comes from `name`.
class HomeworkAttachmentModel {
  final int? id;
  final int? questionId;
  final String? name;
  final String? mimeType;
  final String url;
  final bool? _isImage;

  const HomeworkAttachmentModel({
    this.id,
    this.questionId,
    this.name,
    this.mimeType,
    required this.url,
    bool? isImage,
  }) : _isImage = isImage;

  factory HomeworkAttachmentModel.fromJson(Map<String, dynamic> json) {
    final isImage = json['is_image'];
    return HomeworkAttachmentModel(
      id: localizedInt(json['id']),
      questionId: localizedInt(json['question_id']),
      name: (json['name'] ?? json['title'])?.toString(),
      mimeType: json['mime_type']?.toString(),
      url: ApiMediaUrlResolver.resolve(json['url']?.toString()),
      isImage: isImage is bool ? isImage : null,
    );
  }

  /// `is_image` when the API sends it, otherwise the mime type.
  bool get isImage => _isImage ?? mimeType?.startsWith('image/') == true;

  bool get isVideo => !isImage && mimeType?.startsWith('video/') == true;

  String get displayName =>
      name?.trim().isNotEmpty == true ? name!.trim() : url.split('/').last;
}

/// An uploaded video. It is processed after upload: `status` is `pending` and
/// `hls_url` null until it can be played.
class HomeworkVideoModel {
  final int? id;
  final int? questionId;
  final String? name;
  final String? status;
  final int? durationSeconds;
  final String? hlsUrl;

  const HomeworkVideoModel({
    this.id,
    this.questionId,
    this.name,
    this.status,
    this.durationSeconds,
    this.hlsUrl,
  });

  factory HomeworkVideoModel.fromJson(Map<String, dynamic> json) {
    final hls = json['hls_url']?.toString().trim();
    return HomeworkVideoModel(
      id: localizedInt(json['id']),
      questionId: localizedInt(json['question_id']),
      name: json['name']?.toString(),
      status: json['status']?.toString(),
      durationSeconds: localizedInt(json['duration_seconds']),
      hlsUrl: (hls == null || hls.isEmpty) ? null : hls,
    );
  }

  bool get isPlayable => hlsUrl != null;
}
