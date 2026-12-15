import 'package:flutter/material.dart';

import '../utils/colors.dart';

/// Stands in for a filled [PrimaryButton] while its action runs: same size,
/// colour, radius and drop shadow, with a spinner instead of the label, and
/// not tappable.
class PrimaryButtonLoading extends StatelessWidget {
  const PrimaryButtonLoading({super.key, this.height = 40});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.primaryColors,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.primaryTwoColors,
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
        ),
      ),
    );
  }
}
