import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/custom_appbar.dart';
import 'package:roboo/core/widgets/load_more_listener.dart';
import 'package:roboo/core/widgets/status_display_widget.dart';
import 'dart:async';

import 'package:roboo/core/notification_services/notification_router.dart';
import 'package:roboo/features/app/notifications/data/models/notification_model.dart';
import 'package:roboo/features/app/notifications/presentation/view-model/notifications_cubit/notifications_cubit.dart';
import 'package:roboo/core/widgets/load_more_indicator.dart';
import 'package:roboo/features/app/notifications/presentation/view/widgets/notification_day_groups.dart';

class NotificationsScreen extends StatelessWidget {
  static const String routeName = "/notifications";

  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          NotificationsCubit(getit.get(), getit.get())..getNotifications(),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: CustomAppbar(title: "notifications_title".tr(context)),
        body: SafeArea(
          child: BlocBuilder<NotificationsCubit, NotificationsState>(
            builder: (context, state) {
              return switch (state) {
                NotificationsInitial() ||
                NotificationsLoading() => StatusDisplayWidget(
                  message: "wait".tr(context),
                  withAnimation: true,
                ),
                NotificationsError(:final errorMsg) => StatusDisplayWidget(
                  message: errorMsg.tr(context),
                ),
                NotificationsEmpty() => StatusDisplayWidget(
                  message: "no_notifications".tr(context),
                ),
                NotificationsLoaded() => _NotificationsList(state: state),
              };
            },
          ),
        ),
      ),
    );
  }
}

class _NotificationsList extends StatelessWidget {
  final NotificationsLoaded state;

  const _NotificationsList({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<NotificationsCubit>();

    final rows = withDayHeadings(state.notifications, DateTime.now());

    return Column(
      children: [
        if (state.unreadCount > 0)
          _UnreadBar(count: state.unreadCount, onMarkAll: cubit.markAllRead),
        Expanded(
          child: RefreshIndicator(
            onRefresh: cubit.getNotifications,
            child: LoadMoreListener(
              canLoadMore: state.hasMore && !state.isLoadingMore,
              onLoadMore: cubit.loadMore,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: rows.length + (state.isLoadingMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= rows.length) {
                    return const LoadMoreIndicator(
                      padding: EdgeInsets.symmetric(vertical: 12),
                    );
                  }

                  return switch (rows[index]) {
                    DayHeading heading => _DayHeading(heading: heading),
                    NotificationEntry(:final notification) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _NotificationCard(
                        notification: notification,
                        onTap: () => _open(context, cubit, notification),
                      ),
                    ),
                  };
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Opening a notification marks it read and takes the student where its
  /// `meta` points — the same routing a tap on the push performs.
  void _open(
    BuildContext context,
    NotificationsCubit cubit,
    NotificationModel notification,
  ) {
    cubit.markRead(notification);

    final target = NotificationTarget.from(
      {'type': ?notification.type, ...notification.meta},
      title: notification.title,
      body: notification.body,
    );
    // Already on the list: a broadcast with nowhere to go stays here.
    if (target == null || target is OpenNotificationsList) return;
    if (target is OpenProfile) unawaited(NotificationRouter.refreshProfile());
    NotificationRouter.open(Navigator.of(context), target);
  }
}

/// "3 unread" and "mark all as read", above the list.
class _UnreadBar extends StatelessWidget {
  final int count;
  final VoidCallback onMarkAll;

  const _UnreadBar({required this.count, required this.onMarkAll});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.primaryColors.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count ${"notifications_unread".tr(context)}',
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryTwoColors,
              ),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: onMarkAll,
            icon: const Icon(
              Icons.done_all,
              size: 18,
              color: AppColors.primaryTwoColors,
            ),
            label: Text(
              "mark_all_read".tr(context),
              style: GoogleFonts.cairo(
                color: AppColors.primaryTwoColors,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayHeading extends StatelessWidget {
  final DayHeading heading;

  const _DayHeading({required this.heading});

  @override
  Widget build(BuildContext context) {
    final date = heading.date;
    final label = switch (heading.daysAgo) {
      0 => "notifications_today".tr(context),
      1 => "notifications_yesterday".tr(context),
      _ =>
        '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      child: Text(
        label,
        style: GoogleFonts.cairo(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: AppColors.textColor,
        ),
      ),
    );
  }
}

/// Icon and colour by notification type, from the app's palette.
(IconData, Color) _lookFor(String? type) => switch (type) {
  'new_course' => (Icons.school_outlined, AppColors.primaryTwoColors),
  'new_quiz' => (Icons.quiz_outlined, AppColors.aiCategoryShadowColor),
  'new_homework' => (Icons.assignment_outlined, AppColors.primaryColors),
  'homework_graded' => (
    Icons.grading_rounded,
    AppColors.programmingCategoryShadowColor,
  ),
  'new_product' => (
    Icons.storefront_outlined,
    AppColors.roboticCategoryShadowColor,
  ),
  'order_status' => (
    Icons.local_shipping_outlined,
    AppColors.roboticCategoryShadowColor,
  ),
  'feedback_reply' => (Icons.forum_outlined, AppColors.primaryTwoColors),
  'profile_change' => (
    Icons.manage_accounts_outlined,
    AppColors.primaryTwoColors,
  ),
  _ => (Icons.campaign_outlined, AppColors.red),
};

class _NotificationCard extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;

  const _NotificationCard({required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isUnread = !notification.isRead;
    final (icon, color) = _lookFor(notification.type);
    final time = notification.displayTime;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          // Unread is carried by fill, weight and a dot, not by colour alone.
          color: isUnread ? AppColors.cardBg : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isUnread ? AppColors.cardBorder : AppColors.borderColor,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          notification.title ?? '',
                          style: GoogleFonts.cairo(
                            fontSize: 14,
                            height: 1.4,
                            fontWeight: isUnread
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      if (time.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          time,
                          style: GoogleFonts.cairo(
                            fontSize: 11,
                            color: AppColors.textColor,
                          ),
                        ),
                      ],
                      if (isUnread) ...[
                        const SizedBox(width: 6),
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.primaryColors,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if ((notification.body ?? '').isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      notification.body!,
                      style: GoogleFonts.cairo(
                        color: AppColors.lightTextColor.withValues(alpha: 0.75),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
