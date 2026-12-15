import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/app_localizations.dart';
import '../utils/colors.dart';
import '../utils/functions.dart';
import 'custome_text_field.dart';
import 'primary_button.dart';

/// An optional second button next to "Confirm" in a [CodeEntryDialog].
class CodeEntrySecondaryAction {
  const CodeEntrySecondaryAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;

  /// Called after the code dialog has been closed, with a context that can
  /// still open another dialog.
  final void Function(BuildContext context) onPressed;
}

/// "Enter your code" dialog shared by course activation and school enrollment.
/// An empty code is rejected in place; a non-empty one closes the dialog and is
/// passed, trimmed, to [onConfirm].
class CodeEntryDialog {
  const CodeEntryDialog._();

  static void show(
    BuildContext context, {
    required String title,
    required String note,
    required ValueChanged<String> onConfirm,
    CodeEntrySecondaryAction? secondaryAction,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
        ),
        content: _CodeEntryContent(
          note: note,
          onConfirm: onConfirm,
          secondaryAction: secondaryAction,
        ),
      ),
    );
  }
}

/// The controller lives in a State so it is disposed once the dialog has really
/// left the tree. Disposing it from `showDialog().then(...)` tears it down while
/// the dialog is still animating out, which throws "used after being disposed".
class _CodeEntryContent extends StatefulWidget {
  const _CodeEntryContent({
    required this.note,
    required this.onConfirm,
    this.secondaryAction,
  });

  final String note;
  final ValueChanged<String> onConfirm;
  final CodeEntrySecondaryAction? secondaryAction;

  @override
  State<_CodeEntryContent> createState() => _CodeEntryContentState();
}

class _CodeEntryContentState extends State<_CodeEntryContent> {
  final TextEditingController _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _confirm() {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      showErrorMessage(context, "this_field_is_required".tr(context));
      return;
    }

    Navigator.pop(context);
    widget.onConfirm(code);
  }

  void _secondary(CodeEntrySecondaryAction action) {
    Navigator.pop(context);
    action.onPressed(context);
  }

  @override
  Widget build(BuildContext context) {
    final secondary = widget.secondaryAction;
    final confirmButton = PrimaryButton(
      text: "confirm".tr(context),
      backgroundColor: AppColors.primaryColors,
      mainColor: AppColors.primaryTwoColors,
      enterButton: true,
      onTap: _confirm,
    );

    return SizedBox(
      width: double.maxFinite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.note,
            style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          CustomTextField(
            hintText: "code_hint".tr(context),
            controller: _codeController,
          ),
          const SizedBox(height: 20),
          if (secondary == null)
            confirmButton
          else
            Row(
              children: [
                Expanded(child: confirmButton),
                const SizedBox(width: 8),
                Expanded(
                  child: PrimaryButton(
                    text: secondary.label,
                    mainColor: AppColors.primaryColors,
                    iconData: secondary.icon,
                    withBorder: true,
                    onTap: () => _secondary(secondary),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
