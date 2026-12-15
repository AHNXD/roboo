import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roboo/core/utils/colors.dart';

class CustomTextField extends StatelessWidget {
  final String hintText;
  final IconData? suffixIcon;

  /// Makes [suffixIcon] a button.
  final VoidCallback? onSuffixTap;
  final String? suffixTooltip;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputType keyboardType;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final bool obscureText; // Added to handle password visibility
  final bool enabled;
  final bool readOnly;

  const CustomTextField({
    super.key,
    required this.hintText,
    this.suffixIcon,
    this.onSuffixTap,
    this.suffixTooltip,
    this.inputFormatters,
    this.keyboardType = TextInputType.text,
    this.controller,
    this.validator,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final icon = suffixIcon == null
        ? null
        : Icon(suffixIcon, color: Colors.grey.withValues(alpha: 0.5));

    return TextFormField(
      validator: validator,
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      obscureText: obscureText,
      enabled: enabled,
      readOnly: readOnly,
      decoration: InputDecoration(
        hintText: hintText,
        // Light grey for hint text
        hintStyle: TextStyle(
          color: Colors.grey.withValues(alpha: 0.5),
          fontSize: 14,
        ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.9),

        // Default Border (Unfocused)
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.0),
          borderSide: BorderSide(
            color: AppColors.primaryTwoColors.withValues(
              alpha: 0.5,
            ), // Light Teal Border
            width: 1.5,
          ),
        ),

        // Border when typing (Focused)
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18.0),
          borderSide: BorderSide(color: AppColors.primaryColors, width: 2.0),
        ),

        // Error Border
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16.0),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),

        contentPadding: const EdgeInsets.symmetric(
          vertical: 12.0,
          horizontal: 12.0,
        ),

        suffixIcon: icon != null && onSuffixTap != null
            ? IconButton(
                onPressed: onSuffixTap,
                tooltip: suffixTooltip,
                icon: icon,
              )
            : icon,
      ),
    );
  }
}
