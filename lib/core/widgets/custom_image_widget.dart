import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import 'cached_image.dart';

class CustomImageWidget extends StatelessWidget {
  final String? imageUrl;
  final String placeholderAsset;
  final double? height;
  final double? width;
  final BoxFit fit;

  /// The width the picture really takes when [width] does not say, e.g. a card
  /// in a grid. Only limits how large it is decoded, never its layout.
  final double? decodeWidth;

  const CustomImageWidget({
    super.key,
    required this.imageUrl,
    required this.placeholderAsset,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
    this.decodeWidth,
  });
  Widget _buildShimmerPlaceholder() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Container(height: height, width: width, color: Colors.white),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return Image.asset(
        placeholderAsset,
        height: height,
        width: width,
        fit: fit,
      );
    }

    return CachedImage(
      url: imageUrl!,
      height: height,
      width: width,
      fit: fit,
      decodeWidth: decodeWidth,
      placeholder: (_) => _buildShimmerPlaceholder(),
      error: (_) =>
          Image.asset(placeholderAsset, height: height, width: width, fit: fit),
    );
  }
}
