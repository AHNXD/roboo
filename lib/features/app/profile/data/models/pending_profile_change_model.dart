import '../../../../../core/utils/api_media_url_resolver.dart';

/// A change to filled-in details (name, birth date, gender, photo) waiting for
/// an administrator: `data.pending_change` of `auth/me` and `auth/profile`.
/// The user keeps the old values until it is decided.
class PendingProfileChangeModel {
  final int? id;

  /// `pending`, `approved` or `rejected`.
  final String status;

  /// Field → requested value (`name`, `name_ar`, `birthdate`, `gender`).
  final Map<String, String> changes;
  final Map<String, String> previous;

  /// The requested photo, when the change includes one.
  final String? image;
  final String? reason;
  final String? createdAt;
  final String? decidedAt;

  const PendingProfileChangeModel({
    this.id,
    this.status = 'pending',
    this.changes = const {},
    this.previous = const {},
    this.image,
    this.reason,
    this.createdAt,
    this.decidedAt,
  });

  bool get isPending => status == 'pending';

  /// Null when [json] is not a change (the API sends `null` when there is none).
  static PendingProfileChangeModel? tryParse(dynamic json) {
    if (json is! Map) return null;
    final image = json['image']?.toString();
    return PendingProfileChangeModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}'),
      status: json['status']?.toString() ?? 'pending',
      changes: _stringMap(json['changes']),
      previous: _stringMap(json['previous']),
      image: (image == null || image.isEmpty)
          ? null
          : ApiMediaUrlResolver.resolve(image),
      reason: _text(json['reason']),
      createdAt: _text(json['created_at']),
      decidedAt: _text(json['decided_at']),
    );
  }

  /// The API sends `[]` for an empty object (PHP), so a list means "none".
  static Map<String, String> _stringMap(dynamic value) {
    if (value is! Map) return const {};
    return {
      for (final entry in value.entries)
        if (entry.value != null) entry.key.toString(): entry.value.toString(),
    };
  }

  static String? _text(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty || text == 'null') ? null : text;
  }
}
