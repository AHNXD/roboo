import 'core/utils/app_settings_holder.dart';
import 'dart:async';
import 'dart:developer';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/device/device_identity.dart';
import 'core/locale/locale_cubit.dart';
import 'core/session/session_store.dart';
import 'core/notification_services/notification.dart';
import 'firebase_options.dart';
import 'core/utils/app_localizations.dart';
import 'core/utils/cache_helper.dart';
import 'core/utils/colors.dart';
import 'core/utils/constats.dart';
import 'core/utils/functions.dart';
import 'core/utils/image_cache.dart';
import 'core/utils/routs.dart';
import 'core/utils/services_locater.dart';
import 'core/utils/styles.dart';
import 'core/widgets/exit_app_dialog.dart';
import 'features/shared/splash/presentation/view/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setUpImageCache();
  await CacheHelper.init();
  setupLocatorServices();
  await getit<SessionStore>().load();
  // Every request carries this id, so it is read before the first one.
  await getit<DeviceIdentity>().load();
  LicenseRegistry.addLicense(_fontLicenses);
  unawaited(enableScreenshot());
  // Contact details and the maintenance switch. Not awaited: a maintenance
  // answer opens its page through AppGate whenever it lands.
  unawaited(getit<AppSettingsHolder>().load());
  await _initFirebase();
  runApp(const Roboo());
}

/// The bundled fonts' OFL requires their licence to ship with them.
Stream<LicenseEntry> _fontLicenses() async* {
  for (final font in const ['Cairo', 'Orbitron']) {
    final text = await rootBundle.loadString(
      'assets/google_fonts/$font-OFL.txt',
    );
    yield LicenseEntryWithLineBreaks([font], text);
  }
}

/// Notifications must never stop the app from starting: a missing or broken
/// Firebase config degrades to "no push", not a black screen.
Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Must be registered before the first frame so a notification that wakes
    // the app from terminated state is handled.
    FirebaseMessaging.onBackgroundMessage(handleBackgroundMessage);

    // Token fetch and the server sync are not worth blocking the first frame on.
    unawaited(getit<FirebaseApi>().initNotifications());
  } catch (error) {
    log('Firebase initialisation failed; push notifications are off: $error');
  }
}

class Roboo extends StatelessWidget {
  const Roboo({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => LocaleCubit()..getSaveLanguage()),
      ],
      child: BlocBuilder<LocaleCubit, ChangeLocaleState>(
        builder: (context, state) {
          return MaterialApp(
            navigatorKey: navigatorKey,
            navigatorObservers: [videoRouteObserver],
            locale: state.locale,
            supportedLocales: const [Locale("en"), Locale("ar")],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            localeResolutionCallback: (deviceLocal, supportedLocales) {
              for (var locale in supportedLocales) {
                if (deviceLocal != null &&
                    deviceLocal.languageCode == locale.languageCode) {
                  return deviceLocal;
                }
              }
              return supportedLocales.first;
            },
            title: 'Roboo',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              appBarTheme: AppBarTheme(
                backgroundColor: AppColors.backgroundColor,
                scrolledUnderElevation: 0,
                centerTitle: true,
                elevation: 0,
                titleTextStyle: Styles.textStyle18.copyWith(
                  color: AppColors.backgroundColor,
                ),
              ),
              textTheme: GoogleFonts.cairoTextTheme(),
              scaffoldBackgroundColor: AppColors.backgroundColor,
              colorScheme: ColorScheme.fromSeed(
                seedColor: AppColors.primaryColors,
              ),
              useMaterial3: true,
            ),
            initialRoute: SplashScreen.routeName,
            routes: Routes.routes,
            builder: (context, child) {
              return PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, result) async {
                  if (didPop) return;

                  final navigator = navigatorKey.currentState;
                  if (navigator != null && navigator.canPop()) {
                    navigator.pop();
                    return;
                  }

                  final shouldExit = await showExitAppDialog(context);
                  if (shouldExit && context.mounted) {
                    await SystemNavigator.pop();
                  }
                },
                // The default for pages without an app bar. Without it they kept
                // the white icons of a dark page (video, image viewer) that was
                // open before, white on white.
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: const SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: Brightness.dark,
                    statusBarBrightness: Brightness.light,
                  ),
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
