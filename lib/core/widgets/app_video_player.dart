import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';

import '../utils/app_localizations.dart';
import '../utils/cache_helper.dart';
import '../utils/colors.dart';
import '../utils/constats.dart';
import '../video/hls_quality.dart';
import '../video/screen_awake.dart';
import 'cached_image.dart';

part 'app_video_player_controls.dart';

/// What the player needs from outside, so tests can replace it.
class VideoBackend {
  const VideoBackend();

  VideoPlayerController open(Uri url, {VideoFormat? formatHint}) =>
      VideoPlayerController.networkUrl(url, formatHint: formatHint);

  Future<List<HlsVariant>> qualities(
    String masterUrl, {
    required Duration limit,
  }) => readHlsQualities(masterUrl, limit: limit);

  DateTime now() => DateTime.now();
}

/// The app's one video player, on the official `video_player` plugin with its
/// own controls. Plays an HLS stream (with a quality menu) or a plain MP4.
///
/// How it behaves, and why, is in `docs/video-player.md`. In short:
/// - Each quality is opened as its own stream with a new controller. A decoder
///   that changes resolution while running draws stripes on some phones, so
///   there is no "Auto".
/// - A failure reconnects at the same position for a minute before the error
///   view appears.
///
/// A changed [url] means a **renewed link to the same video** and keeps the
/// position. Give a different video a different key.
class AppVideoPlayer extends StatefulWidget {
  final String url;

  /// Shown until the first picture is ready.
  final String? thumbnailUrl;

  final bool autoPlay;

  /// True for a lesson saved on the phone: nothing to say about the connection
  /// and no point in a minute of reconnecting.
  final bool isFromDevice;

  /// Where to start, kept up to date while playing. Hand the same one to the
  /// next player to carry on there, e.g. from the stream to the saved copy.
  final ValueNotifier<Duration>? position;

  /// Fired once, the first time playback reaches the end.
  final VoidCallback? onCompleted;

  /// Fired when the stream fails, once per outage. Links are signed for two
  /// hours, so the owner can fetch a fresh one and hand it down as [url].
  final VoidCallback? onFailed;

  @visibleForTesting
  final VideoBackend backend;

  const AppVideoPlayer({
    super.key,
    required this.url,
    this.thumbnailUrl,
    this.autoPlay = true,
    this.isFromDevice = false,
    this.position,
    this.onCompleted,
    this.onFailed,
    this.backend = const VideoBackend(),
  });

  @override
  State<AppVideoPlayer> createState() => _AppVideoPlayerState();
}

/// One notifier feeds the inline and the fullscreen view, so both always show
/// the same controller.
@immutable
class _Snapshot {
  final VideoPlayerController? controller;
  final List<HlsVariant> qualities;

  /// Null while the master playlist plays and the platform picks the quality.
  final HlsVariant? quality;
  final bool switching;
  final bool reconnecting;
  final bool failed;

  const _Snapshot({
    this.controller,
    this.qualities = const [],
    this.quality,
    this.switching = false,
    this.reconnecting = false,
    this.failed = false,
  });

  static const _keep = Object();

  _Snapshot copyWith({
    Object? controller = _keep,
    List<HlsVariant>? qualities,
    Object? quality = _keep,
    bool? switching,
    bool? reconnecting,
    bool? failed,
  }) => _Snapshot(
    controller: identical(controller, _keep)
        ? this.controller
        : controller as VideoPlayerController?,
    qualities: qualities ?? this.qualities,
    quality: identical(quality, _keep) ? this.quality : quality as HlsVariant?,
    switching: switching ?? this.switching,
    reconnecting: reconnecting ?? this.reconnecting,
    failed: failed ?? this.failed,
  );
}

class _AppVideoPlayerState extends State<AppVideoPlayer>
    with WidgetsBindingObserver, RouteAware {
  static const _qualityKey = 'preferredVideoHeight';

  /// Starts fast and stays cheap on mobile data; the student's own choice is
  /// remembered from then on.
  static const _defaultHeight = 360;

  static const _loadTimeout = Duration(seconds: 45);
  static const _slowAfter = Duration(seconds: 8);
  static const _retryAfter = Duration(seconds: 3);

  /// A stream that lasted this long after opening counts as recovered. Without
  /// it, one that opens and dies at once would reconnect for ever.
  static const _stableAfter = Duration(seconds: 15);

  final _snap = ValueNotifier(const _Snapshot());
  final _waiting = ValueNotifier(true);
  final _slow = ValueNotifier(false);
  final _ended = ValueNotifier(false);

  Timer? _slowTimer;
  Timer? _retryTimer;
  Timer? _sleepTimer;

  DateTime? _troubleSince;
  DateTime? _openedAt;
  bool _failureReported = false;
  bool _completionReported = false;

  /// What the student asked for. `isPlaying` is not that: Android reports
  /// false while buffering, and the app itself pauses when it is hidden.
  bool _wantsPlay = false;
  bool _inBackground = false;
  bool _covered = false;

  Duration _resumeAt = Duration.zero;
  double _speed = 1;

  /// Bumped by every start, reconnect and quality change. An async step that
  /// finds it changed drops what it made, so a slow load never replaces a
  /// newer one.
  int _generation = 0;
  bool _disposed = false;

  PageRoute<dynamic>? _pageRoute;
  Route<void>? _fullscreenRoute;

  Duration get _recoverFor => Duration(seconds: widget.isFromDevice ? 9 : 60);

  bool get _isHls => isHlsUrl(widget.url);
  VideoPlayerController? get _controller => _snap.value.controller;
  bool get _mayPlay => !_inBackground && !_covered;
  bool _isCurrent(int generation) => !_disposed && generation == _generation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start(play: widget.autoPlay, at: widget.position?.value ?? Duration.zero);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute && !identical(route, _pageRoute)) {
      videoRouteObserver.unsubscribe(this);
      videoRouteObserver.subscribe(this, route);
      _pageRoute = route;
    }
  }

  @override
  void didUpdateWidget(covariant AppVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url == widget.url) return;
    // After the frame: the fullscreen view is in another route and cannot be
    // rebuilt from inside this one's build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) _onLinkRenewed();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inBackground =
        state != AppLifecycleState.resumed &&
        state != AppLifecycleState.inactive;
    _applyIntent();
  }

  /// Another page opened above this one, e.g. the lesson's quiz.
  @override
  void didPushNext() {
    if (_fullscreenRoute != null) return;
    _covered = true;
    _applyIntent();
  }

  @override
  void didPopNext() {
    _covered = false;
    _applyIntent();
  }

  void _applyIntent() {
    if (!_wantsPlay) return;
    if (_mayPlay) {
      _controller?.play();
    } else {
      _controller?.pause();
    }
  }

  void _play() {
    _wantsPlay = true;
    _applyIntent();
  }

  void _pause() {
    _wantsPlay = false;
    _controller?.pause();
  }

  Future<void> _start({
    required bool play,
    Duration at = Duration.zero,
    double speed = 1,
  }) async {
    final generation = ++_generation;
    _retryTimer?.cancel();
    _wantsPlay = play;
    _resumeAt = at;
    _speed = speed;
    _replace(null);
    _snap.value = _snap.value.copyWith(
      qualities: const [],
      quality: null,
      failed: false,
      switching: false,
      reconnecting: false,
    );
    _setWaiting(true);

    await _loadQualities(generation);
    if (!_isCurrent(generation)) return;
    // Too slow for now: play the master, and offer the menu when it arrives.
    if (_snap.value.qualities.isEmpty) unawaited(_refreshQualities());
    final quality = _snap.value.quality;

    try {
      VideoPlayerController controller;
      try {
        controller = await _create(
          quality?.uri.toString() ?? widget.url,
          at: at,
          speed: speed,
        );
      } catch (error) {
        if (quality == null || !_isCurrent(generation)) rethrow;
        _troubleSince ??= widget.backend.now();
        log('Quality ${quality.height}p failed: ${_withoutLinks(error)}');
        controller = await _create(widget.url, at: at, speed: speed);
        if (_isCurrent(generation)) {
          _snap.value = _snap.value.copyWith(quality: null);
        }
      }
      _show(controller, generation);
    } catch (error) {
      if (_isCurrent(generation)) _onError(error);
    }
  }

  /// Reads the menu and picks the student's quality, unless it is known.
  Future<void> _loadQualities(int generation) async {
    if (!_isHls || _snap.value.qualities.isNotEmpty) return;
    final options = await widget.backend.qualities(
      widget.url,
      limit: const Duration(seconds: 8),
    );
    if (!_isCurrent(generation)) return;
    _snap.value = _snap.value.copyWith(
      qualities: options,
      quality: pickQuality(options, _preferredHeight),
    );
  }

  static int get _preferredHeight {
    final saved = CacheHelper.getData(key: _qualityKey);
    return saved is int && saved > 0 ? saved : _defaultHeight;
  }

  /// Links are signed: whoever reads one from a log can play the video.
  static String _withoutLinks(Object? error) =>
      '$error'.replaceAll(RegExp(r'[a-zA-Z][a-zA-Z0-9+.-]*://\S+'), '<url>');

  /// Reads the menu again and points the current quality at its new link.
  /// Returns false when it could not be read.
  Future<bool> _refreshQualities() async {
    if (!_isHls) return false;
    final url = widget.url;
    final options = await widget.backend.qualities(
      url,
      limit: const Duration(seconds: 20),
    );
    if (_disposed || url != widget.url || options.isEmpty) return false;

    final height = _snap.value.quality?.height;
    _snap.value = _snap.value.copyWith(
      qualities: options,
      quality: height == null ? null : pickQuality(options, height),
    );
    return true;
  }

  Future<void> _onLinkRenewed() async {
    if (_controller == null || _snap.value.failed) {
      await _start(play: _wantsPlay, at: _resumeAt, speed: _speed);
      return;
    }

    // Playing (or reconnecting over the last picture): nothing restarts, only
    // the links behind the next reconnect or quality change are replaced.
    final renewed = await _refreshQualities();
    if (_disposed || !_snap.value.reconnecting) return;
    if (!renewed) _snap.value = _snap.value.copyWith(quality: null);
    _retryTimer?.cancel();
    await _reconnect();
  }

  /// The outage as a whole is limited, not only each attempt.
  Duration get _attemptTimeout {
    final since = _troubleSince;
    if (since == null) return _loadTimeout;
    final left = _recoverFor - widget.backend.now().difference(since);
    const least = Duration(seconds: 10);
    if (left < least) return least;
    return left < _loadTimeout ? left : _loadTimeout;
  }

  Future<VideoPlayerController> _create(
    String url, {
    required Duration at,
    required double speed,
  }) async {
    final controller = widget.backend.open(
      Uri.parse(url),
      formatHint: _isHls ? VideoFormat.hls : null,
    );
    try {
      await controller.initialize().timeout(_attemptTimeout);
      if (at > Duration.zero) {
        await controller.seekTo(at);
        await _settled(controller);
      }
      if (speed != 1) await controller.setPlaybackSpeed(speed);
      return controller;
    } catch (_) {
      unawaited(controller.dispose());
      rethrow;
    }
  }

  /// ExoPlayer returns from `seekTo` before it has the picture; without this
  /// wait the opening frame of the video flashes.
  Future<void> _settled(VideoPlayerController controller) async {
    if (!Platform.isAndroid || !controller.value.isBuffering) return;
    final done = Completer<void>();
    void check() {
      if (!controller.value.isBuffering && !done.isCompleted) done.complete();
    }

    controller.addListener(check);
    try {
      await done.future.timeout(_attemptTimeout);
    } finally {
      controller.removeListener(check);
    }
  }

  void _show(VideoPlayerController controller, int generation) {
    if (!_isCurrent(generation)) {
      unawaited(controller.dispose());
      return;
    }
    _openedAt = widget.backend.now();
    _retryTimer?.cancel();
    _snap.value = _snap.value.copyWith(
      switching: false,
      reconnecting: false,
      failed: false,
    );
    _replace(controller);
    _applyIntent();
  }

  /// The old controller is disposed after the frame that stops showing it.
  void _replace(VideoPlayerController? controller) {
    final old = _controller;
    if (identical(old, controller)) return;
    old?.removeListener(_onValue);
    controller?.addListener(_onValue);
    _snap.value = _snap.value.copyWith(controller: controller);
    if (old != null) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => old.dispose())
        ..scheduleFrame();
    }
    _onValue();
  }

  void _onValue() {
    if (_disposed) return;
    final value = _controller?.value;
    if (value == null) {
      _keepAwake(false);
      return;
    }
    if (value.hasError) {
      _onError(value.errorDescription);
      return;
    }
    if (value.isInitialized) {
      _resumeAt = value.position;
      _speed = value.playbackSpeed;
      // A finished video starts again from the beginning.
      widget.position?.value = value.isCompleted
          ? Duration.zero
          : value.position;
    }
    _ended.value = value.isCompleted;
    if (value.isCompleted) {
      _wantsPlay = false;
      if (!_completionReported) {
        _completionReported = true;
        widget.onCompleted?.call();
      }
    }
    _keepAwake(
      value.isPlaying || (value.isBuffering && _wantsPlay && _mayPlay),
    );
    _setWaiting(
      !value.isInitialized || value.isBuffering || _snap.value.switching,
    );
  }

  /// Retries every 3 seconds, for a minute counted from the first error.
  void _onError(Object? error) {
    if (_disposed || _snap.value.failed) return;

    final now = widget.backend.now();
    final openedAt = _openedAt;
    if (openedAt != null) {
      if (now.difference(openedAt) >= _stableAfter) _endOutage();
      _openedAt = null;
    }

    final since = _troubleSince ??= now;
    if (now.difference(since) >= _recoverFor) {
      log('Video would not play: ${_withoutLinks(error)}');
      _retryTimer?.cancel();
      _snap.value = _snap.value.copyWith(
        failed: true,
        switching: false,
        reconnecting: false,
      );
      _setWaiting(false);
      _keepAwake(false);
      return;
    }

    if (_retryTimer?.isActive ?? false) return;
    // Its picture stays; anything it still reports would start a second retry.
    _controller?.removeListener(_onValue);
    _snap.value = _snap.value.copyWith(reconnecting: true, switching: false);
    _setWaiting(true);
    _keepAwake(false);
    _retryTimer = Timer(_retryAfter, _reconnect);

    if (!_failureReported) {
      _failureReported = true;
      widget.onFailed?.call();
    }
  }

  void _endOutage() {
    _troubleSince = null;
    _failureReported = false;
  }

  Future<void> _reconnect() async {
    if (_disposed) return;
    final generation = ++_generation;
    // Empty when the video was first opened without a connection.
    await _loadQualities(generation);
    if (!_isCurrent(generation)) return;
    try {
      _show(
        await _create(
          _snap.value.quality?.uri.toString() ?? widget.url,
          at: _resumeAt,
          speed: _speed,
        ),
        generation,
      );
    } catch (error) {
      if (_isCurrent(generation)) _onError(error);
    }
  }

  void _retry() {
    _endOutage();
    _start(play: true, at: _resumeAt, speed: _speed);
  }

  /// Loads the new quality behind the old picture, then swaps them. If it does
  /// not load, the old one carries on.
  Future<void> _selectQuality(int height) async {
    final old = _controller;
    final snap = _snap.value;
    if (old == null || _disposed || snap.switching || snap.reconnecting) return;
    final quality = snap.qualities.where((q) => q.height == height).firstOrNull;
    if (quality == null || height == snap.quality?.height) return;

    unawaited(CacheHelper.setInt(key: _qualityKey, value: height));

    final generation = ++_generation;
    _snap.value = snap.copyWith(quality: quality, switching: true);
    _setWaiting(true);
    await old.pause();
    if (!_isCurrent(generation)) return;

    try {
      _show(
        await _create(quality.uri.toString(), at: _resumeAt, speed: _speed),
        generation,
      );
    } catch (_) {
      if (!_isCurrent(generation)) return;
      _snap.value = _snap.value.copyWith(
        quality: snap.quality,
        switching: false,
      );
      _onValue();
      _applyIntent();
      // Most likely the menu's links expired while the lesson was open.
      widget.onFailed?.call();
    }
  }

  void _setWaiting(bool waiting) {
    _waiting.value = waiting;
    if (!waiting) {
      _slowTimer?.cancel();
      _slowTimer = null;
      _slow.value = false;
    } else if (!_slow.value && !widget.isFromDevice) {
      _slowTimer ??= Timer(_slowAfter, () => _slow.value = true);
    }
  }

  /// Released with a delay: Android reports "not playing" for a moment between
  /// buffering and playing, and the screen would turn off there.
  void _keepAwake(bool on) {
    if (on) {
      _sleepTimer?.cancel();
      _sleepTimer = null;
      ScreenAwake.set(true);
    } else {
      _sleepTimer ??= Timer(const Duration(seconds: 3), () {
        _sleepTimer = null;
        ScreenAwake.set(false);
      });
    }
  }

  /// A page on the root navigator that shows the same controller.
  Future<void> _enterFullscreen() async {
    if (_fullscreenRoute != null || _disposed) return;
    final route = PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => Scaffold(
        backgroundColor: Colors.black,
        body: _view(fullscreen: true),
      ),
    );
    _fullscreenRoute = route;

    final size = _controller?.value.size ?? Size.zero;
    await Future.wait([
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      SystemChrome.setPreferredOrientations(
        // Homework clips are often filmed upright.
        size.height > size.width
            ? const [DeviceOrientation.portraitUp]
            : const [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ],
      ),
    ]);
    if (!mounted) {
      await _restoreSystemUi();
      return;
    }
    await Navigator.of(context, rootNavigator: true).push(route);
    if (!identical(_fullscreenRoute, route)) return;
    _fullscreenRoute = null;
    await _restoreSystemUi();
  }

  static Future<void> _restoreSystemUi() => Future.wait([
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    ),
    // Back to whatever the platform allows, as in the rest of the app.
    SystemChrome.setPreferredOrientations(const []),
  ]);

  Widget _view({required bool fullscreen}) => _PlayerView(
    snapshot: _snap,
    waiting: _waiting,
    slow: _slow,
    ended: _ended,
    fullscreen: fullscreen,
    posterUrl: widget.thumbnailUrl,
    isFromDevice: widget.isFromDevice,
    onPlay: _play,
    onPause: _pause,
    onQuality: _selectQuality,
    onRetry: _retry,
    onEnterFullscreen: _enterFullscreen,
  );

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    videoRouteObserver.unsubscribe(this);
    _slowTimer?.cancel();
    _sleepTimer?.cancel();
    _retryTimer?.cancel();
    ScreenAwake.set(false);

    final route = _fullscreenRoute;
    _fullscreenRoute = null;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
      _restoreSystemUi();
    }

    final controller = _controller;
    controller?.removeListener(_onValue);
    controller?.dispose();
    _snap.dispose();
    _waiting.dispose();
    _slow.dispose();
    _ended.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _view(fullscreen: false);
}
