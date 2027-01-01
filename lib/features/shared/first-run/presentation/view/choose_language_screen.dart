import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/app_start/app_start.dart';
import '../../../../../core/locale/locale_cubit.dart';
import '../../../../../core/notification_services/notification.dart';
import '../../../../../core/utils/app_localizations.dart';
import '../../../../../core/utils/assets_data.dart';
import '../../../../../core/utils/colors.dart';
import '../../../../../core/widgets/custom_option_button.dart';
import '../../../../../core/widgets/dot_background.dart';
import '../../../../../core/widgets/primary_button.dart';
import '../../../../../core/widgets/robot_message_bubble.dart';
import '../../../on-boarding/presentation/view/on_boarding_screen.dart';
import '../../../on-boarding/presentation/view/widgets/hero_logo_widget.dart';
import 'intro_screen.dart';

/// The first screen of a first start: the student picks the app's language
/// before anything else is said to them. The choice applies at once, so the
/// screen itself switches language (and direction) as they tap.
class ChooseLanguageScreen extends StatefulWidget {
  static const String routeName = '/choose-language';

  const ChooseLanguageScreen({super.key});

  @override
  State<ChooseLanguageScreen> createState() => _ChooseLanguageScreenState();
}

class _ChooseLanguageScreenState extends State<ChooseLanguageScreen> {
  @override
  void initState() {
    super.initState();
    // Start on the phone's own language when the app supports it.
    final deviceCode = PlatformDispatcher.instance.locale.languageCode;
    final initial = deviceCode == 'ar' ? 'ar' : 'en';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cubit = context.read<LocaleCubit>();
      if (cubit.state.locale.languageCode != initial) {
        cubit.changeLanguage(initial);
      }
    });
  }

  Future<void> _continue() async {
    await AppStart.markLanguageChosen();
    if (!mounted) return;
    if (!AppStart.introSeen) {
      Navigator.pushReplacementNamed(context, IntroScreen.routeName);
      return;
    }
    Navigator.pushReplacementNamed(context, OnboardingScreen.routeName);
    // Held back by the splash on a first start (see SplashScreen).
    unawaited(askForNotificationPermission());
  }

  @override
  Widget build(BuildContext context) {
    final code = context.watch<LocaleCubit>().state.locale.languageCode;
    final cubit = context.read<LocaleCubit>();

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(child: DotBackground()),
            Column(
              children: [
                // Only the middle scrolls, on a short screen; "continue" stays
                // in sight at the bottom.
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            const SizedBox(height: 16),
                            const OnboardingLogo(),
                            // Shown in both languages: nothing is chosen yet.
                            const RobotMessageBubble(
                              message:
                                  'اختر لغة التطبيق\nChoose the app language',
                              robotImage: AssetsData.happyRoboo,
                              robotWidth: 112,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 30,
                              ),
                              child: Column(
                                children: [
                                  CustomOptionButton(
                                    image: AssetsData.arabic,
                                    text: 'العربية',
                                    isRadio: true,
                                    isSelected: code == 'ar',
                                    onTap: () => cubit.changeLanguage('ar'),
                                  ),
                                  const SizedBox(height: 16),
                                  CustomOptionButton(
                                    image: AssetsData.english,
                                    text: 'English',
                                    isRadio: true,
                                    isSelected: code == 'en',
                                    onTap: () => cubit.changeLanguage('en'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(30, 8, 30, 32),
                  child: PrimaryButton(
                    text: 'continue'.tr(context),
                    mainColor: AppColors.primaryTwoColors,
                    backgroundColor: AppColors.primaryColors,
                    enterButton: true,
                    onTap: _continue,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
