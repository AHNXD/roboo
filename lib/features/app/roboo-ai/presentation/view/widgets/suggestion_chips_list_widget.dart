import 'package:flutter/material.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';

class SuggestionChipsList extends StatelessWidget {
  final List<String> suggestions;

  /// Null while no question can be sent.
  final ValueChanged<String>? onSelect;

  const SuggestionChipsList({
    super.key,
    required this.suggestions,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final onSelect = this.onSelect;
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        reverse: true,
        // In line with the input under it; cards still scroll to the edge.
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: suggestions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final text = suggestions[index].tr(context);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0),
            child: GestureDetector(
              onTap: onSelect == null ? null : () => onSelect(text),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryColors,
                      blurRadius: 5,
                      offset: const Offset(0, 0),
                    ),
                  ],
                  border: Border.all(color: AppColors.primaryTwoColors),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  text,
                  style: TextStyle(
                    color: AppColors.primaryColors.withValues(
                      alpha: onSelect == null ? 0.4 : 0.8,
                    ),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
