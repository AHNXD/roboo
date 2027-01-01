import 'package:flutter/material.dart';

import '../utils/colors.dart';

/// The rounded 16:9 card an inline player sits in.
class VideoFrame extends StatelessWidget {
  final Widget child;

  const VideoFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    const radius = 18.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ConstrainedBox(
        // On a wide screen 16:9 of the width would push the lesson off it.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.45,
        ),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
