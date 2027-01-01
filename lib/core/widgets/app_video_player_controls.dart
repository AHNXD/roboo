part of 'app_video_player.dart';

/// The picture and everything drawn over it. The inline player and the
/// fullscreen page are two of these over the same state.
class _PlayerView extends StatefulWidget {
  final ValueListenable<_Snapshot> snapshot;
  final ValueListenable<bool> waiting;
  final ValueListenable<bool> slow;
  final ValueListenable<bool> ended;
  final bool fullscreen;
  final String? posterUrl;
  final bool isFromDevice;
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final ValueChanged<int> onQuality;
  final VoidCallback onRetry;
  final VoidCallback onEnterFullscreen;

  const _PlayerView({
    required this.snapshot,
    required this.waiting,
    required this.slow,
    required this.ended,
    required this.fullscreen,
    required this.posterUrl,
    required this.isFromDevice,
    required this.onPlay,
    required this.onPause,
    required this.onQuality,
    required this.onRetry,
    required this.onEnterFullscreen,
  });

  @override
  State<_PlayerView> createState() => _PlayerViewState();
}

class _PlayerViewState extends State<_PlayerView> {
  static const _hideAfter = Duration(seconds: 3);
  static const _skip = Duration(seconds: 10);
  static const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  bool _visible = true;
  bool _menuOpen = false;
  Timer? _hideTimer;

  /// While the finger is down only the thumb and the clock move. The video
  /// seeks once, on release: a seek per pixel hangs the player.
  double? _dragMs;

  /// Shown until the seek lands, and the base for the next 10-second skip.
  Duration? _pendingSeek;
  int _seeks = 0;

  /// -1 or 1 while the mark of a double tap shows.
  int _flash = 0;
  Timer? _flashTimer;
  double _tapX = 0;

  VideoPlayerController? get _controller => widget.snapshot.value.controller;

  @override
  void initState() {
    super.initState();
    widget.ended.addListener(_onEnded);
    _scheduleHide();
  }

  @override
  void dispose() {
    widget.ended.removeListener(_onEnded);
    _hideTimer?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  /// Controls stay up while paused, while dragging and while a menu is open.
  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_hideAfter, () {
      if (!mounted) return;
      final playing = _controller?.value.isPlaying ?? false;
      if (!playing || _dragMs != null || _menuOpen) {
        _scheduleHide();
        return;
      }
      setState(() => _visible = false);
    });
  }

  /// Brings "watch again" up; the last picture alone looks like a freeze.
  void _onEnded() {
    if (widget.ended.value && !_visible) setState(() => _visible = true);
  }

  void _toggleControls() {
    setState(() => _visible = !_visible);
    if (_visible) _scheduleHide();
  }

  void _onMenu(bool open) {
    _menuOpen = open;
    if (!open && mounted) _scheduleHide();
  }

  Future<void> _seekTo(Duration target) async {
    final controller = _controller;
    if (controller == null || widget.snapshot.value.switching) return;
    final duration = controller.value.duration;
    if (target < Duration.zero) target = Duration.zero;
    if (duration > Duration.zero && target > duration) target = duration;

    final seek = ++_seeks;
    setState(() => _pendingSeek = target);
    try {
      await controller.seekTo(target);
    } on PlatformException catch (error) {
      log('Seek failed: ${error.code}');
    } finally {
      if (mounted && seek == _seeks) setState(() => _pendingSeek = null);
    }
  }

  void _seekBy(Duration delta) {
    final controller = _controller;
    if (controller == null) return;
    _seekTo((_pendingSeek ?? controller.value.position) + delta);
    _scheduleHide();
  }

  void _onDoubleTap() {
    final width = context.size?.width ?? 0;
    if (width <= 0) return;
    final forward = _tapX >= width / 2;
    _seekBy(forward ? _skip : -_skip);
    _flashTimer?.cancel();
    setState(() => _flash = forward ? 1 : -1);
    _flashTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _flash = 0);
    });
  }

  void _togglePlay(VideoPlayerValue value) {
    if (value.isPlaying) {
      widget.onPause();
    } else {
      widget.onPlay();
      _scheduleHide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appDirection = Directionality.of(context);

    return ValueListenableBuilder<_Snapshot>(
      valueListenable: widget.snapshot,
      builder: (context, snap, _) {
        final controller = snap.controller;
        final hasControls =
            controller != null && !snap.reconnecting && !snap.failed;

        return Directionality(
          // A timeline runs left to right in Arabic too.
          textDirection: TextDirection.ltr,
          child: ColoredBox(
            color: Colors.black,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (snap.failed)
                  _PlayerError(
                    onRetry: widget.onRetry,
                    direction: appDirection,
                    isFromDevice: widget.isFromDevice,
                  )
                else ...[
                  if (controller != null)
                    Center(
                      child: AspectRatio(
                        aspectRatio: _ratio(controller.value),
                        child: VideoPlayer(controller),
                      ),
                    )
                  else
                    _poster(),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _toggleControls,
                    onDoubleTapDown: (details) =>
                        _tapX = details.localPosition.dx,
                    onDoubleTap: hasControls ? _onDoubleTap : null,
                  ),
                  if (_flash != 0) _SeekFlash(forward: _flash > 0),
                  if (hasControls)
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      layoutBuilder: (current, previous) => Stack(
                        fit: StackFit.expand,
                        children: [...previous, ?current],
                      ),
                      // Not built while hidden: the position changes several
                      // times a second.
                      child: _visible
                          ? _controls(context, controller, snap)
                          : const SizedBox.shrink(),
                    ),
                  _spinner(appDirection),
                ],
                if (widget.fullscreen && !hasControls)
                  SafeArea(
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: _fullscreenButton(context),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static double _ratio(VideoPlayerValue value) =>
      value.size.width > 0 && value.size.height > 0
      ? value.aspectRatio
      : 16 / 9;

  Widget _poster() {
    final url = widget.posterUrl?.trim() ?? '';
    if (url.isEmpty) return const SizedBox.shrink();
    return CachedImage(
      url: url,
      fit: BoxFit.contain,
      // The stream is what matters; a missing poster is just black.
      error: (_) => const SizedBox.shrink(),
    );
  }

  Widget _controls(
    BuildContext context,
    VideoPlayerController controller,
    _Snapshot snap,
  ) {
    final big = widget.fullscreen ? 64.0 : 52.0;
    final small = widget.fullscreen ? 40.0 : 34.0;

    final layer = ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final dragMs = _dragMs;
        final position = dragMs != null
            ? Duration(milliseconds: dragMs.round())
            : _pendingSeek ?? value.position;

        return Stack(
          fit: StackFit.expand,
          children: [
            const IgnorePointer(child: ColoredBox(color: Color(0x66000000))),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _iconButton(
                    Icons.replay_10_rounded,
                    small,
                    'video_back_10'.tr(context),
                    () => _seekBy(-_skip),
                  ),
                  SizedBox(width: small),
                  ValueListenableBuilder<bool>(
                    valueListenable: widget.waiting,
                    builder: (context, waiting, _) => waiting
                        ? SizedBox.square(dimension: big + 16)
                        : _playButton(context, value, big),
                  ),
                  SizedBox(width: small),
                  _iconButton(
                    Icons.forward_10_rounded,
                    small,
                    'video_forward_10'.tr(context),
                    () => _seekBy(_skip),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  8,
                  0,
                  4,
                  widget.fullscreen ? 12 : 2,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _seekBar(
                      context,
                      value,
                      position,
                      enabled: !snap.switching,
                    ),
                    _bottomRow(context, value, position, snap),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );

    return widget.fullscreen ? SafeArea(child: layer) : layer;
  }

  Widget _playButton(
    BuildContext context,
    VideoPlayerValue value,
    double size,
  ) {
    final (icon, label) = value.isCompleted
        ? (Icons.replay_rounded, 'video_replay')
        : value.isPlaying
        ? (Icons.pause_rounded, 'video_pause')
        : (Icons.play_arrow_rounded, 'play_video');
    return _iconButton(icon, size, label.tr(context), () => _togglePlay(value));
  }

  Widget _bottomRow(
    BuildContext context,
    VideoPlayerValue value,
    Duration position,
    _Snapshot snap,
  ) {
    final height = snap.quality?.height;
    return Row(
      children: [
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${_clock(position)} / ${_clock(value.duration)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cairo(
              color: Colors.white,
              fontSize: 13,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (snap.qualities.length > 1)
          _ControlMenu<int>(
            tooltip: 'video_quality'.tr(context),
            label: height == null ? 'video_quality'.tr(context) : '${height}p',
            highlighted: false,
            options: [for (final q in snap.qualities.reversed) q.height],
            selected: height,
            optionLabel: (height) => '${height}p',
            onSelected: widget.onQuality,
            onMenu: _onMenu,
          ),
        _ControlMenu<double>(
          tooltip: 'video_speed'.tr(context),
          label: speedLabel(value.playbackSpeed),
          highlighted: value.playbackSpeed != 1,
          options: _speeds,
          selected: value.playbackSpeed,
          optionLabel: speedLabel,
          onSelected: (speed) => _controller?.setPlaybackSpeed(speed),
          onMenu: _onMenu,
        ),
        _fullscreenButton(context),
      ],
    );
  }

  Widget _seekBar(
    BuildContext context,
    VideoPlayerValue value,
    Duration position, {
    required bool enabled,
  }) {
    final durationMs = value.duration.inMilliseconds.toDouble();
    final max = durationMs > 0 ? durationMs : 1.0;
    final canSeek = enabled && durationMs > 0;

    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3,
        activeTrackColor: AppColors.primaryColors,
        inactiveTrackColor: Colors.white24,
        secondaryActiveTrackColor: Colors.white54,
        disabledActiveTrackColor: AppColors.primaryColors,
        disabledInactiveTrackColor: Colors.white24,
        disabledSecondaryActiveTrackColor: Colors.white54,
        thumbColor: AppColors.primaryColors,
        disabledThumbColor: AppColors.primaryColors,
        overlayColor: AppColors.primaryColors.withValues(alpha: 0.2),
        thumbShape: RoundSliderThumbShape(
          enabledThumbRadius: widget.fullscreen ? 8 : 6.5,
        ),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      ),
      child: SizedBox(
        height: 30,
        child: Slider(
          value: position.inMilliseconds.toDouble().clamp(0.0, max),
          max: max,
          secondaryTrackValue: _bufferedMs(value, position).clamp(0.0, max),
          semanticFormatterCallback: (ms) =>
              _clock(Duration(milliseconds: ms.round())),
          onChangeStart: canSeek
              ? (ms) {
                  _hideTimer?.cancel();
                  setState(() => _dragMs = ms);
                }
              : null,
          onChanged: canSeek ? (ms) => setState(() => _dragMs = ms) : null,
          onChangeEnd: canSeek
              ? (ms) {
                  _dragMs = null;
                  _seekTo(Duration(milliseconds: ms.round()));
                  _scheduleHide();
                }
              : null,
        ),
      ),
    );
  }

  static double _bufferedMs(VideoPlayerValue value, Duration position) {
    for (final range in value.buffered) {
      if (range.start <= position && position <= range.end) {
        return range.end.inMilliseconds.toDouble();
      }
    }
    return 0;
  }

  Widget _iconButton(
    IconData icon,
    double size,
    String label,
    VoidCallback onPressed,
  ) {
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      iconSize: size,
      color: Colors.white,
      icon: Icon(icon, shadows: const [Shadow(blurRadius: 8)]),
    );
  }

  Widget _fullscreenButton(BuildContext context) {
    return IconButton(
      onPressed: widget.fullscreen
          ? () => Navigator.of(context).maybePop()
          : widget.onEnterFullscreen,
      tooltip:
          (widget.fullscreen ? 'video_exit_fullscreen' : 'video_fullscreen').tr(
            context,
          ),
      iconSize: widget.fullscreen ? 28 : 24,
      color: Colors.white,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        widget.fullscreen
            ? Icons.fullscreen_exit_rounded
            : Icons.fullscreen_rounded,
      ),
    );
  }

  Widget _spinner(TextDirection appDirection) {
    return ValueListenableBuilder<bool>(
      valueListenable: widget.waiting,
      builder: (context, waiting, _) {
        if (!waiting) return const SizedBox.shrink();
        return IgnorePointer(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: AppColors.primaryColors),
                ValueListenableBuilder<bool>(
                  valueListenable: widget.slow,
                  builder: (context, slow, _) => !slow
                      ? const SizedBox.shrink()
                      : Container(
                          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x99000000),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'video_slow_connection'.tr(context),
                            textAlign: TextAlign.center,
                            textDirection: appDirection,
                            style: GoogleFonts.cairo(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _clock(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0
        ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds'
        : '$minutes:$seconds';
  }
}

class _SeekFlash extends StatelessWidget {
  final bool forward;

  const _SeekFlash({required this.forward});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: forward ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 32),
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            color: Color(0x55000000),
            shape: BoxShape.circle,
          ),
          child: Icon(
            forward ? Icons.forward_10_rounded : Icons.replay_10_rounded,
            color: Colors.white,
            size: 32,
          ),
        ),
      ),
    );
  }
}

/// A small pill that opens a menu: quality or speed.
class _ControlMenu<T> extends StatelessWidget {
  final String tooltip;
  final String label;
  final bool highlighted;
  final List<T> options;
  final T? selected;
  final String Function(T) optionLabel;
  final ValueChanged<T> onSelected;
  final ValueChanged<bool> onMenu;

  const _ControlMenu({
    required this.tooltip,
    required this.label,
    required this.highlighted,
    required this.options,
    required this.selected,
    required this.optionLabel,
    required this.onSelected,
    required this.onMenu,
  });

  /// `showMenu` rather than `PopupMenuButton`: the controls hide by themselves
  /// and would take the button, and its answer, with them.
  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final overlay =
        Navigator.of(context).overlay?.context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;

    onMenu(true);
    final T? choice;
    try {
      choice = await showMenu<T>(
        context: context,
        position: RelativeRect.fromRect(
          box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
          Offset.zero & overlay.size,
        ),
        color: AppColors.backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        items: [
          for (final option in options)
            PopupMenuItem<T>(
              value: option,
              height: 40,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: option == selected
                        ? AppColors.primaryTwoColors
                        : Colors.transparent,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    optionLabel(option),
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      color: option == selected
                          ? AppColors.primaryTwoColors
                          : AppColors.lightTextColor,
                      fontWeight: option == selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    } finally {
      onMenu(false);
    }
    if (choice != null) onSelected(choice);
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _open(context),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color: highlighted ? AppColors.primaryColors : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: highlighted ? AppColors.primaryColors : Colors.white38,
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.cairo(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerError extends StatelessWidget {
  final VoidCallback onRetry;
  final TextDirection direction;
  final bool isFromDevice;

  const _PlayerError({
    required this.onRetry,
    required this.direction,
    required this.isFromDevice,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: direction,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isFromDevice
                    ? Icons.error_outline_rounded
                    : Icons.wifi_off_rounded,
                color: AppColors.primaryColors,
                size: 32,
              ),
              const SizedBox(height: 6),
              Text(
                'video_load_error'.tr(context),
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                (isFromDevice
                        ? 'saved_lesson_error_hint'
                        : 'video_load_error_hint')
                    .tr(context),
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(color: Colors.white70, fontSize: 13),
              ),
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 20),
                label: Text(
                  'retry'.tr(context),
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryColors,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
