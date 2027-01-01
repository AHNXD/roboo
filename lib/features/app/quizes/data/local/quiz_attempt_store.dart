import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../core/utils/cache_helper.dart';

/// A quiz the student has started and not handed in yet.
///
/// The backend only sees the final answers, so the countdown lives on the
/// phone. Saving when it started (and what was answered) means leaving the
/// quiz, or the app, does not give the student a fresh timer.
class QuizAttempt {
  final DateTime startedAt;

  /// Question id → chosen answer id, for the questions already passed.
  final Map<int, int> answers;

  /// The question the student is on.
  final int questionIndex;

  /// The answer picked on [questionIndex] but not confirmed with "next" yet.
  final int? selectedAnswerId;

  const QuizAttempt({
    required this.startedAt,
    this.answers = const {},
    this.questionIndex = 0,
    this.selectedAnswerId,
  });

  Map<String, dynamic> toJson() => {
    'started_at': startedAt.millisecondsSinceEpoch,
    'answers': {
      for (final entry in answers.entries) '${entry.key}': entry.value,
    },
    'question_index': questionIndex,
    'selected': selectedAnswerId,
  };

  /// Null for anything that is not a saved attempt.
  static QuizAttempt? tryParse(Object? raw) {
    if (raw is! String) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      final started = json['started_at'];
      if (started is! int) return null;
      final answers = <int, int>{};
      final rawAnswers = json['answers'];
      if (rawAnswers is Map) {
        for (final entry in rawAnswers.entries) {
          final question = int.tryParse('${entry.key}');
          final answer = int.tryParse('${entry.value}');
          if (question != null && answer != null) answers[question] = answer;
        }
      }
      final index = json['question_index'];
      final selected = json['selected'];
      return QuizAttempt(
        startedAt: DateTime.fromMillisecondsSinceEpoch(started),
        answers: answers,
        questionIndex: index is int && index >= 0 ? index : 0,
        selectedAnswerId: selected is int ? selected : null,
      );
    } catch (_) {
      return null;
    }
  }
}

abstract interface class QuizAttemptStore {
  QuizAttempt? load(int quizId);

  Future<void> save(int quizId, QuizAttempt attempt);

  /// The quiz was handed in, or there is nothing left to hand in.
  Future<void> clear(int quizId);

  /// Every saved attempt: the user signed out, so they belong to someone else.
  Future<void> clearAll();
}

/// [QuizAttemptStore] on SharedPreferences, one key per quiz.
class PrefsQuizAttemptStore implements QuizAttemptStore {
  static const String keyPrefix = 'quiz_attempt_';

  SharedPreferences? get _prefs => CacheHelper.sharedPreferences;

  @override
  QuizAttempt? load(int quizId) =>
      QuizAttempt.tryParse(_prefs?.get('$keyPrefix$quizId'));

  @override
  Future<void> save(int quizId, QuizAttempt attempt) async {
    await _prefs?.setString('$keyPrefix$quizId', jsonEncode(attempt.toJson()));
  }

  @override
  Future<void> clear(int quizId) async {
    await _prefs?.remove('$keyPrefix$quizId');
  }

  @override
  Future<void> clearAll() async {
    final prefs = _prefs;
    if (prefs == null) return;
    for (final key in prefs.getKeys().where((k) => k.startsWith(keyPrefix))) {
      await prefs.remove(key);
    }
  }
}
