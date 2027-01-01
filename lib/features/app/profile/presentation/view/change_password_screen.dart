import 'package:roboo/core/widgets/primary_button_loading.dart';

import 'package:flutter/material.dart';
import 'package:roboo/core/utils/resend_countdown.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_otp_text_field/flutter_otp_text_field.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/utils/app_localizations.dart';
import '../../../../../core/utils/colors.dart';
import '../../../../../core/utils/enums.dart';
import '../../../../../core/utils/functions.dart';
import '../../../../../core/utils/services_locater.dart';
import '../../../../../core/utils/validation.dart';
import '../../../../../core/widgets/custom_appbar.dart';
import '../../../../../core/widgets/dot_background.dart';
import '../../../../../core/widgets/password_textfield.dart';
import '../../../../../core/widgets/primary_button.dart';
import '../view-model/profile_password_cubit/profile_password_cubit.dart';

class ChangePasswordScreen extends StatefulWidget {
  static const String routeName = '/profile-change-password';

  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen>
    with ResendCountdown<ChangePasswordScreen> {
  static const int _otpLength = 6;

  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  String _code = '';
  bool _codeRequested = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _requestCode(BuildContext context) {
    FocusScope.of(context).unfocus();
    context.read<ProfilePasswordCubit>().requestPasswordUpdateCode();
  }

  void _resendCode(BuildContext context) {
    if (!resendReady) return;
    FocusScope.of(context).unfocus();
    context.read<ProfilePasswordCubit>().resendPasswordUpdateCode();
  }

  void _updatePassword(BuildContext context) {
    FocusScope.of(context).unfocus();

    if (_code.length != _otpLength) {
      showErrorMessage(context, 'profile_password_code_incomplete'.tr(context));
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    context.read<ProfilePasswordCubit>().updatePassword(
      code: _code,
      password: _passwordController.text,
      passwordConfirmation: _confirmPasswordController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfilePasswordCubit(getit.get()),
      child: BlocConsumer<ProfilePasswordCubit, ProfilePasswordState>(
        listener: (context, state) {
          if (state is ProfilePasswordError) {
            showErrorMessage(context, state.errorMsg.tr(context));
            // Too many code requests: keep "send" off for as long as the
            // server asks (Retry-After), or the usual countdown without one.
            if (state.isRateLimited) {
              startResendCountdown(
                state.retryAfter?.inSeconds ?? ResendCountdown.resendSeconds,
              );
            }
          } else if (state is ProfilePasswordCodeSent) {
            final message = state.message.isNotEmpty
                ? state.message
                : 'profile_password_code_sent';
            showSuccessMessage(context, message.tr(context));
            setState(() => _codeRequested = true);
            startResendCountdown();
          } else if (state is ProfilePasswordCodeResent) {
            final message = state.message.isNotEmpty
                ? state.message
                : 'profile_password_code_sent';
            showSuccessMessage(context, message.tr(context));
            startResendCountdown();
          } else if (state is ProfilePasswordUpdateSuccess) {
            final message = state.response.message.isNotEmpty
                ? state.response.message
                : 'profile_password_success';
            showSuccessMessage(context, message.tr(context));
            Navigator.pop(context);
          }
        },
        builder: (context, state) {
          final isLoading = state is ProfilePasswordLoading;
          final isResending = state is ProfilePasswordResendLoading;

          return Scaffold(
            appBar: CustomAppbar(title: 'change_password'.tr(context)),
            body: SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Positioned.fill(child: DotBackground()),
                  SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _codeRequested
                                ? 'profile_password_update_title'.tr(context)
                                : 'profile_password_request_title'.tr(context),
                            style: GoogleFonts.cairo(
                              color: AppColors.primaryColors,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _codeRequested
                                ? 'profile_password_update_message'.tr(context)
                                : 'profile_password_request_message'.tr(
                                    context,
                                  ),
                            style: GoogleFonts.cairo(
                              color: Colors.black54,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 28),
                          if (_codeRequested) ...[
                            _OtpFields(
                              numberOfFields: _otpLength,
                              onChanged: (code) => _code = code,
                              onSubmit: (code) => _code = code,
                            ),
                            const SizedBox(height: 24),
                            PasswordTextField(
                              hintText: 'password_hint'.tr(context),
                              controller: _passwordController,
                              validator: (value) => Validator.validate(
                                value,
                                ValidationState.password,
                                context,
                              ),
                            ),
                            const SizedBox(height: 16),
                            PasswordTextField(
                              hintText: 'confirm_password'.tr(context),
                              controller: _confirmPasswordController,
                              validator: (value) =>
                                  Validator.validateConfirmPassword(
                                    value,
                                    _passwordController.text,
                                    context,
                                  ),
                            ),
                            const SizedBox(height: 28),
                          ],
                          isLoading
                              ? const PrimaryButtonLoading()
                              : PrimaryButton(
                                  text: _codeRequested
                                      ? 'reset_password'.tr(context)
                                      : 'send_verification_code'.tr(context),
                                  backgroundColor: AppColors.primaryColors,
                                  mainColor: AppColors.primaryTwoColors,
                                  enterButton: true,
                                  onTap: () => _codeRequested
                                      ? _updatePassword(context)
                                      : (resendReady
                                            ? _requestCode(context)
                                            : null),
                                ),
                          if (!_codeRequested && !resendReady) ...[
                            const SizedBox(height: 12),
                            Text(
                              resendCountdownLabel(context),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.cairo(
                                color: Colors.black54,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          if (_codeRequested) ...[
                            const SizedBox(height: 16),
                            TextButton(
                              onPressed: resendReady && !isResending
                                  ? () => _resendCode(context)
                                  : null,
                              child: Text(
                                isResending
                                    ? 'wait'.tr(context)
                                    : resendReady
                                    ? 'resend_code'.tr(context)
                                    : resendCountdownLabel(context),
                                style: GoogleFonts.cairo(
                                  color: AppColors.primaryColors.withValues(
                                    alpha: 0.65,
                                  ),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OtpFields extends StatelessWidget {
  final int numberOfFields;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmit;

  const _OtpFields({
    required this.numberOfFields,
    required this.onChanged,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: OtpTextField(
        numberOfFields: numberOfFields,
        showFieldAsBox: true,
        fieldWidth: 46,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.9),
        borderColor: AppColors.primaryColors.withValues(alpha: 0.5),
        focusedBorderColor: AppColors.primaryColors,
        borderWidth: 1.5,
        borderRadius: BorderRadius.circular(16),
        textStyle: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: AppColors.primaryColors,
        ),
        cursorColor: AppColors.primaryColors,
        onCodeChanged: onChanged,
        onSubmit: onSubmit,
      ),
    );
  }
}
