import 'package:flutter/material.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/birth_date.dart';
import 'package:roboo/core/widgets/custome_text_field.dart';

/// A birth date that can be typed straight into the field or picked from the
/// calendar behind its icon.
///
/// [controller] holds the displayed `dd/mm/yyyy` text; use [BirthDate.fromApi]
/// and [BirthDate.toApi] on the way in and out.
class BirthDateField extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;

  const BirthDateField({
    super.key,
    required this.controller,
    this.enabled = true,
  });

  Future<void> _pickDate(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final latest = BirthDate.latest();

    final picked = await showDatePicker(
      context: context,
      initialDate: BirthDate.parse(controller.text) ?? latest,
      firstDate: BirthDate.first,
      lastDate: latest,
      // The dialog's own typing mode cannot be used in Arabic: it accepts only
      // Arabic digits joined by invisible direction marks. Typing happens in
      // this field instead.
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );

    if (picked == null || !context.mounted) return;
    controller.text = BirthDate.format(picked);
  }

  String? _validate(BuildContext context, String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'this_field_is_required'.tr(context);
    }
    return BirthDate.parse(value) == null
        ? 'invalid_birth_date'.tr(context)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      controller: controller,
      hintText: 'birth_date_hint'.tr(context),
      keyboardType: TextInputType.number,
      inputFormatters: const [BirthDateInputFormatter()],
      readOnly: !enabled,
      suffixIcon: Icons.calendar_today_outlined,
      suffixTooltip: 'birth_date'.tr(context),
      onSuffixTap: enabled ? () => _pickDate(context) : null,
      validator: (value) => _validate(context, value),
    );
  }
}
