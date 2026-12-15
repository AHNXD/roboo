import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// The large price next to a bottom bar's button. A long amount gets smaller
/// rather than squeezing the button.
class BottomBarPrice extends StatelessWidget {
  final String price;
  final double fontSize;

  const BottomBarPrice({super.key, required this.price, this.fontSize = 28});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.4,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          price,
          maxLines: 1,
          style: GoogleFonts.cairo(
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ),
    );
  }
}
