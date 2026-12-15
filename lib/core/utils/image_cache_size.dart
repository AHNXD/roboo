import 'package:flutter/widgets.dart';

/// The `memCacheWidth` for an image shown in a [width] x [height] box (logical
/// pixels). Uploads are around 1200px wide; decoding them at full size for a
/// 65px thumbnail costs several MB of memory each.
///
/// Landscape pictures in a `BoxFit.cover` box are scaled by height, hence the
/// allowance for one up to twice as wide as it is tall. A missing or infinite
/// [width] falls back to the screen's.
int imageCacheWidth(BuildContext context, {double? width, double? height}) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  final boxWidth = (width != null && width.isFinite) ? width : screenWidth;
  final coverWidth = (height != null && height.isFinite) ? height * 2 : 0.0;
  final logical = boxWidth > coverWidth ? boxWidth : coverWidth;

  return (logical * MediaQuery.devicePixelRatioOf(context)).ceil();
}
