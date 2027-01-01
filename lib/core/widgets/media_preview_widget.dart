import 'package:flutter/material.dart';

import '../utils/app_localizations.dart';
import '../utils/assets_data.dart';
import '../utils/colors.dart';
import 'custom_image_widget.dart';
import 'full_screen_image_viewer.dart';
import 'full_screen_video_player.dart';

/// A picture or a video shown inline: a question's `media`, or a file attached
/// to a homework answer. A picture opens full screen on tap; a video is a play
/// card that opens the player.
class MediaPreview extends StatelessWidget {
  final String url;
  final bool isVideo;

  /// Shown on a video card, e.g. the file name.
  final String? label;

  final double height;

  const MediaPreview({
    super.key,
    required this.url,
    required this.isVideo,
    this.label,
    this.height = 180,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);

    if (!isVideo) {
      return Semantics(
        button: true,
        label: 'open_image'.tr(context),
        child: InkWell(
          borderRadius: radius,
          onTap: () => FullScreenImageViewer.show(context, imageUrls: [url]),
          child: ClipRRect(
            borderRadius: radius,
            child: CustomImageWidget(
              imageUrl: url,
              placeholderAsset: AssetsData.logo,
              height: height,
              width: double.infinity,
              fit: BoxFit.contain,
            ),
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'play_video'.tr(context),
      child: InkWell(
        borderRadius: radius,
        onTap: () =>
            FullScreenVideoPlayer.show(context, url: url, title: label),
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.black87,
            borderRadius: radius,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.play_circle_fill_rounded,
                size: 56,
                color: AppColors.primaryColors,
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  label?.isNotEmpty == true ? label! : 'play_video'.tr(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
