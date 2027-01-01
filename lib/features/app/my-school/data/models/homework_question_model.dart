import '../../../../../core/models/question_media_model.dart';
import 'enrollment_model.dart' show localizedInt, localizedText;

/// How one question is answered. Only question-by-question homework
/// (`per_question: true`) sends `answer_type`; otherwise a question with
/// options is multiple choice and one without is written.
enum HomeworkAnswerType { mcq, text, image, video }

class HomeworkQuestionModel {
  final int? id;
  final String? question;
  final String? questionAr;
  final int? order;
  final int? score;
  final List<HomeworkOptionModel> options;

  /// `answer_type` as sent; null outside question-by-question homework.
  final HomeworkAnswerType? declaredAnswerType;

  /// A picture or video shown above the answers, or null.
  final QuestionMediaModel? media;

  const HomeworkQuestionModel({
    this.id,
    this.question,
    this.questionAr,
    this.order,
    this.score,
    required this.options,
    this.declaredAnswerType,
    this.media,
  });

  /// What the student has to give for this question.
  HomeworkAnswerType get answerType =>
      declaredAnswerType ??
      (options.isNotEmpty ? HomeworkAnswerType.mcq : HomeworkAnswerType.text);

  static HomeworkAnswerType? _answerType(dynamic value) =>
      switch (value?.toString().toLowerCase()) {
        'mcq' => HomeworkAnswerType.mcq,
        'text' => HomeworkAnswerType.text,
        'image' => HomeworkAnswerType.image,
        'video' => HomeworkAnswerType.video,
        _ => null,
      };

  factory HomeworkQuestionModel.fromJson(Map<String, dynamic> json) {
    final options = json['options'];

    return HomeworkQuestionModel(
      id: localizedInt(json['id']),
      question: json['question']?.toString(),
      questionAr: json['question_ar']?.toString(),
      order: localizedInt(json['order']),
      score: localizedInt(json['score']),
      options: options is List
          ? options
                .whereType<Map<String, dynamic>>()
                .map(HomeworkOptionModel.fromJson)
                .toList()
          : const [],
      declaredAnswerType: _answerType(json['answer_type']),
      media: QuestionMediaModel.tryParse(json['media']),
    );
  }

  String questionFor(String languageCode) =>
      localizedText(languageCode, question, questionAr);
}

/// The student payload deliberately carries no `is_correct`; homework is graded
/// server-side, unlike quizzes.
class HomeworkOptionModel {
  final int? id;
  final String? label;
  final String? labelAr;
  final int? order;

  const HomeworkOptionModel({this.id, this.label, this.labelAr, this.order});

  factory HomeworkOptionModel.fromJson(Map<String, dynamic> json) {
    return HomeworkOptionModel(
      id: localizedInt(json['id']),
      label: json['label']?.toString(),
      labelAr: json['label_ar']?.toString(),
      order: localizedInt(json['order']),
    );
  }

  /// `label_ar` is only the Arabic wording of the option — never a hint about
  /// whether it is the right one.
  String labelFor(String languageCode) =>
      localizedText(languageCode, label, labelAr);
}
