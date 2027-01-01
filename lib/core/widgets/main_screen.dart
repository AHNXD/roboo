import 'dart:async';

import 'package:flutter/material.dart';
import 'exit_app_dialog.dart';
import '../notification_services/notification_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roboo/core/navigation/main_nav_cubit.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/utils/assets_data.dart';
import 'package:roboo/core/widgets/ai_button.dart';
import 'package:roboo/features/app/courses/presentation/view/courses_screen.dart';
import 'package:roboo/features/app/home/presentation/view/home_screen.dart';
import 'package:roboo/features/app/news/presentation/view/news_screen.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view/roboo_ai_screen.dart';

import '../../features/app/saved-lessons/presentation/view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
import '../../features/app/store/presentation/view/store_screen.dart';
import '../utils/app_localizations.dart';
import '../utils/colors.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  static const String routeName = "/main";

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  static const List<double> _grayscaleMatrix = <double>[
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  final MainNavCubit _navCubit = getit.get<MainNavCubit>();

  int get _selectedIndex => _navCubit.tab.index;

  final List<Widget> _screens = [
    const HomeScreen(),
    const CoursesScreen(),
    const NewsScreen(),
    const StoreScreen(),
  ];

  /// A tab is built, and sends its requests, the first time it is opened; after
  /// that the IndexedStack keeps it alive.
  final Set<int> _openedTabs = {};

  void _onItemTapped(int index) => _navCubit.goToIndex(index);

  @override
  void initState() {
    super.initState();
    // A push that launched the app opens now that the app is on screen.
    NotificationRouter.instance.attachMain();
    // Carries on with downloads the last run did not finish.
    unawaited(getit.get<SavedLessonsCubit>().load());
  }

  @override
  void dispose() {
    NotificationRouter.instance.detachMain();
    super.dispose();
  }

  Future<void> _handleBackPressed() async {
    // An open drawer is an entry inside this route; back closes it first.
    if (ModalRoute.of(context)?.willHandlePopInternally ?? false) {
      Navigator.pop(context);
      return;
    }

    if (_selectedIndex != 0) {
      _navCubit.goTo(MainTab.home);
      return;
    }

    final shouldExit = await showExitAppDialog(context);

    if (shouldExit && mounted) {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _navCubit,
      child: BlocBuilder<MainNavCubit, MainNavState>(
        builder: (context, state) => _buildScaffold(context, state.tab),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context, MainTab tab) {
    _openedTabs.add(tab.index);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBackPressed();
      },
      child: Scaffold(
        body: IndexedStack(
          index: tab.index,
          children: [
            for (final (index, screen) in _screens.indexed)
              _openedTabs.contains(index) ? screen : const SizedBox.shrink(),
          ],
        ),
        floatingActionButton: DiamondFab(
          onPressed: () {
            Navigator.pushNamed(context, RobooAiScreen.routeName);
          },
        ),
        bottomNavigationBar: BottomNavigationBar(
          items: <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              icon: ColorFiltered(
                colorFilter: const ColorFilter.matrix(_grayscaleMatrix),
                child: Image.asset(AssetsData.home, height: 24),
              ),
              activeIcon: Container(
                padding: const EdgeInsets.all(6),

                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryColors.withValues(alpha: 0.5),
                  border: Border.all(color: AppColors.secColors, width: 1.5),
                ),
                child: Image.asset(AssetsData.home, height: 24),
              ),
              label: 'home'.tr(context),
            ),
            BottomNavigationBarItem(
              icon: ColorFiltered(
                colorFilter: const ColorFilter.matrix(_grayscaleMatrix),
                child: Image.asset(AssetsData.courses, height: 24),
              ),
              activeIcon: Container(
                padding: const EdgeInsets.all(6),

                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryColors.withValues(alpha: 0.5),
                  border: Border.all(color: AppColors.secColors, width: 1.5),
                ),

                child: Image.asset(AssetsData.courses, height: 24),
              ),
              label: 'courses'.tr(context),
            ),
            BottomNavigationBarItem(
              icon: ColorFiltered(
                colorFilter: const ColorFilter.matrix(_grayscaleMatrix),
                child: Image.asset(AssetsData.latestNews, height: 24),
              ),
              activeIcon: Container(
                padding: const EdgeInsets.all(6),

                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryColors.withValues(alpha: 0.5),
                  border: Border.all(color: AppColors.secColors, width: 1.5),
                ),

                child: Image.asset(AssetsData.latestNews, height: 24),
              ),
              label: 'latest_news'.tr(context),
            ),
            BottomNavigationBarItem(
              icon: ColorFiltered(
                colorFilter: const ColorFilter.matrix(_grayscaleMatrix),
                child: Image.asset(AssetsData.store, height: 24),
              ),
              activeIcon: Container(
                padding: const EdgeInsets.all(6),

                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryColors.withValues(alpha: 0.5),
                  border: Border.all(color: AppColors.secColors, width: 1.5),
                ),
                child: Image.asset(AssetsData.store, height: 24),
              ),
              label: 'store'.tr(context),
            ),
          ],
          currentIndex: tab.index,
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppColors.primaryColors,
          unselectedItemColor: AppColors.baseShimmerColor,
          showUnselectedLabels: true,
          onTap: _onItemTapped,
          elevation: 10,
        ),
      ),
    );
  }
}
