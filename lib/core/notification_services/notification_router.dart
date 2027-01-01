import 'dart:async';

import 'package:flutter/material.dart';

import '../../features/app/course/presentation/view/course_details_screen_screen.dart';
import '../../features/app/my-school/presentation/view/homework_details_screen.dart';
import '../../features/app/notifications/presentation/view/notifications_screen.dart';
import '../../features/app/orders/presentation/view/order_details_screen.dart';
import '../../features/app/product-details/presentation/view/product_details_screen.dart';
import '../../features/app/profile/data/repos/profile_repo.dart';
import '../../features/app/profile/presentation/view/edit_profile_screen.dart';
import '../../features/app/quizes/presentation/view/quiz_screen.dart';
import '../../features/app/quizes/presentation/view/quizes_screen.dart';
import '../navigation/main_nav_cubit.dart';
import '../utils/app_localizations.dart';
import '../utils/constats.dart';
import '../utils/services_locater.dart';

/// Where a notification takes the student. The FCM data payload and the
/// `meta` of `GET notifications` are the same map (values are strings).
sealed class NotificationTarget {
  const NotificationTarget();

  /// Null for an unknown type or a payload without what it needs: the API
  /// says to ignore unknown types and keys.
  static NotificationTarget? from(
    Map<String, dynamic> data, {
    String? title,
    String? body,
  }) {
    int? id(String key) => int.tryParse(data[key]?.toString() ?? '');

    switch (data['type']?.toString()) {
      case 'new_course':
        return _orNull(id('course_id'), OpenCourse.new);
      case 'new_quiz':
        return _orNull(id('quiz_id'), OpenQuiz.new);
      case 'new_product':
        return _orNull(id('product_id'), OpenProduct.new);
      case 'new_homework':
      case 'homework_graded':
        return _orNull(id('homework_id'), OpenHomework.new);
      case 'order_status':
        return _orNull(id('order_id'), OpenOrder.new);
      case 'feedback_reply':
        return ShowFeedbackReply(title: title ?? '', body: body ?? '');
      case 'profile_change':
        return const OpenProfile();
      case 'admin_broadcast':
        return _orNull(id('course_id'), OpenCourse.new) ??
            _orNull(id('quiz_id'), OpenQuiz.new) ??
            _orNull(id('product_id'), OpenProduct.new) ??
            // No gallery detail screen exists; the galleries are the news tab.
            (id('gallery_id') != null ? const OpenTab(MainTab.news) : null) ??
            _screen(data['screen']?.toString()) ??
            const OpenNotificationsList();
    }
    return null;
  }

  static NotificationTarget? _orNull(
    int? id,
    NotificationTarget Function(int id) build,
  ) => id == null ? null : build(id);

  static NotificationTarget? _screen(String? screen) => switch (screen) {
    'courses' => const OpenTab(MainTab.courses),
    'products' => const OpenTab(MainTab.store),
    'galleries' => const OpenTab(MainTab.news),
    'quizzes' => const OpenQuizList(),
    _ => null,
  };
}

final class OpenCourse extends NotificationTarget {
  final int courseId;
  const OpenCourse(this.courseId);
}

final class OpenQuiz extends NotificationTarget {
  final int quizId;
  const OpenQuiz(this.quizId);
}

final class OpenProduct extends NotificationTarget {
  final int productId;
  const OpenProduct(this.productId);
}

final class OpenHomework extends NotificationTarget {
  final int homeworkId;
  const OpenHomework(this.homeworkId);
}

final class OpenOrder extends NotificationTarget {
  final int orderId;
  const OpenOrder(this.orderId);
}

final class ShowFeedbackReply extends NotificationTarget {
  final String title;
  final String body;
  const ShowFeedbackReply({required this.title, required this.body});
}

final class OpenProfile extends NotificationTarget {
  const OpenProfile();
}

final class OpenTab extends NotificationTarget {
  final MainTab tab;
  const OpenTab(this.tab);
}

final class OpenQuizList extends NotificationTarget {
  const OpenQuizList();
}

final class OpenNotificationsList extends NotificationTarget {
  const OpenNotificationsList();
}

/// Bumped when a `profile_change` notification arrives, so an open profile
/// screen reloads the decided change.
final ValueNotifier<int> profileChangeSignal = ValueNotifier<int>(0);

/// Opens notification targets. A tap that arrives before the main screen is
/// up (the push that launched the app) waits until `MainScreen` attaches, so
/// the target opens over the app instead of over the splash.
class NotificationRouter {
  NotificationRouter._();

  static final NotificationRouter instance = NotificationRouter._();

  NotificationTarget? _pending;
  bool _mainAttached = false;

  /// Called by `MainScreen` once it is shown.
  void attachMain() {
    _mainAttached = true;
    final pending = _pending;
    _pending = null;
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _open(pending));
    }
  }

  void detachMain() => _mainAttached = false;

  /// A push was tapped (or a foreground notification).
  void openPayload(Map<String, dynamic> data, {String? title, String? body}) {
    final target = NotificationTarget.from(data, title: title, body: body);
    if (target == null) return;
    if (target is OpenProfile) unawaited(refreshProfile());
    if (isGuest) return;

    if (_mainAttached) {
      _open(target);
    } else {
      _pending = target;
    }
  }

  /// A `profile_change` arrived: the cached user and any open profile screen
  /// must show the decision.
  static Future<void> refreshProfile() async {
    if (isGuest || !getit.isRegistered<ProfileRepo>()) return;
    await getit.get<ProfileRepo>().getProfile();
    profileChangeSignal.value++;
  }

  void _open(NotificationTarget target) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    open(navigator, target);
  }

  /// Opens [target] on [navigator]; also used by the notification list.
  static Future<void> open(
    NavigatorState navigator,
    NotificationTarget target,
  ) async {
    switch (target) {
      case OpenCourse(:final courseId):
        await navigator.pushNamed(
          CourseDetailsScreen.routeName,
          arguments: CourseDetailsArgs(courseId: courseId),
        );
      case OpenQuiz(:final quizId):
        await navigator.pushNamed(
          QuizScreen.routeName,
          arguments: QuizArgs(quizId: quizId),
        );
      case OpenProduct(:final productId):
        await navigator.pushNamed(
          ProductDetailsScreen.routeName,
          arguments: ProductDetailsArgs(productId: productId),
        );
      case OpenHomework(:final homeworkId):
        await navigator.pushNamed(
          HomeworkDetailsScreen.routeName,
          arguments: HomeworkDetailsArgs(homeworkId: homeworkId),
        );
      case OpenOrder(:final orderId):
        await navigator.pushNamed(
          OrderDetailsScreen.routeName,
          arguments: OrderDetailsArgs(orderId: orderId),
        );
      case ShowFeedbackReply(:final title, :final body):
        await showModalBottomSheet<void>(
          context: navigator.context,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (context) => _FeedbackReplySheet(title: title, body: body),
        );
      case OpenProfile():
        await navigator.pushNamed(EditProfileScreen.routeName);
      case OpenTab(:final tab):
        navigator.popUntil((route) => route.isFirst);
        getit.get<MainNavCubit>().goTo(tab);
      case OpenQuizList():
        await navigator.pushNamed(QuizesScreen.routeName);
      case OpenNotificationsList():
        await navigator.pushNamed(NotificationsScreen.routeName);
    }
  }
}

class _FeedbackReplySheet extends StatelessWidget {
  final String title;
  final String body;

  const _FeedbackReplySheet({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title.isNotEmpty ? title : 'feedback_reply_title'.tr(context),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Text(
                  body,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
