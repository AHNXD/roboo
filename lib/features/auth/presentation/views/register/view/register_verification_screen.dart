import 'package:roboo/core/widgets/primary_button_loading.dart';

import 'package:flutter/material.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/utils/resend_countdown.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/functions.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/dot_background.dart';
import 'package:roboo/core/widgets/primary_button.dart';
import 'package:roboo/core/widgets/robot_message_bubble.dart';
import 'package:roboo/features/auth/presentation/view-model/register_cubit/register_cubit.dart';
import 'package:roboo/features/auth/presentation/views/forget-password/presentation/view/widgets/otp_form_widget.dart';

import '../../move-device/move_device_dialog.dart';
import '../../widgets/after_sign_in.dart';
import '../../widgets/auth_header_widget.dart';

class RegisterVerificationScreen extends StatefulWidget {
  static const String routeName = '/register-verification';

  final String email;

  const RegisterVerificationScreen({super.key, required this.email});

  @override
  State<RegisterVerificationScreen> createState() =>
      _RegisterVerificationScreenState();
}

class _RegisterVerificationScreenState extends State<RegisterVerificationScreen>
    with ResendCountdown<RegisterVerificationScreen> {
  static const int _otpLength = 6;

  String _code = '';

  @override
  void initState() {
    super.initState();
    startResendCountdown();
  }

  void _verifyCode(BuildContext context) {
    FocusScope.of(context).unfocus();

    if (widget.email.isEmpty) {
      showErrorMessage(context, 'register_missing_email'.tr(context));
      return;
    }

    if (_code.length != _otpLength) {
      showErrorMessage(context, 'register_code_incomplete'.tr(context));
      return;
    }

    context.read<RegisterCubit>().verifyAccount(
      email: widget.email,
      code: _code,
    );
  }

  void _resendCode(BuildContext context) {
    if (widget.email.isEmpty) {
      showErrorMessage(context, 'register_missing_email'.tr(context));
      return;
    }

    context.read<RegisterCubit>().resendVerification(email: widget.email);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => RegisterCubit(getit.get()),
      child: BlocConsumer<RegisterCubit, RegisterState>(
        listener: (context, state) {
          if (state is RegisterError &&
              state.errorMsg == DeviceMismatchFailure.messageKey) {
            showMoveDeviceDialog(context, email: widget.email);
          } else if (state is RegisterError) {
            showErrorMessage(context, state.errorMsg.tr(context));
            if (state.retryAfter != null) {
              startResendCountdown(state.retryAfter!.inSeconds);
            }
          } else if (state is RegisterVerificationSuccess) {
            final successMessage = state.loginResponse.message.isNotEmpty
                ? state.loginResponse.message
                : 'register_account_verified';
            showSuccessMessage(context, successMessage.tr(context));
            openAppAfterSignIn(context, state.loginResponse.user);
          } else if (state is RegisterResendSuccess) {
            final resendMessage = state.message.isNotEmpty
                ? state.message
                : 'register_verification_code_sent';
            showSuccessMessage(context, resendMessage.tr(context));
            startResendCountdown();
          }
        },
        builder: (context, state) {
          final isVerifying = state is RegisterVerificationLoading;
          final isResending = state is RegisterResendLoading;
          final canResend = resendReady && !isResending && !isVerifying;

          return Scaffold(
            resizeToAvoidBottomInset: true,
            body: SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Positioned.fill(child: DotBackground()),
                  SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: Column(
                      children: [
                        const SizedBox(height: 20),
                        const AuthHeader(),
                        const SizedBox(height: 40),
                        Hero(
                          tag: 'message_bubble',
                          child: RobotMessageBubble(
                            message: 'register_verify_email_message'.tr(
                              context,
                            ),
                          ),
                        ),
                        const SizedBox(height: 35),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0),
                          child: Column(
                            children: [
                              ForgotPasswordOtpForm(
                                numberOfFields: _otpLength,
                                fieldWidth: 46,
                                onCodeChanged: (code) => _code = code,
                                onSubmit: (code) {
                                  _code = code;
                                  _verifyCode(context);
                                },
                              ),
                              const SizedBox(height: 30),
                              if (isVerifying)
                                PrimaryButtonLoading()
                              else
                                PrimaryButton(
                                  text: 'verify_code'.tr(context),
                                  enterButton: true,
                                  backgroundColor: AppColors.primaryColors,
                                  mainColor: AppColors.primaryTwoColors,
                                  onTap: () => _verifyCode(context),
                                ),
                              const SizedBox(height: 16),
                              TextButton(
                                onPressed: canResend
                                    ? () => _resendCode(context)
                                    : null,
                                child: Text(
                                  isResending
                                      ? 'wait'.tr(context)
                                      : canResend
                                      ? 'resend_code'.tr(context)
                                      : resendCountdownLabel(context),
                                  style: TextStyle(
                                    color: canResend
                                        ? AppColors.primaryColors
                                        : AppColors.primaryColors.withValues(
                                            alpha: 0.45,
                                          ),
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
