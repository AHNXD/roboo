import 'package:roboo/features/app/notifications/presentation/view/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:roboo/features/app/quizes/presentation/view/quiz_result_screen.dart';
import 'package:roboo/features/app/my-school/presentation/view/homework_details_screen.dart';
import 'package:roboo/features/app/my-school/presentation/view/my_school_screen.dart';
import 'package:roboo/features/app/course/presentation/view/course_details_screen_screen.dart';
import 'package:roboo/features/app/courses/presentation/view/courses_screen.dart';
import 'package:roboo/features/app/games/presentation/view/games_screen.dart';
import 'package:roboo/features/app/home/presentation/view/home_screen.dart';
import 'package:roboo/features/app/news/presentation/view/news_screen.dart';
import 'package:roboo/features/app/profile/presentation/view/change_password_screen.dart';
import 'package:roboo/features/app/profile/presentation/view/edit_profile_screen.dart';
import 'package:roboo/features/app/profile/presentation/view/profile_menu_screen.dart';
import 'package:roboo/features/app/quizes/presentation/view/quizes_screen.dart';
import 'package:roboo/features/app/store/presentation/view/store_screen.dart';
import 'package:roboo/features/auth/presentation/views/forget-password/presentation/view/forget_password_screen.dart';
import 'package:roboo/features/shared/faq/presentation/view/faq_screen.dart';

import '../../features/app/cart/presentation/view/cart_screen.dart';
import '../../features/app/favorites/presentation/view/favorites_screen.dart';
import '../../features/app/leaderboard/presentation/view/leaderboard_screen.dart';
import '../../features/app/orders/presentation/view/order_details_screen.dart';
import '../../features/app/orders/presentation/view/order_history_screen.dart';
import '../../features/app/product-details/presentation/view/product_details_screen.dart';
import '../../features/app/my-courses/presentation/view/my_courses_screen.dart';
import '../../features/app/quizes/presentation/view/quiz_screen.dart';
import '../../features/app/saved-lessons/presentation/view/saved_lessons_screen.dart';
import '../../features/app/roboo-ai/presentation/view/roboo_ai_screen.dart';
import '../../features/auth/presentation/views/login/view/login_screen.dart';
import '../../features/auth/presentation/views/register/view/register_screen.dart';
import '../../features/auth/presentation/views/register/view/register_verification_screen.dart';
import '../../features/shared/complaints/presentation/view/complaints_screen.dart';
import '../../features/shared/on-boarding/presentation/view/on_boarding_screen.dart';
import '../../features/shared/privacy_policy/presentation/view/privacy_policy_screen.dart';
import '../../features/shared/privacy_policy/presentation/view/terms_of_use_screen.dart';
import '../../features/shared/settings/view/settings_screen.dart';
import '../../features/shared/splash/presentation/view/splash_screen.dart';
import '../../features/app/profile/presentation/view/complete_profile_screen.dart';
import '../../features/auth/presentation/views/move-device/move_device_screen.dart';
import '../../features/shared/maintenance/presentation/view/maintenance_screen.dart';
import '../widgets/main_screen.dart';

import '../../features/shared/first-run/presentation/view/choose_language_screen.dart';
import '../../features/shared/first-run/presentation/view/intro_screen.dart';

class Routes {
  static Map<String, Widget Function(BuildContext)> routes = {
    //auth
    LoginScreen.routeName: (context) => LoginScreen(),
    RegisterScreen.routeName: (context) => RegisterScreen(),
    RegisterVerificationScreen.routeName: (context) {
      final email = ModalRoute.of(context)?.settings.arguments;
      return RegisterVerificationScreen(email: email?.toString() ?? '');
    },
    ForgotPasswordScreen.routeName: (context) => ForgotPasswordScreen(),
    MoveDeviceScreen.routeName: (context) => MoveDeviceScreen.fromRouteArgs(
      ModalRoute.of(context)?.settings.arguments,
    ),
    CompleteProfileScreen.routeName: (context) =>
        CompleteProfileScreen.fromRouteArgs(
          ModalRoute.of(context)?.settings.arguments,
        ),
    MaintenanceScreen.routeName: (context) => MaintenanceScreen.fromRouteArgs(
      ModalRoute.of(context)?.settings.arguments,
    ),

    //user
    MainScreen.routeName: (context) => MainScreen(),

    //shared
    SettingsScreen.routeName: (context) => SettingsScreen(),
    SplashScreen.routeName: (context) => SplashScreen(),
    ChooseLanguageScreen.routeName: (context) => const ChooseLanguageScreen(),
    IntroScreen.routeName: (context) => const IntroScreen(),
    PrivacyPolicyScreen.routeName: (context) => PrivacyPolicyScreen(),
    TermsOfUseScreen.routeName: (context) => TermsOfUseScreen(),
    FaqScreen.routeName: (context) => FaqScreen(),
    ComplaintsScreen.routeName: (context) => ComplaintsScreen(),

    //home
    HomeScreen.routeName: (context) => HomeScreen(),
    CoursesScreen.routeName: (context) => CoursesScreen(),
    NewsScreen.routeName: (context) => NewsScreen(),
    StoreScreen.routeName: (context) => StoreScreen(),

    //product details
    ProductDetailsScreen.routeName: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return ProductDetailsScreen.fromRouteArgs(args);
    },

    //cart
    CartScreen.routeName: (context) => CartScreen(),

    //favorites
    FavoritesScreen.routeName: (context) => FavoritesScreen(),

    //orders
    OrderHistoryScreen.routeName: (context) => OrderHistoryScreen(),
    OrderDetailsScreen.routeName: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return OrderDetailsScreen.fromRouteArgs(args);
    },

    //onboarding
    OnboardingScreen.routeName: (context) => OnboardingScreen(),

    //roboo ai
    RobooAiScreen.routeName: (context) => RobooAiScreen(),

    //leaderboard
    LeaderboardScreen.routeName: (context) => LeaderboardScreen(),

    NotificationsScreen.routeName: (context) => const NotificationsScreen(),

    //games
    GamesScreen.routeName: (context) => GamesScreen(),

    //my school
    MySchoolScreen.routeName: (context) => MySchoolScreen(),
    HomeworkDetailsScreen.routeName: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return HomeworkDetailsScreen.fromRouteArgs(args);
    },

    //quizes
    QuizesScreen.routeName: (context) => QuizesScreen(),
    QuizResultScreen.routeName: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return QuizResultScreen.fromRouteArgs(args);
    },
    QuizScreen.routeName: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return QuizScreen.fromRouteArgs(args);
    },

    //profile
    MyCoursesScreen.routeName: (context) => MyCoursesScreen(),
    ProfileMenuScreen.routeName: (context) => ProfileMenuScreen(),
    EditProfileScreen.routeName: (context) => EditProfileScreen(),
    ChangePasswordScreen.routeName: (context) => ChangePasswordScreen(),

    SavedLessonsScreen.routeName: (context) => const SavedLessonsScreen(),

    //course details
    CourseDetailsScreen.routeName: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      return CourseDetailsScreen.fromRouteArgs(args);
    },
  };
}
