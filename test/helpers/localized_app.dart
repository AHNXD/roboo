import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/app_localizations.dart';

/// Pumps [home] inside a MaterialApp with the app's real translations.
Future<void> pumpLocalized(
  WidgetTester tester,
  Widget home, {
  Locale locale = const Locale('en'),
  List<NavigatorObserver> navigatorObservers = const [],
  Map<String, WidgetBuilder> routes = const {},
}) async {
  // rootBundle caches each loadString future; one created under a previous
  // test's fake clock never completes under this one.
  rootBundle.clear();
  await tester.pumpWidget(
    MaterialApp(
      navigatorObservers: navigatorObservers,
      routes: routes,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: home),
    ),
  );

  // Translations are read from the asset bundle with real async I/O, which the
  // fake test clock does not advance: give it real time until [home] is built.
  for (var i = 0; i < 200 && find.byWidget(home).evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(find.byWidget(home), findsOneWidget, reason: 'translations loaded');
  await tester.pumpAndSettle();
}
