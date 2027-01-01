import 'package:roboo/core/widgets/primary_button_loading.dart';

import 'package:flutter/material.dart';
import 'package:roboo/core/utils/resend_countdown.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roboo/core/utils/enums.dart';
import 'package:roboo/core/utils/functions.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/utils/validation.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/custom_back_button.dart';
import 'package:roboo/core/widgets/dot_background.dart';
import 'package:roboo/core/widgets/primary_button.dart';
import 'package:roboo/core/widgets/robot_message_bubble.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/features/auth/presentation/views/forget-password/presentation/view/widgets/email_form_widget.dart';
import 'package:roboo/features/auth/presentation/views/forget-password/presentation/view/widgets/new_password_form_widget.dart';
import 'package:roboo/features/auth/presentation/views/forget-password/presentation/view/widgets/otp_form_widget.dart';
import 'package:roboo/features/auth/presentation/view-model/reset_password_cubit/reset_password_cubit.dart';
import '../../../move-device/move_device_dialog.dart';
import '../../../widgets/after_sign_in.dart';
import '../../../widgets/step_progress_bar.dart';

class ForgotPasswordScreen extends StatefulWidget {
  static const String routeName = '/forgot-password';
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with ResendCountdown<ForgotPasswordScreen> {
  static const int _otpLength = 6;

  int _currentStep = 1; // 1 = Email, 2 = OTP, 3 = New Password
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  String _code = '';

  @override
  void dispose() {
    _emailController.dispose();
    _passController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  // Getters for Dynamic Content
  String get _robotMessage {
    switch (_currentStep) {
      case 1:
        return "forgot_pass_msg_1".tr(context);
      case 2:
        return "forgot_pass_msg_2".tr(context);
      case 3:
        return "forgot_pass_msg_3".tr(context);
      default:
        return "";
    }
  }

  String get _buttonText {
    switch (_currentStep) {
      case 1:
        return "next".tr(context);
      case 2:
        return "verify_code".tr(context);
      case 3:
        return "reset_password".tr(context);
      default:
        return "";
    }
  }

  void _nextStep(BuildContext context) {
    FocusScope.of(context).unfocus();

    if (_currentStep == 1) {
      if (!(_formKey.currentState?.validate() ?? false)) {
        return;
      }
      context.read<ResetPasswordCubit>().requestPasswordReset(
        email: _emailController.text.trim(),
      );
      return;
    }

    if (_currentStep == 2) {
      if (_code.length != _otpLength) {
        showErrorMessage(context, "reset_code_incomplete".tr(context));
        return;
      }
      setState(() => _currentStep = 3);
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    context.read<ResetPasswordCubit>().resetPassword(
      email: _emailController.text.trim(),
      code: _code,
      password: _passController.text,
      passwordConfirmation: _confirmController.text,
    );
  }

  void _resendCode(BuildContext context) {
    if (!resendReady) return;

    context.read<ResetPasswordCubit>().resendCode(
      email: _emailController.text.trim(),
    );
  }

  void _goBack() {
    if (_currentStep > 1) {
      setState(() => _currentStep--);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ResetPasswordCubit(getit.get()),
      child: BlocConsumer<ResetPasswordCubit, ResetPasswordState>(
        listener: (context, state) {
          if (state is ResetPasswordError) {
            showErrorMessage(context, state.errorMsg.tr(context));
            if (state.retryAfter != null && _currentStep == 2) {
              startResendCountdown(state.retryAfter!.inSeconds);
            }
          } else if (state is ResetPasswordDeviceBlocked) {
            if (state.passwordChanged) {
              showSuccessMessage(
                context,
                'reset_password_device_blocked'.tr(context),
              );
            }
            // The new password is what the move needs, so it goes along.
            showMoveDeviceDialog(
              context,
              email: _emailController.text.trim(),
              password: state.passwordChanged ? _passController.text : '',
            );
          } else if (state is PasswordResetCodeSent) {
            final message = state.message.isNotEmpty
                ? state.message
                : "reset_code_sent";
            showSuccessMessage(context, message.tr(context));
            setState(() => _currentStep = 2);
            startResendCountdown();
          } else if (state is ResendCodeSuccess) {
            final message = state.message.isNotEmpty
                ? state.message
                : "reset_code_sent";
            showSuccessMessage(context, message.tr(context));
            startResendCountdown();
          } else if (state is ResetPasswordSuccess) {
            final message = state.loginResponse.message.isNotEmpty
                ? state.loginResponse.message
                : "reset_password_success";
            showSuccessMessage(context, message.tr(context));
            openAppAfterSignIn(context, state.loginResponse.user);
          }
        },
        builder: (context, state) {
          final isLoading = state is ResetPasswordLoading;
          final isResending = state is ResetPasswordResendLoading;

          return Scaffold(
            resizeToAvoidBottomInset: true,
            body: SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Positioned.fill(child: DotBackground()),
                  SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          const SizedBox(height: 20),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24.0,
                            ),
                            child: Row(
                              children: [
                                CustomBackButton(onTap: _goBack, isWhite: true),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: StepProgressBar(
                                    currentStep: _currentStep,
                                    totalSteps: 3,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 30),

                          Hero(
                            tag: 'message_bubble',
                            child: RobotMessageBubble(message: _robotMessage),
                          ),

                          const SizedBox(height: 40),

                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24.0,
                            ),
                            child: Column(
                              children: [
                                if (_currentStep == 1)
                                  ForgotPasswordEmailForm(
                                    controller: _emailController,
                                    validator: (value) => Validator.validate(
                                      value,
                                      ValidationState.email,
                                      context,
                                    ),
                                  ),

                                if (_currentStep == 2) ...[
                                  ForgotPasswordOtpForm(
                                    numberOfFields: _otpLength,
                                    fieldWidth: 46,
                                    onCodeChanged: (code) => _code = code,
                                    onSubmit: (code) {
                                      _code = code;
                                      _nextStep(context);
                                    },
                                  ),
                                  const SizedBox(height: 20),
                                ],

                                if (_currentStep == 3)
                                  ForgotPasswordNewPassForm(
                                    passController: _passController,
                                    confirmController: _confirmController,
                                    passwordValidator: (value) =>
                                        Validator.validate(
                                          value,
                                          ValidationState.password,
                                          context,
                                        ),
                                    confirmPasswordValidator: (value) =>
                                        Validator.validateConfirmPassword(
                                          value,
                                          _passController.text,
                                          context,
                                        ),
                                  ),

                                const SizedBox(height: 30),

                                if (isLoading)
                                  PrimaryButtonLoading()
                                else
                                  PrimaryButton(
                                    text: _buttonText,
                                    backgroundColor: AppColors.primaryColors,
                                    mainColor: AppColors.primaryTwoColors,
                                    enterButton: _currentStep != 3,
                                    onTap: () => _nextStep(context),
                                  ),

                                if (_currentStep == 2) ...[
                                  const SizedBox(height: 16),
                                  TextButton(
                                    onPressed: resendReady && !isResending
                                        ? () => _resendCode(context)
                                        : null,
                                    child: Text(
                                      isResending
                                          ? "wait".tr(context)
                                          : resendReady
                                          ? "resend_code".tr(context)
                                          : resendCountdownLabel(context),
                                      style: TextStyle(
                                        color: AppColors.primaryColors
                                            .withValues(alpha: 0.6),
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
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
