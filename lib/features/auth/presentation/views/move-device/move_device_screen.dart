import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/utils/app_localizations.dart';
import '../../../../../core/utils/colors.dart';
import '../../../../../core/utils/enums.dart';
import '../../../../../core/utils/functions.dart';
import '../../../../../core/utils/resend_countdown.dart';
import '../../../../../core/utils/services_locater.dart';
import '../../../../../core/utils/validation.dart';
import '../../../../../core/widgets/custom_back_button.dart';
import '../../../../../core/widgets/custome_text_field.dart';
import '../../../../../core/widgets/dot_background.dart';
import '../../../../../core/widgets/password_textfield.dart';
import '../../../../../core/widgets/primary_button.dart';
import '../../../../../core/widgets/primary_button_loading.dart';
import '../../../../../core/widgets/robot_message_bubble.dart';
import '../../view-model/move_device_cubit/move_device_cubit.dart';
import '../forget-password/presentation/view/widgets/otp_form_widget.dart';
import '../widgets/after_sign_in.dart';
import '../widgets/step_progress_bar.dart';

class MoveDeviceArgs {
  final String email;
  final String password;

  /// True when a signed-in request found the account bound to another phone
  /// (the session was ended), false when a sign-in screen sent the student.
  final bool fromSession;

  const MoveDeviceArgs({
    this.email = '',
    this.password = '',
    this.fromSession = false,
  });
}

/// "نقل الحساب إلى هذا الجهاز": for `403 auth.device_mismatch`. Step 1 checks
/// the password and e-mails a code (`auth/device/change-request`); step 2
/// sends the code (`auth/device/change`), which signs in like a login.
class MoveDeviceScreen extends StatefulWidget {
  static const String routeName = '/move-device';

  final MoveDeviceArgs args;

  const MoveDeviceScreen({super.key, this.args = const MoveDeviceArgs()});

  factory MoveDeviceScreen.fromRouteArgs(Object? args) => MoveDeviceScreen(
    args: args is MoveDeviceArgs ? args : const MoveDeviceArgs(),
  );

  @override
  State<MoveDeviceScreen> createState() => _MoveDeviceScreenState();
}

class _MoveDeviceScreenState extends State<MoveDeviceScreen>
    with ResendCountdown<MoveDeviceScreen> {
  static const int _otpLength = 6;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController = TextEditingController(
    text: widget.args.email,
  );
  late final TextEditingController _passwordController = TextEditingController(
    text: widget.args.password,
  );
  late final MoveDeviceCubit _cubit = MoveDeviceCubit(getit.get());

  bool _onCodeStep = false;
  String _code = '';

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _cubit.close();
    super.dispose();
  }

  void _sendCode() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _cubit.requestCode(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
  }

  void _confirm() {
    FocusScope.of(context).unfocus();
    if (_code.length != _otpLength) {
      showErrorMessage(context, 'register_code_incomplete'.tr(context));
      return;
    }
    _cubit.confirm(_code);
  }

  void _goBack() {
    if (_onCodeStep) {
      setState(() => _onCodeStep = false);
    } else {
      Navigator.pop(context);
    }
  }

  void _onState(BuildContext context, MoveDeviceState state) {
    switch (state) {
      case MoveDeviceCodeSent(:final resent):
        showSuccessMessage(context, 'move_device_code_sent'.tr(context));
        if (!resent) setState(() => _onCodeStep = true);
        startResendCountdown();
      case MoveDeviceError(:final errorMsg, :final retryAfter):
        showErrorMessage(context, errorMsg.tr(context));
        if (retryAfter != null && _onCodeStep) {
          startResendCountdown(retryAfter.inSeconds);
        }
      case MoveDeviceSuccess(:final user):
        showSuccessMessage(context, 'move_device_success'.tr(context));
        openAppAfterSignIn(context, user);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocConsumer<MoveDeviceCubit, MoveDeviceState>(
        listener: _onState,
        builder: (context, state) {
          final busy =
              state is MoveDeviceRequesting || state is MoveDeviceConfirming;
          final canResend = resendReady && !busy;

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
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Row(
                              children: [
                                CustomBackButton(onTap: _goBack, isWhite: true),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: StepProgressBar(
                                    currentStep: _onCodeStep ? 2 : 1,
                                    totalSteps: 2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 30),
                          RobotMessageBubble(
                            message: _onCodeStep
                                ? 'move_device_code_message'.tr(context)
                                : 'move_device_message'.tr(context),
                          ),
                          const SizedBox(height: 40),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              children: [
                                if (!_onCodeStep) ...[
                                  CustomTextField(
                                    hintText: 'email_hint'.tr(context),
                                    keyboardType: TextInputType.emailAddress,
                                    controller: _emailController,
                                    validator: (value) => Validator.validate(
                                      value,
                                      ValidationState.email,
                                      context,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  PasswordTextField(
                                    hintText: 'password_hint'.tr(context),
                                    controller: _passwordController,
                                    validator: (value) => Validator.validate(
                                      value,
                                      ValidationState.password,
                                      context,
                                    ),
                                  ),
                                ] else
                                  ForgotPasswordOtpForm(
                                    numberOfFields: _otpLength,
                                    fieldWidth: 46,
                                    onCodeChanged: (code) => _code = code,
                                    onSubmit: (code) {
                                      _code = code;
                                      _confirm();
                                    },
                                  ),
                                const SizedBox(height: 30),
                                if (busy)
                                  const PrimaryButtonLoading()
                                else
                                  PrimaryButton(
                                    text: _onCodeStep
                                        ? 'move_device_confirm'.tr(context)
                                        : 'move_device_send_code'.tr(context),
                                    backgroundColor: AppColors.primaryColors,
                                    mainColor: AppColors.primaryTwoColors,
                                    onTap: _onCodeStep ? _confirm : _sendCode,
                                  ),
                                if (_onCodeStep) ...[
                                  const SizedBox(height: 16),
                                  TextButton(
                                    onPressed: canResend
                                        ? _cubit.resendCode
                                        : null,
                                    child: Text(
                                      canResend
                                          ? 'resend_code'.tr(context)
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
