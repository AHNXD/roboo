/// The answer of `GET lessons/{id}/download`.
class LessonDownloadLinkModel {
  /// A signed MP4 link. Short-lived, so it is used at once and never stored.
  final String url;

  /// Until when the saved copy may be played; null means without a limit.
  final DateTime? offlineUntil;

  const LessonDownloadLinkModel({required this.url, this.offlineUntil});

  /// Null when the answer holds no usable link.
  static LessonDownloadLinkModel? fromJson(Map<String, dynamic> json) {
    final url = json['url']?.toString().trim() ?? '';
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return LessonDownloadLinkModel(
      url: url,
      offlineUntil: DateTime.tryParse(json['offline_until']?.toString() ?? ''),
    );
  }
}
