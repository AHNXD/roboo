import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../../core/utils/app_localizations.dart';
import '../../../../../../core/utils/birth_date.dart';
import '../../../../../../core/utils/colors.dart';
import '../../../../../../core/widgets/custom_image_widget.dart';
import '../../../../../../core/utils/assets_data.dart';
import '../../../data/models/pending_profile_change_model.dart';

/// "Your changes are waiting for approval", with what was asked for. The
/// profile keeps its old values until an administrator decides.
class PendingChangeBanner extends StatelessWidget {
  final PendingProfileChangeModel change;

  const PendingChangeBanner({super.key, required this.change});

  static const Map<String, String> _fieldLabels = {
    'name': 'what_is_your_name',
    'name_ar': 'what_is_your_arabic_name',
    'birthdate': 'birth_date',
    'gender': 'gender_question',
  };

  String _value(BuildContext context, String field, String value) {
    if (field == 'birthdate') {
      final shown = BirthDate.fromApi(value);
      return shown.isEmpty ? value : shown;
    }
    if (field == 'gender') return value.tr(context);
    return value;
  }

  @override
  Widget build(BuildContext context) {
    const color = Colors.orange;
    final rows = change.changes.entries
        .where((entry) => _fieldLabels.containsKey(entry.key))
        .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'profile_pending_title'.tr(context),
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'profile_pending_note'.tr(context),
            style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey[700]),
          ),
          for (final entry in rows) ...[
            const SizedBox(height: 6),
            Text(
              '${_fieldLabels[entry.key]!.tr(context)}: '
              '${_value(context, entry.key, entry.value)}',
              style: GoogleFonts.cairo(
                fontSize: 13,
                color: AppColors.lightTextColor,
              ),
            ),
          ],
          if (change.image != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CustomImageWidget(
                imageUrl: change.image,
                placeholderAsset: AssetsData.profile,
                height: 72,
                width: 72,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
