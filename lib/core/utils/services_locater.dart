import 'dart:async';

import '../../features/app/notifications/presentation/view-model/notifications_badge_cubit/notifications_badge_cubit.dart';
import '../../features/app/notifications/data/repos/notifications_repo.dart';
import '../../features/app/notifications/data/repos/notifications_repo_impl.dart';
import '../../features/shared/settings/data/repos/app_settings_repo.dart';
import '../../features/shared/settings/data/repos/app_settings_repo_impl.dart';
import 'app_settings_holder.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import '../../features/app/cart/data/repos/cart_repo.dart';
import '../../features/app/cart/data/repos/cart_repo_impl.dart';
import '../../features/app/cart/presentation/view-model/cart_cubit/cart_cubit.dart';
import '../../features/app/course/data/repos/course_repo.dart';
import '../../features/app/course/data/repos/course_repo_impl.dart';
import '../../features/app/courses/presentation/view-model/course_favorites_cubit/course_favorites_cubit.dart';
import '../../features/app/courses/data/repos/courses_repo.dart';
import '../../features/app/courses/data/repos/courses_repo_impl.dart';
import '../../features/app/favorites/data/repos/favorites_repo.dart';
import '../../features/app/favorites/data/repos/favorites_repo_impl.dart';
import '../../features/app/favorites/presentation/view-model/favorites_cubit/favorites_cubit.dart';
import '../../features/app/leaderboard/data/repos/leaderboard_repo.dart';
import '../../features/app/leaderboard/data/repos/leaderboard_repo_impl.dart';
import '../../features/app/my-courses/data/repos/my_courses_repo.dart';
import '../../features/app/my-courses/data/repos/my_courses_repo_impl.dart';
import '../../features/app/my-school/data/repos/enrollment_repo.dart';
import '../../features/app/my-school/data/repos/enrollment_repo_impl.dart';
import '../../features/app/my-school/data/repos/homework_repo.dart';
import '../../features/app/my-school/data/repos/homework_repo_impl.dart';
import '../../features/app/news/data/repos/news_repo.dart';
import '../../features/app/news/data/repos/news_repo_impl.dart';
import '../../features/app/orders/data/repos/orders_repo.dart';
import '../../features/app/orders/data/repos/orders_repo_impl.dart';
import '../../features/app/orders/presentation/view-model/orders_cubit/orders_cubit.dart';
import '../../features/app/quizes/data/repos/quizzes_repo.dart';
import '../../features/app/quizes/data/repos/quizzes_repo_impl.dart';
import '../../features/app/product-details/data/repos/product_details_repo.dart';
import '../../features/app/product-details/data/repos/product_details_repo_impl.dart';
import '../../features/app/profile/data/repos/profile_repo.dart';
import '../../features/app/profile/data/repos/profile_repo_impl.dart';
import '../../features/app/profile/data/repos/profile_password_repo.dart';
import '../../features/app/profile/data/repos/profile_password_repo_impl.dart';
import '../../features/app/roboo-ai/data/repos/assistant_repo.dart';
import '../../features/app/roboo-ai/data/repos/assistant_repo_impl.dart';
import '../../features/app/roboo-ai/presentation/view-model/assistant_cubit/assistant_cubit.dart';
import '../../features/app/saved-lessons/data/local/saved_lessons_store.dart';
import '../../features/app/saved-lessons/data/repos/lesson_downloads_repo.dart';
import '../../features/app/saved-lessons/data/repos/lesson_downloads_repo_impl.dart';
import '../../features/app/saved-lessons/presentation/view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
import '../../features/app/store/data/repos/store_repo.dart';
import '../../features/app/store/data/repos/store_repo_impl.dart';
import '../../features/auth/data/repos/login_repo/login_repo.dart';
import '../../features/auth/data/repos/login_repo/login_repo_ipml.dart';
import '../../features/auth/data/repos/logout_repo/logout_repo.dart';
import '../../features/auth/data/repos/logout_repo/logout_repo_iplm.dart';
import '../../features/auth/data/repos/register_repo/register_repo.dart';
import '../../features/auth/data/repos/register_repo/register_repo_iplm.dart';
import '../../features/auth/data/repos/reset_password_repo/reset_password_repo.dart';
import '../../features/auth/data/repos/reset_password_repo/reset_password_repo_iplm.dart';
import '../../features/auth/data/repos/token_repo/token_repo.dart';
import '../../features/auth/data/repos/token_repo/token_repo_ipml.dart';
import '../../features/shared/complaints/data/repos/feedback_repo.dart';
import '../../features/shared/complaints/data/repos/feedback_repo_impl.dart';
import '../../features/shared/faq/data/repos/faq_repo.dart';
import '../../features/shared/faq/data/repos/faq_repo_impl.dart';
import '../../features/shared/privacy_policy/data/repos/legal_content_repo.dart';
import '../../features/shared/privacy_policy/data/repos/legal_content_repo_impl.dart';
import '../../features/shared/topics/data/repos/topics_repo.dart';
import '../../features/shared/topics/data/repos/topics_repo_impl.dart';
import '../../features/auth/data/repos/device_change_repo/device_change_repo.dart';
import '../../features/auth/data/repos/device_change_repo/device_change_repo_impl.dart';
import '../Api_services/api_services.dart';
import '../app_gate/app_gate.dart';
import '../app_start/app_start.dart';
import '../device/device_identity.dart';
import 'constats.dart';
import '../session/session_store.dart';
import '../session/token_vault.dart';
import '../video/saved_video_key.dart';
import '../notification_services/fcm_token_sync.dart';
import '../notification_services/notification.dart';
import 'google_auth_service.dart';
import 'cache_helper.dart';
import '../locale/locale_cubit.dart';
import '../../features/app/quizes/data/local/quiz_attempt_store.dart';
import '../navigation/main_nav_cubit.dart';

final getit = GetIt.instance;

/// Drops the app-wide cubits that hold one student's data, so the next one to
/// sign in on this phone never sees the previous cart, favorites or badge.
void resetUserScopedState() {
  _resetCubit<CartCubit>();
  _resetCubit<FavoritesCubit>();
  _resetCubit<CourseFavoritesCubit>();
  _resetCubit<NotificationsBadgeCubit>();
  _resetCubit<AssistantCubit>();
  // Stops its downloads. The files stay, in a folder only their owner's
  // account opens.
  _resetCubit<SavedLessonsCubit>();
  // The push token has to be registered again for the new account.
  unawaited(CacheHelper.removeData(key: FcmTokenSync.syncedKey));
  // A quiz someone else started on this phone is not the new user's.
  if (getit.isRegistered<QuizAttemptStore>()) {
    unawaited(getit.get<QuizAttemptStore>().clearAll());
  }
}

void _resetCubit<T extends BlocBase<Object?>>() {
  if (!getit.isRegistered<T>()) return;
  getit.resetLazySingleton<T>(disposingFunction: (cubit) => cubit.close());
}

void setupLocatorServices() {
  // Timeouts and base URL are configured in ApiServices.
  getit.registerLazySingleton<Dio>(() => Dio());
  getit.registerSingleton<SessionStore>(
    SessionStore(
      MigratingTokenVault(
        secure: const SecureTokenVault(),
        legacy: const PrefsTokenVault(),
      ),
      onUserChanged: resetUserScopedState,
    ),
  );

  getit.registerLazySingleton<LocaleCubit>(() => LocaleCubit());
  getit.registerLazySingleton<MainNavCubit>(() => MainNavCubit());
  getit.registerSingleton<DeviceIdentity>(DeviceIdentity());
  getit.registerSingleton<AppGate>(
    AppGate(getit.get<SessionStore>(), navigatorKey),
  );
  getit.registerLazySingleton<ApiServices>(
    () => ApiServices(
      getit.get<Dio>(),
      getit.get<SessionStore>(),
      deviceIdentity: getit.get<DeviceIdentity>(),
      gate: getit.get<AppGate>(),
    ),
  );

  // auth singleton
  getit.registerSingleton<RegisterRepo>(
    RegisterRepoIplm(getit.get<ApiServices>(), getit.get<SessionStore>()),
  );
  getit.registerSingleton<LoginRepo>(
    LoginRepoIpml(getit.get<ApiServices>(), getit.get<SessionStore>()),
  );
  getit.registerSingleton<DeviceChangeRepo>(
    DeviceChangeRepoImpl(getit.get<ApiServices>(), getit.get<SessionStore>()),
  );
  getit.registerLazySingleton<GoogleAuthService>(() => GoogleAuthService());
  getit.registerSingleton<LogoutRepo>(
    LogoutRepoIplm(getit.get<ApiServices>(), getit.get<SessionStore>()),
  );
  getit.registerSingleton<TokenRepo>(TokenRepoIpml(getit.get<ApiServices>()));
  getit.registerSingleton<ResetPasswordRepo>(
    ResetPasswordRepoImpl(getit.get<ApiServices>(), getit.get<SessionStore>()),
  );
  getit.registerSingleton<ProfilePasswordRepo>(
    ProfilePasswordRepoImpl(
      getit.get<ApiServices>(),
      getit.get<SessionStore>(),
    ),
  );
  getit.registerSingleton<ProfileRepo>(
    ProfileRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerLazySingleton<FirebaseApi>(() => FirebaseApi());
  getit.registerLazySingleton<FcmTokenSync>(
    () => FcmTokenSync(getit.get<ProfileRepo>(), getit.get<SessionStore>()),
  );
  getit.registerSingleton<LeaderboardRepo>(
    LeaderboardRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerSingleton<NewsRepo>(NewsRepoImpl(getit.get<ApiServices>()));
  getit.registerSingleton<EnrollmentRepo>(
    EnrollmentRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerSingleton<HomeworkRepo>(
    HomeworkRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerSingleton<CoursesRepo>(
    CoursesRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerLazySingleton<CourseFavoritesCubit>(
    () => CourseFavoritesCubit(getit.get<CoursesRepo>()),
  );
  getit.registerSingleton<CourseRepo>(CourseRepoImpl(getit.get<ApiServices>()));

  getit.registerSingleton<SavedVideoKey>(SavedVideoKey());
  getit.registerSingleton<LessonDownloadsRepo>(
    LessonDownloadsRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerLazySingleton<SavedLessonsCubit>(() {
    final userId = getit.get<SessionStore>().hasSession
        ? AppStart.cachedUser()?.id
        : null;
    return SavedLessonsCubit(
      downloadsRepo: getit.get<LessonDownloadsRepo>(),
      courseRepo: getit.get<CourseRepo>(),
      store: userId == null ? null : SavedLessonsStore(userId: userId),
      deviceKey: getit.get<SavedVideoKey>().load,
    );
  });

  getit.registerLazySingleton<NotificationsBadgeCubit>(
    () => NotificationsBadgeCubit(getit.get<NotificationsRepo>()),
  );

  getit.registerSingleton<NotificationsRepo>(
    NotificationsRepoImpl(getit.get<ApiServices>()),
  );

  getit.registerSingleton<AppSettingsRepo>(
    AppSettingsRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerSingleton<AppSettingsHolder>(
    AppSettingsHolder(
      getit.get<AppSettingsRepo>(),
      onMaintenance: getit.get<AppGate>().onMaintenance,
    ),
  );
  getit.registerSingleton<MyCoursesRepo>(
    MyCoursesRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerSingleton<StoreRepo>(StoreRepoImpl(getit.get<ApiServices>()));
  getit.registerSingleton<ProductDetailsRepo>(
    ProductDetailsRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerSingleton<CartRepo>(CartRepoImpl(getit.get<ApiServices>()));
  getit.registerLazySingleton<CartCubit>(
    () => CartCubit(getit.get<CartRepo>()),
  );
  getit.registerSingleton<FavoritesRepo>(
    FavoritesRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerLazySingleton<FavoritesCubit>(
    () => FavoritesCubit(getit.get<FavoritesRepo>()),
  );
  getit.registerSingleton<OrdersRepo>(OrdersRepoImpl(getit.get<ApiServices>()));
  getit.registerFactory<OrdersCubit>(
    () => OrdersCubit(getit.get<OrdersRepo>()),
  );
  getit.registerSingleton<FeedbackRepo>(
    FeedbackRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerSingleton<FaqRepo>(FaqRepoImpl(getit.get<ApiServices>()));
  getit.registerSingleton<LegalContentRepo>(
    LegalContentRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerSingleton<TopicsRepo>(TopicsRepoImpl(getit.get<ApiServices>()));
  getit.registerSingleton<AssistantRepo>(
    AssistantRepoImpl(getit.get<ApiServices>()),
  );
  getit.registerLazySingleton<AssistantCubit>(
    () => AssistantCubit(getit.get<AssistantRepo>()),
  );
  getit.registerSingleton<QuizAttemptStore>(PrefsQuizAttemptStore());
  getit.registerSingleton<QuizzesRepo>(
    QuizzesRepoImpl(getit.get<ApiServices>()),
  );
}
