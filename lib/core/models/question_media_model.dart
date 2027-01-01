import '../utils/api_media_url_resolver.dart';

/// `question.media` of quiz and homework questions: a picture or a plain MP4
/// shown above the answers. The API sends `null` when there is none.
class QuestionMediaModel {
  final String type;
  final String url;

  const QuestionMediaModel({required this.type, required this.url});

  bool get isImage => type == 'image';
  bool get isVideo => type == 'video';

  /// Null for `null`, a missing url, or a type the app does not know.
  static QuestionMediaModel? tryParse(dynamic json) {
    if (json is! Map) return null;
    final type = json['type']?.toString().toLowerCase().trim();
    final url = json['url']?.toString().trim();
    if (url == null || url.isEmpty) return null;
    if (type != 'image' && type != 'video') return null;
    return QuestionMediaModel(
      type: type!,
      // The resolver fixes relative and localhost urls, for videos as well.
      url: ApiMediaUrlResolver.resolve(url),
    );
  }
}
