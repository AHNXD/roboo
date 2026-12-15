import 'package:flutter/material.dart';

import '../utils/colors.dart';

/// The spinner shown at the end of a paginated list while the next page loads.
class LoadMoreIndicator extends StatelessWidget {
  const LoadMoreIndicator({
    super.key,
    this.padding = const EdgeInsets.symmetric(vertical: 16),
  });

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: const Center(
        child: CircularProgressIndicator(color: AppColors.primaryColors),
      ),
    );
  }
}
