import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:roboo/core/Api_services/urls.dart';
import 'package:roboo/core/navigation/main_nav_cubit.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/main_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_http.dart';
import '../../helpers/localized_app.dart';

const _empty = FakeReply(200, {'success': true, 'data': <Object>[]});

// These endpoints wrap their list in a named key.
const _emptyNamed = FakeReply(200, {
  'success': true,
  'data': {'courses': <Object>[], 'notifications': <Object>[]},
});

void main() {
  late FakeHttpAdapter adapter;

  Iterable<String> paths() => adapter.requests.map((r) => r.path);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> start(WidgetTester tester) async {
    // Wide, because the test font is much wider than the app's.
    tester.view.physicalSize = const Size(3000, 4000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
    await getit.reset();
    setupLocatorServices();
    adapter = FakeHttpAdapter({
      Urls.topics: const FakeReply(200, {
        'success': true,
        'data': [
          {'id': 7, 'name': 'Robotics', 'slug': 'robotics'},
        ],
      }),
      for (final path in [
        Urls.coursesFeatured,
        Urls.myCourses,
        Urls.galleries,
        Urls.categories,
        Urls.products,
        Urls.cart,
      ])
        path: _empty,
      for (final path in [
        Urls.courses,
        '${Urls.courses}?topic_id=7',
        Urls.notifications,
      ])
        path: _emptyNamed,
    });
    getit<Dio>().httpClientAdapter = adapter;
    await pumpLocalized(tester, const MainScreen());
    await settle(tester);
  }

  tearDown(() async => getit.reset());

  testWidgets('opening the app only loads the home tab, each thing once', (
    tester,
  ) async {
    await start(tester);

    expect(paths().toSet(), {
      Urls.coursesFeatured,
      Urls.myCourses,
      Urls.topics,
      Urls.cart,
      Urls.notifications,
    });
    expect(paths(), hasLength(5), reason: '${paths()}');
  });

  testWidgets('a tab loads when first opened and not again on return', (
    tester,
  ) async {
    await start(tester);
    final nav = getit<MainNavCubit>();
    adapter.requests.clear();

    nav.goTo(MainTab.news);
    await settle(tester);
    expect(paths(), [Urls.galleries]);

    nav.goTo(MainTab.home);
    await settle(tester);
    nav.goTo(MainTab.news);
    await settle(tester);
    expect(paths(), [Urls.galleries]);
  });

  testWidgets('a home topic opens courses already filtered, in one request', (
    tester,
  ) async {
    await start(tester);
    adapter.requests.clear();

    getit<MainNavCubit>().openTopic('robotics');
    await settle(tester);

    expect(paths(), ['${Urls.courses}?topic_id=7']);
    expect(getit<MainNavCubit>().state.pendingTopicSlug, isNull);
  });

  testWidgets('back closes an open drawer instead of offering to exit', (
    tester,
  ) async {
    await start(tester);
    tester.firstState<ScaffoldState>(find.byType(Scaffold).at(2)).openDrawer();
    await settle(tester);
    expect(find.byType(Drawer), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
