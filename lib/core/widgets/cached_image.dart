import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../utils/image_cache.dart';
import '../utils/image_cache_size.dart';

/// Every picture from the internet goes through this: it is downloaded once,
/// kept on the phone, and decoded no larger than it is shown.
///
/// `CustomImageWidget` adds the shimmer and the bundled fallback picture.
class CachedImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;

  /// The box the picture is shown in, when [width] and [height] do not say.
  /// Only limits how large it is decoded, never its layout.
  final double? decodeWidth;
  final double? decodeHeight;

  final Duration fadeIn;
  final Duration fadeOut;
  final WidgetBuilder? placeholder;
  final WidgetBuilder? error;

  const CachedImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.decodeWidth,
    this.decodeHeight,
    this.fadeIn = const Duration(milliseconds: 500),
    this.fadeOut = const Duration(milliseconds: 1000),
    this.placeholder,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = this.placeholder;
    final error = this.error;
    return CachedNetworkImage(
      imageUrl: url,
      cacheKey: imageCacheKey(url),
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: imageCacheWidth(
        context,
        width: decodeWidth ?? width,
        height: decodeHeight ?? height,
      ),
      fadeInDuration: fadeIn,
      fadeOutDuration: fadeOut,
      placeholder: placeholder == null ? null : (c, _) => placeholder(c),
      errorWidget: error == null ? null : (c, _, _) => error(c),
    );
  }
}
