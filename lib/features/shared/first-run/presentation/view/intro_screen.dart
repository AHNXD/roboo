import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/app_start/app_start.dart';
import '../../../../../core/notification_services/notification.dart';
import '../../../../../core/utils/app_localizations.dart';
import '../../../../../core/utils/assets_data.dart';
import '../../../../../core/utils/colors.dart';
import '../../../../../core/widgets/dot_background.dart';
import '../../../../../core/widgets/primary_button.dart';
import '../../../on-boarding/presentation/view/on_boarding_screen.dart';

/// A few pages about the app, shown once on the first start, after the
/// language is chosen and before "create an account / sign in".
class IntroScreen extends StatefulWidget {
  static const String routeName = '/intro';

  const IntroScreen({super.key});

  /// Main icon, two smaller ones around it, title key, text key. The icons are
  /// the ones the app already uses for these sections; the texts live in
  /// `assets/lang/*.json`.
  static const List<IntroPageData> pages = [
    IntroPageData(
      AssetsData.robotic,
      (AssetsData.ai, AssetsData.programming),
      'intro_1_title',
      'intro_1_body',
    ),
    IntroPageData(
      AssetsData.courses,
      (AssetsData.quizes, AssetsData.leaderBoard),
      'intro_2_title',
      'intro_2_body',
    ),
    IntroPageData(
      AssetsData.store,
      (AssetsData.cart, AssetsData.fav),
      'intro_3_title',
      'intro_3_body',
    ),
    IntroPageData(
      AssetsData.school,
      (AssetsData.friends, AssetsData.events),
      'intro_4_title',
      'intro_4_body',
    ),
  ];

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == IntroScreen.pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await AppStart.markIntroSeen();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, OnboardingScreen.routeName);
    // Held back by the splash on a first start (see SplashScreen).
    unawaited(askForNotificationPermission());
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(child: DotBackground()),
            Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(top: 8, end: 12),
                    // Kept in place on the last page so the layout does not
                    // jump; it does the same as the main button there.
                    child: TextButton(
                      onPressed: _finish,
                      child: Text(
                        'skip'.tr(context),
                        style: GoogleFonts.cairo(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryTwoColors,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: IntroScreen.pages.length,
                    onPageChanged: (page) => setState(() => _page = page),
                    itemBuilder: (context, index) =>
                        _IntroPage(IntroScreen.pages[index]),
                  ),
                ),
                _Dots(count: IntroScreen.pages.length, current: _page),
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: PrimaryButton(
                    text: (_isLast ? 'intro_start' : 'next').tr(context),
                    mainColor: AppColors.primaryTwoColors,
                    backgroundColor: AppColors.primaryColors,
                    enterButton: true,
                    onTap: _next,
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class IntroPageData {
  final String icon;
  final (String, String) sideIcons;
  final String titleKey;
  final String bodyKey;

  const IntroPageData(this.icon, this.sideIcons, this.titleKey, this.bodyKey);
}

class _IntroPage extends StatelessWidget {
  final IntroPageData data;

  const _IntroPage(this.data);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _IntroArt(
                size: (constraints.maxHeight * 0.4).clamp(180.0, 280.0),
                icon: data.icon,
                sideIcons: data.sideIcons,
              ),
              const SizedBox(height: 40),
              Text(
                data.titleKey.tr(context),
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryTwoColors,
                ),
              ),
              const SizedBox(height: 12),
              // Two lines' room even for a one-line text, so the picture and
              // title stay in the same place from page to page.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 16 * 1.6 * 2),
                child: Text(
                  data.bodyKey.tr(context),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    height: 1.6,
                    color: AppColors.lightTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The section's icon on two soft teal rings, with two related icons in small
/// white badges at the top end and bottom start.
class _IntroArt extends StatelessWidget {
  final double size;
  final String icon;
  final (String, String) sideIcons;

  const _IntroArt({
    required this.size,
    required this.icon,
    required this.sideIcons,
  });

  @override
  Widget build(BuildContext context) {
    final badge = size * 0.27;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _ring(size, 0.10),
          _ring(size * 0.74, 0.16),
          Image.asset(icon, width: size * 0.42, height: size * 0.42),
          PositionedDirectional(
            top: size * 0.04,
            end: size * 0.02,
            child: _Badge(image: sideIcons.$1, size: badge),
          ),
          PositionedDirectional(
            bottom: size * 0.04,
            start: size * 0.02,
            child: _Badge(image: sideIcons.$2, size: badge),
          ),
        ],
      ),
    );
  }

  static Widget _ring(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.primaryColors.withValues(alpha: alpha),
    ),
  );
}

class _Badge extends StatelessWidget {
  final String image;
  final double size;

  const _Badge({required this.image, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.2),
      decoration: BoxDecoration(
        color: AppColors.backgroundColor,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryTwoColors.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Image.asset(image),
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int current;

  const _Dots({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            height: 8,
            width: i == current ? 24 : 8,
            decoration: BoxDecoration(
              color: i == current
                  ? AppColors.primaryColors
                  : AppColors.primaryColors.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}
