import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/errors/error_handler.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/video/saved_video_server.dart';
import 'package:roboo/core/widgets/app_video_player.dart';

import '../../view-model/saved_lessons_cubit/saved_lessons_cubit.dart';

/// Plays a lesson from this phone with the app's own player.
class SavedLessonVideo extends StatefulWidget {
  final int lessonId;
  final VoidCallback? onCompleted;

  /// See [AppVideoPlayer.position].
  final ValueNotifier<Duration>? position;

  /// Told why the copy cannot play, as a translation key, for an owner that
  /// has something else to show. Without it the reason is shown here.
  final ValueChanged<String>? onUnavailable;

  const SavedLessonVideo({
    super.key,
    required this.lessonId,
    this.onCompleted,
    this.position,
    this.onUnavailable,
  });

  @override
  State<SavedLessonVideo> createState() => _SavedLessonVideoState();
}

class _SavedLessonVideoState extends State<SavedLessonVideo> {
  SavedVideoServer? _server;
  String? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  /// Also the answer to a player that lost its server: iOS closes it when the
  /// app sleeps for long. The new address counts as a renewed link, so the
  /// lesson carries on where it was.
  Future<void> _open() async {
    final cubit = context.read<SavedLessonsCubit>();
    var problem = await cubit.playProblem(widget.lessonId);
    SavedVideoServer? server;
    if (problem == null) {
      try {
        server = await cubit.openVideo(widget.lessonId);
      } catch (_) {
        problem = ErrorHandler.errorTryAgain;
      }
    }
    if (!mounted) {
      server?.close();
      return;
    }
    final old = _server;
    setState(() {
      _server = server;
      _problem = problem;
    });
    old?.close();
    if (problem != null) widget.onUnavailable?.call(problem);
  }

  @override
  void dispose() {
    _server?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    if (problem != null) {
      return ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              problem.tr(context),
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(color: Colors.white70),
            ),
          ),
        ),
      );
    }

    final server = _server;
    if (server == null) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primaryColors),
        ),
      );
    }
    return AppVideoPlayer(
      url: server.url,
      isFromDevice: true,
      position: widget.position,
      onFailed: _open,
      onCompleted: widget.onCompleted,
    );
  }
}
