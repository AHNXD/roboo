import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hexagon/hexagon.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/roboo_shapes.dart';

class Category3DCard extends StatelessWidget {
  final String titleKey;
  final String image;
  final Color color;
  final Color shadowColor;
  final double height;
  final Offset shadowOffset;
  final CardShapeType shapeType;
  final double slopeDepth;
  final double titleSize;

  /// Null leaves the card decorative, as it was before the topics behind these
  /// three shapes were known.
  final VoidCallback? onTap;

  const Category3DCard({
    super.key,
    required this.titleKey,
    required this.image,
    required this.color,
    required this.shadowColor,
    required this.height,
    required this.shadowOffset,
    required this.shapeType,
    this.slopeDepth = 8.0,
    this.titleSize = maxTitleSize,
    this.onTap,
  });

  static const double maxTitleSize = 18;

  /// Space kept between a title and each side of its card.
  static const double _titleInset = 10;

  static TextStyle _titleStyle(double size) => TextStyle(
    color: Colors.white,
    fontSize: size,
    fontWeight: FontWeight.bold,
    height: 1.2,
  );

  /// The largest size at which every one of [titles] fits a card [cardWidth]
  /// wide. Shared by the row, so one long word ("Programming") does not end up
  /// smaller than its neighbours.
  static double titleSizeFor(
    BuildContext context, {
    required Iterable<String> titles,
    required double cardWidth,
  }) {
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(_titleStyle(maxTitleSize));
    var widest = 0.0;
    for (final title in titles) {
      final painter = TextPainter(
        text: TextSpan(text: title, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }

    final available = cardWidth - _titleInset * 2;
    if (widest <= available) return maxTitleSize;
    return maxTitleSize * available / widest;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Shadow Layer
            Positioned(
              top: shadowOffset.dy,
              left: shadowOffset.dx > 0 ? -shadowOffset.dx : 0,
              right: shadowOffset.dx < 0 ? shadowOffset.dx : 0,
              bottom: 0,
              child: ClipPath(
                clipper: CardShapeClipper(
                  shapeType: shapeType,
                  slopeDepth: slopeDepth,
                ),
                child: Container(color: shadowColor),
              ),
            ),
            // Main Card Layer
            Positioned(
              top: 0,
              left: shadowOffset.dx < 0 ? shadowOffset.dx : 0,
              right: shadowOffset.dx > 0 ? -shadowOffset.dx : 0,
              bottom: shadowOffset.dy,
              child: ClipPath(
                clipper: CardShapeClipper(
                  shapeType: shapeType,
                  slopeDepth: slopeDepth,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  color: color,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(flex: 1),
                      Center(child: Image.asset(image, width: 50, height: 50)),
                      const Spacer(),
                      Column(
                        children: [
                          Text(
                            titleKey.tr(context),
                            textAlign: TextAlign.center,
                            style: _titleStyle(titleSize),
                          ),
                          const SizedBox(height: 8),
                          HexagonWidget.pointy(
                            width: 18,
                            color: Colors.white,
                            cornerRadius: 2,
                            child: HexagonWidget.pointy(
                              width: 12,
                              color: color,
                              cornerRadius: 2,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
