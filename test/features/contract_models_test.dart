import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/models/question_media_model.dart';
import 'package:roboo/core/navigation/main_nav_cubit.dart';
import 'package:roboo/core/notification_services/notification_router.dart';
import 'package:roboo/features/app/my-school/data/models/enrollment_model.dart';
import 'package:roboo/features/app/my-school/data/models/homework_question_model.dart';
import 'package:roboo/features/app/my-school/data/models/homework_submission_model.dart';
import 'package:roboo/features/app/profile/data/models/pending_profile_change_model.dart';
import 'package:roboo/features/auth/data/models/login_response_model.dart';
import 'package:roboo/features/shared/settings/data/models/app_settings_model.dart';

void main() {
  group('QuestionMediaModel', () {
    test('parses an image and a video', () {
      final image = QuestionMediaModel.tryParse({
        'type': 'image',
        'url': 'https://cdn.example/q.png',
      });
      expect(image!.isImage, isTrue);
      expect(image.url, 'https://cdn.example/q.png');

      final video = QuestionMediaModel.tryParse({
        'type': 'VIDEO',
        'url': 'https://cdn.example/q.mp4',
      });
      expect(video!.isVideo, isTrue);
    });

    test('null, a missing url or an unknown type is no media', () {
      expect(QuestionMediaModel.tryParse(null), isNull);
      expect(QuestionMediaModel.tryParse({'type': 'image'}), isNull);
      expect(
        QuestionMediaModel.tryParse({'type': 'audio', 'url': 'x.mp3'}),
        isNull,
      );
    });
  });

  group('PendingProfileChangeModel', () {
    test('reads the requested values', () {
      final change = PendingProfileChangeModel.tryParse({
        'id': 3,
        'status': 'pending',
        'changes': {'name': 'Sara', 'gender': 'female'},
        'previous': {'name': 'Sarah'},
      });
      expect(change!.isPending, isTrue);
      expect(change.changes, {'name': 'Sara', 'gender': 'female'});
      expect(change.previous['name'], 'Sarah');
    });

    test('null is no change, and PHP\'s [] is an empty map', () {
      expect(PendingProfileChangeModel.tryParse(null), isNull);
      final change = PendingProfileChangeModel.tryParse({
        'status': 'rejected',
        'changes': [],
      });
      expect(change!.changes, isEmpty);
      expect(change.isPending, isFalse);
    });
  });

  group('LoginUserModel.profileComplete', () {
    test('an older payload without the flag counts as complete', () {
      expect(LoginUserModel.fromJson({'id': 1}).profileComplete, isTrue);
    });

    test('reads the flag and the missing fields, and keeps them on save', () {
      final user = LoginUserModel.fromJson({
        'id': 1,
        'profile_complete': false,
        'missing_fields': ['birthdate'],
      });
      expect(user.profileComplete, isFalse);
      expect(user.missingFields, ['birthdate']);

      final again = LoginUserModel.fromJson(user.toJson());
      expect(again.profileComplete, isFalse);
      expect(again.missingFields, ['birthdate']);
    });
  });

  group('homework questions and submissions', () {
    test('answer_type wins; otherwise options decide', () {
      HomeworkAnswerType type(Map<String, dynamic> json) =>
          HomeworkQuestionModel.fromJson(json).answerType;

      expect(type({'answer_type': 'video'}), HomeworkAnswerType.video);
      expect(type({'answer_type': 'image'}), HomeworkAnswerType.image);
      expect(
        type({
          'options': [
            {'id': 1, 'label': 'A'},
          ],
        }),
        HomeworkAnswerType.mcq,
      );
      expect(type({}), HomeworkAnswerType.text);
    });

    test('files, videos and answers are matched to their question', () {
      final submission = HomeworkSubmissionModel.fromJson({
        'status': 'submitted',
        'answers': [
          {'question_id': 1, 'option_id': 9},
          {'question_id': 2, 'text': 'because'},
        ],
        'attachments': [
          {'id': 1, 'url': 'https://cdn.example/all.pdf'},
          {
            'id': 2,
            'question_id': 3,
            'url': 'https://cdn.example/q3.jpg',
            'is_image': true,
          },
        ],
        'videos': [
          {'id': 5, 'question_id': 4, 'status': 'pending', 'hls_url': null},
        ],
      });

      expect(submission.answers, [9]);
      expect(submission.answerFor(2)!.text, 'because');
      expect(submission.filesFor(null).single.displayName, 'all.pdf');
      expect(submission.filesFor(3).single.isImage, isTrue);
      expect(submission.videosFor(4), hasLength(1));
      expect(submission.isClosed, isFalse);
    });

    test('corrected and returned work is closed', () {
      for (final status in ['corrected', 'returned']) {
        expect(
          HomeworkSubmissionModel.fromJson({'status': status}).isClosed,
          isTrue,
        );
      }
    });
  });

  test('enrollment is_paused and settings maintenance flags', () {
    expect(EnrollmentModel.fromJson({'is_paused': true}).isPaused, isTrue);
    expect(EnrollmentModel.fromJson({}).isPaused, isFalse);

    final settings = AppSettingsModel.fromJson({
      'maintenance_mode': true,
      'maintenance_message': 'Back soon',
    });
    expect(settings.maintenanceMode, isTrue);
    expect(settings.maintenanceMessage, 'Back soon');
  });

  group('NotificationTarget.from', () {
    test('typed notifications open their item', () {
      expect(
        NotificationTarget.from({'type': 'new_course', 'course_id': '4'}),
        isA<OpenCourse>().having((t) => t.courseId, 'courseId', 4),
      );
      expect(
        NotificationTarget.from({
          'type': 'homework_graded',
          'homework_id': '8',
        }),
        isA<OpenHomework>().having((t) => t.homeworkId, 'homeworkId', 8),
      );
      expect(
        NotificationTarget.from({'type': 'order_status', 'order_id': '2'}),
        isA<OpenOrder>(),
      );
      expect(
        NotificationTarget.from({'type': 'profile_change'}),
        isA<OpenProfile>(),
      );
      expect(
        NotificationTarget.from(
          {'type': 'feedback_reply'},
          title: 'Reply',
          body: 'Thanks',
        ),
        isA<ShowFeedbackReply>().having((t) => t.body, 'body', 'Thanks'),
      );
    });

    test('an admin broadcast opens its link, else the notifications', () {
      expect(
        NotificationTarget.from({'type': 'admin_broadcast', 'quiz_id': '3'}),
        isA<OpenQuiz>(),
      );
      expect(
        NotificationTarget.from({'type': 'admin_broadcast', 'gallery_id': '1'}),
        isA<OpenTab>().having((t) => t.tab, 'tab', MainTab.news),
      );
      expect(
        NotificationTarget.from({
          'type': 'admin_broadcast',
          'screen': 'products',
        }),
        isA<OpenTab>().having((t) => t.tab, 'tab', MainTab.store),
      );
      expect(
        NotificationTarget.from({'type': 'admin_broadcast'}),
        isA<OpenNotificationsList>(),
      );
    });

    test('unknown types and missing ids are ignored', () {
      expect(NotificationTarget.from({'type': 'something_new'}), isNull);
      expect(NotificationTarget.from({'type': 'new_course'}), isNull);
      expect(NotificationTarget.from({}), isNull);
    });
  });
}
