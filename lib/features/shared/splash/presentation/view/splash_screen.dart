import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lottie/lottie.dart';
import 'package:roboo/core/app_gate/app_gate.dart';
import 'package:roboo/core/app_start/app_start.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/notification_services/notification.dart';
import 'package:roboo/core/utils/assets_data.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/main_screen.dart';
import 'package:roboo/features/auth/data/models/login_response_model.dart';
import 'package:roboo/features/auth/presentation/view-model/token_cubit/token_cubit.dart';

import '../../../../../core/utils/colors.dart';
import '../../../../app/profile/presentation/view/complete_profile_screen.dart';
import '../../../first-run/presentation/view/choose_language_screen.dart';
import '../../../first-run/presentation/view/intro_screen.dart';
import '../../../on-boarding/presentation/view/on_boarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  static const String routeName = "/splash";

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late TokenCubit _tokenCubit;
  bool _animationDone = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(vsync: this);
    _tokenCubit = TokenCubit(getit.get(), getit.get());
    unawaited(_start());

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        // Holds the finished logo on screen for a moment, on purpose.
        Future.delayed(const Duration(seconds: 1), () {
          _animationDone = true;
          _openNextScreen(_tokenCubit.state);
        });
      }
    });
  }

  Future<void> _start() async {
    if (await AppStart.wasRestored()) {
      if (!mounted) return;
      // Android killed the app in the background and the user came back to
      // it: they did not start the app, so the logo animation is not played
      // again. A signed-in user goes straight back in with the saved session;
      // a token that has expired meanwhile is caught by the first request
      // (AuthInterceptor sends them to sign in).
      if (getit.get<SessionStore>().hasSession) {
        _openSignedIn(AppStart.cachedUser());
        return;
      }
      _animationDone = true;
    }
    // Checked while the animation plays, so a slow connection does not add its
    // whole wait on top of it.
    unawaited(_tokenCubit.cheackToken());
  }

  void _openSignedIn(LoginUserModel? user) {
    // Someone already using the app has nothing to learn from the first-start
    // pages, even after signing out later.
    unawaited(AppStart.markLanguageChosen());
    unawaited(AppStart.markIntroSeen());

    if (user != null && !user.profileComplete) {
      Navigator.pushReplacementNamed(
        context,
        CompleteProfileScreen.routeName,
        arguments: CompleteProfileArgs(
          missingFields: user.missingFields,
          afterSignIn: true,
        ),
      );
    } else {
      Navigator.pushReplacementNamed(context, MainScreen.routeName);
    }
  }

  /// First start: language, then the introduction, then "create an account /
  /// sign in". Each is shown once.
  String get _signedOutRoute => switch (AppStart.nextStep) {
    FirstRunStep.chooseLanguage => ChooseLanguageScreen.routeName,
    FirstRunStep.intro => IntroScreen.routeName,
    FirstRunStep.done => OnboardingScreen.routeName,
  };

  /// Leaves once both the animation and the session check are finished.
  void _openNextScreen(TokenState state) {
    if (!mounted || !_animationDone) return;
    // The maintenance page (or another app-wide screen) took over meanwhile.
    if (getit.get<AppGate>().isBlocked ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }

    if (state is IsVaildToken) {
      _openSignedIn(state.user);
    } else if (state is IsNotVaildToken || state is TokenErrorState) {
      // On a first start the introduction pages ask once they are done, so
      // the system prompt does not cover the language choice.
      final firstRun = AppStart.nextStep != FirstRunStep.done;
      Navigator.pushReplacementNamed(context, _signedOutRoute);
      if (firstRun) return;
    } else {
      return;
    }

    unawaited(askForNotificationPermission());
  }

  @override
  void dispose() {
    _controller.dispose();
    _tokenCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _tokenCubit,
      child: BlocListener<TokenCubit, TokenState>(
        listener: (context, state) => _openNextScreen(state),
        child: Scaffold(
          backgroundColor: AppColors.primaryColors,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40.0),
              child: Lottie.asset(
                AssetsData.loadingAnimation,
                controller: _controller,
                onLoaded: (composition) {
                  _controller
                    ..duration = composition.duration
                    ..forward();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
