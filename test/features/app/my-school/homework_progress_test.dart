import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/features/app/my-school/data/models/homework_model.dart';
import 'package:roboo/features/app/my-school/presentation/view/widgets/homework_status.dart';

HomeworkModel _homework({String? dueAt, Map<String, dynamic>? submission}) =>
    HomeworkModel.fromJson({
      'id': 1,
      'title': 'H',
      'type': 'mcq',
      'max_score': 10,
      'due_at': dueAt,
      'questions': [],
      'my_submission': submission,
    });

void main() {
  final future = DateTime.now().add(const Duration(days: 2)).toIso8601String();
  final past = DateTime.now()
      .subtract(const Duration(days: 2))
      .toIso8601String();

  test('nothing handed in: not submitted, or overdue once the date passed', () {
    expect(_homework(dueAt: future).progress, HomeworkProgress.notSubmitted);
    expect(_homework().progress, HomeworkProgress.notSubmitted);
    expect(_homework(dueAt: past).progress, HomeworkProgress.overdue);
  });

  test('handed in: awaiting the mark until the teacher releases it', () {
    expect(
      _homework(
        dueAt: past,
        submission: {'id': 1, 'status': 'submitted'},
      ).progress,
      HomeworkProgress.awaitingMark,
    );
    // Marked, but the score is not released yet.
    expect(
      _homework(
        submission: {
          'id': 1,
          'status': 'corrected',
          'score': 8,
          'is_score_released': false,
        },
      ).progress,
      HomeworkProgress.awaitingMark,
    );
  });

  test('a released score is marked', () {
    expect(
      _homework(
        submission: {
          'id': 1,
          'status': 'returned',
          'score': 9,
          'is_score_released': true,
        },
      ).progress,
      HomeworkProgress.marked,
    );
  });

  test('a submission the teacher marked missing reads as not handed in', () {
    // As the old chip did: `isOverdue` is false once any submission exists.
    expect(
      _homework(
        dueAt: past,
        submission: {'id': 1, 'status': 'missing'},
      ).progress,
      HomeworkProgress.notSubmitted,
    );
  });

  test('each state has its own label key', () {
    expect(
      HomeworkProgress.values.map((p) => p.labelKey).toSet(),
      hasLength(HomeworkProgress.values.length),
    );
  });
}
