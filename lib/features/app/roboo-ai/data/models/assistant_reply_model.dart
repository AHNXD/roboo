/// A reply of `POST assistant/chat`. `on_topic` is left out: an off-topic
/// question gets a ready polite reply, shown like any other.
class AssistantReplyModel {
  final String reply;

  /// Questions left today. Null when the server does not say.
  final int? remainingToday;

  const AssistantReplyModel({required this.reply, this.remainingToday});

  /// Null when there is no reply to show.
  static AssistantReplyModel? fromJson(Map<String, dynamic> json) {
    final reply = json['reply']?.toString().trim() ?? '';
    if (reply.isEmpty) return null;
    return AssistantReplyModel(
      reply: reply,
      remainingToday: int.tryParse(json['remaining_today']?.toString() ?? ''),
    );
  }
}
