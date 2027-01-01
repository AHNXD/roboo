class FeedbackRequestModel {
  /// What the feedback is about. `general` is the backend's default.
  static const List<String> categories = [
    'general',
    'course',
    'product',
    'quiz',
  ];

  final int rating;
  final String note;
  final String category;

  const FeedbackRequestModel({
    required this.rating,
    required this.note,
    this.category = 'general',
  });

  Map<String, dynamic> toJson() {
    return {'rating': rating, 'note': note, 'category': category};
  }
}
