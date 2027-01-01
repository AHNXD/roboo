import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/core/utils/constats.dart';
import 'package:roboo/core/video/hls_quality.dart';
import 'package:roboo/core/widgets/app_video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../../helpers/localized_app.dart';

const _master = 'https://api.example.com/abc/playlist.m3u8?token=1';

/// Behaves like the plugin's controller without a platform behind it.
class _FakeController extends ValueNotifier<VideoPlayerValue>
    implements VideoPlayerController {
  _FakeController(this.url, {this.loadError})
    : super(const VideoPlayerValue(duration: Duration.zero));

  final Uri url;
  final Object? loadError;
  final seeks = <Duration>[];
  bool disposed = false;

  @override
  int get playerId => VideoPlayerController.kUninitializedPlayerId;

  @override
  Future<void> initialize() async {
    final error = loadError;
    if (error != null) throw error;
    value = value.copyWith(
      duration: const Duration(minutes: 10),
      size: const Size(642, 360),
      isInitialized: true,
    );
  }

  @override
  Future<void> play() async => value = value.copyWith(isPlaying: true);

  @override
  Future<void> pause() async => value = value.copyWith(isPlaying: false);

  @override
  Future<void> seekTo(Duration position) async {
    seeks.add(position);
    value = value.copyWith(position: position);
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async =>
      value = value.copyWith(playbackSpeed: speed);

  void at(Duration position) => value = value.copyWith(position: position);

  void breakDown() => value = const VideoPlayerValue.erroneous('Source error');

  @override
  Future<void> dispose() async {
    if (disposed) return;
    disposed = true;
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBackend extends VideoBackend {
  _FakeBackend(this._now);

  final DateTime Function() _now;

  /// Links that fail to load.
  bool Function(Uri url) isBroken = (_) => false;

  final opened = <_FakeController>[];
  _FakeController get last => opened.last;
  List<String> get openedUrls => [for (final c in opened) '${c.url}'];

  @override
  DateTime now() => _now();

  @override
  VideoPlayerController open(Uri url, {VideoFormat? formatHint}) {
    final controller = _FakeController(
      url,
      loadError: isBroken(url) ? PlatformException(code: 'VideoError') : null,
    );
    opened.add(controller);
    return controller;
  }

  @override
  Future<List<HlsVariant>> qualities(
    String masterUrl, {
    required Duration limit,
  }) async {
    if (isBroken(Uri.parse(masterUrl))) return const [];
    final token = Uri.parse(masterUrl).queryParameters['token'];
    return [
      for (final height in const [240, 360, 720])
        HlsVariant(
          uri: Uri.parse('https://cdn/$height?t=$token'),
          height: height,
        ),
    ];
  }
}

void main() {
  late _FakeBackend backend;
  late ValueNotifier<String> url;
  late int failures;
  late int completions;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
    failures = 0;
    completions = 0;
  });

  Future<void> pumpPlayer(
    WidgetTester tester, {
    String link = _master,
    bool Function(Uri url)? isBroken,
    bool isFromDevice = false,
    ValueNotifier<Duration>? position,
  }) async {
    backend = _FakeBackend(tester.binding.clock.now);
    if (isBroken != null) backend.isBroken = isBroken;
    url = ValueNotifier(link);
    addTearDown(url.dispose);
    // The player goes on a page of its own: `pumpLocalized` settles, and a
    // spinner never does.
    await pumpLocalized(
      tester,
      const SizedBox(),
      navigatorObservers: [videoRouteObserver],
    );
    final context = tester.element(find.byType(SizedBox).first);
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 203,
                child: ValueListenableBuilder(
                  valueListenable: url,
                  builder: (_, link, _) => AppVideoPlayer(
                    url: link,
                    backend: backend,
                    isFromDevice: isFromDevice,
                    position: position,
                    onFailed: () => failures++,
                    onCompleted: () => completions++,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// Unmounts, and lets the delayed screen release and plugin timers finish.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('starts at 360p by default and plays', (tester) async {
    await pumpPlayer(tester);
    expect(backend.openedUrls, ['https://cdn/360?t=1']);
    expect(backend.last.value.isPlaying, isTrue);
    expect(find.text('360p'), findsOneWidget);
    await close(tester);
  });

  testWidgets('starts at the quality chosen last time', (tester) async {
    await CacheHelper.setInt(key: 'preferredVideoHeight', value: 720);
    await pumpPlayer(tester);
    expect(backend.openedUrls, ['https://cdn/720?t=1']);
    await close(tester);
  });

  testWidgets('an MP4 plays as it is, without a quality menu', (tester) async {
    await pumpPlayer(tester, link: 'https://x.com/clip.mp4');
    expect(backend.openedUrls, ['https://x.com/clip.mp4']);
    expect(find.text('Quality'), findsNothing);
    expect(find.text('1x'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a quality that does not load falls back to the master', (
    tester,
  ) async {
    await pumpPlayer(tester, isBroken: (url) => url.host == 'cdn');
    expect(backend.openedUrls, ['https://cdn/360?t=1', _master]);
    expect(backend.last.value.isPlaying, isTrue);
    await close(tester);
  });

  testWidgets('changing quality keeps the position and speed, and is saved', (
    tester,
  ) async {
    await pumpPlayer(tester);
    final first = backend.last..at(const Duration(minutes: 3));
    await first.setPlaybackSpeed(1.5);
    await tester.pump();

    await tester.tap(find.text('360p'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('720p'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(backend.openedUrls.last, 'https://cdn/720?t=1');
    expect(backend.last.seeks, [const Duration(minutes: 3)]);
    expect(backend.last.value.playbackSpeed, 1.5);
    expect(backend.last.value.isPlaying, isTrue);
    expect(first.disposed, isTrue);
    expect(CacheHelper.getData(key: 'preferredVideoHeight'), 720);
    await close(tester);
  });

  testWidgets('the next player carries on where this one was', (tester) async {
    final position = ValueNotifier(Duration.zero);
    await pumpPlayer(tester, position: position);
    backend.last.at(const Duration(minutes: 4));
    await close(tester);

    // The saved copy of the same lesson.
    await pumpPlayer(
      tester,
      link: 'http://127.0.0.1:1/v.mp4',
      isFromDevice: true,
      position: position,
    );
    expect(backend.last.seeks, [const Duration(minutes: 4)]);

    backend.last.value = backend.last.value.copyWith(
      position: const Duration(minutes: 10),
      isCompleted: true,
    );
    expect(position.value, Duration.zero, reason: 'watched to the end');
    await close(tester);
  });

  testWidgets('a failure reconnects at the same place', (tester) async {
    await pumpPlayer(tester);
    backend.last.at(const Duration(minutes: 2));
    backend.last.breakDown();
    await tester.pump();
    expect(find.text('Retry'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(backend.opened, hasLength(2));
    expect(backend.last.seeks, [const Duration(minutes: 2)]);
    expect(backend.last.value.isPlaying, isTrue);
    expect(failures, 1);
    await close(tester);
  });

  testWidgets('plays by itself when only a reconnect could open it', (
    tester,
  ) async {
    await pumpPlayer(tester, isBroken: (_) => true);
    backend.isBroken = (_) => false;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(backend.last.value.isPlaying, isTrue);
    expect(backend.openedUrls.last, 'https://cdn/360?t=1');
    expect(find.text('360p'), findsOneWidget);
    await close(tester);
  });

  testWidgets('gives up after a minute, even if the stream keeps opening', (
    tester,
  ) async {
    await pumpPlayer(tester);
    for (var i = 0; i < 40 && find.text('Retry').evaluate().isEmpty; i++) {
      if (!backend.last.value.hasError) {
        backend.last
          ..at(const Duration(minutes: 1))
          ..breakDown();
      }
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
    }
    expect(find.text('Retry'), findsOneWidget);
    expect(failures, 1, reason: 'one report per outage');

    // Retry picks up where it stopped, and may ask for a fresh link again.
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(backend.last.seeks, [const Duration(minutes: 1)]);
    expect(backend.last.value.isPlaying, isTrue);
    await close(tester);
  });

  testWidgets('a saved lesson never blames the connection', (tester) async {
    await pumpPlayer(
      tester,
      link: 'http://127.0.0.1:5000/x.mp4',
      isBroken: (_) => true,
      isFromDevice: true,
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.textContaining('Slow connection'), findsNothing);
    }
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('Check your connection'), findsNothing);
    expect(failures, 1, reason: 'the page opens a new server for it');

    // Its new address is a renewed link.
    backend.isBroken = (_) => false;
    url.value = 'http://127.0.0.1:6000/y.mp4';
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(backend.openedUrls.last, 'http://127.0.0.1:6000/y.mp4');
    await close(tester);
  });

  testWidgets('a later, separate failure gets its own minute and report', (
    tester,
  ) async {
    await pumpPlayer(tester);
    backend.last.breakDown();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(minutes: 10));
    backend.last.breakDown();
    await tester.pump();
    expect(find.text('Retry'), findsNothing);
    expect(failures, 2);
    await tester.pump(const Duration(seconds: 3));
    await close(tester);
  });

  testWidgets('a renewed link does not disturb a video that is playing', (
    tester,
  ) async {
    await pumpPlayer(tester);
    final playing = backend.last..at(const Duration(minutes: 4));

    url.value = 'https://api.example.com/abc/playlist.m3u8?token=2';
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(backend.opened, hasLength(1));
    expect(playing.value.isPlaying, isTrue);

    // The next reconnect uses the new link.
    playing.breakDown();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(backend.openedUrls.last, 'https://cdn/360?t=2');
    expect(backend.last.seeks, [const Duration(minutes: 4)]);
    await close(tester);
  });

  testWidgets('an expired link carries on as soon as a new one arrives', (
    tester,
  ) async {
    await pumpPlayer(tester);
    backend.last.at(const Duration(minutes: 5));
    backend.isBroken = (link) => link.toString().endsWith('1');
    backend.last.breakDown();
    await tester.pump();
    expect(failures, 1);

    url.value = 'https://api.example.com/abc/playlist.m3u8?token=2';
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(backend.openedUrls.last, 'https://cdn/360?t=2');
    expect(backend.last.seeks, [const Duration(minutes: 5)]);
    expect(backend.last.value.isPlaying, isTrue);
    await close(tester);
  });

  testWidgets('pauses under another page and carries on after it', (
    tester,
  ) async {
    await pumpPlayer(tester);
    final navigator = Navigator.of(tester.element(find.byType(AppVideoPlayer)));
    expect(backend.last.value.isPlaying, isTrue);

    unawaited(
      navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(backend.last.value.isPlaying, isFalse);

    navigator.pop();
    await tester.pump(const Duration(seconds: 1));
    expect(backend.last.value.isPlaying, isTrue);
    await close(tester);
  });

  testWidgets('fullscreen keeps playing, turning to landscape and back', (
    tester,
  ) async {
    final orientations = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          orientations.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpPlayer(tester);
    await tester.tap(find.byIcon(Icons.fullscreen_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.fullscreen_exit_rounded), findsOneWidget);
    expect(backend.opened, hasLength(1));
    expect(backend.last.value.isPlaying, isTrue);

    await tester.tap(find.byIcon(Icons.fullscreen_exit_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);
    expect(backend.last.value.isPlaying, isTrue);
    expect(orientations, [
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
      <String>[],
    ]);
    await close(tester);
  });

  testWidgets('does not start playing while the app is in the background', (
    tester,
  ) async {
    await pumpPlayer(tester);
    backend.last.breakDown();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 100));
    expect(backend.opened, hasLength(2));
    expect(backend.last.value.isPlaying, isFalse);

    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(backend.last.value.isPlaying, isTrue);
    await close(tester);
  });

  testWidgets('double tap skips 10 seconds, dragging seeks once', (
    tester,
  ) async {
    await pumpPlayer(tester);
    final video = backend.last..at(const Duration(minutes: 1));
    await tester.pump();

    final area = tester.getRect(find.byType(AppVideoPlayer));
    final right = Offset(area.right - 20, area.center.dy - 40);
    await tester.tapAt(right);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(right);
    await tester.pump(const Duration(milliseconds: 60));
    expect(video.seeks, [const Duration(seconds: 70)]);

    video.seeks.clear();
    await tester.timedDrag(
      find.byType(Slider),
      const Offset(60, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pump();
    expect(video.seeks, hasLength(1));
    await close(tester);
  });

  testWidgets('reports the end once and offers to watch again', (tester) async {
    await pumpPlayer(tester);
    // Long enough for the controls to have hidden themselves.
    await tester.pump(const Duration(seconds: 5));
    expect(find.byType(Slider), findsNothing);
    backend.last.value = backend.last.value.copyWith(
      isCompleted: true,
      isPlaying: false,
    );
    await tester.pump();
    backend.last.at(const Duration(minutes: 10));
    await tester.pump();
    expect(completions, 1);
    expect(find.byIcon(Icons.replay_rounded), findsOneWidget);
    await close(tester);
  });
}
