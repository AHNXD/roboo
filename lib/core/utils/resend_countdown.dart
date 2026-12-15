import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

/// The 30-second "resend code" countdown shared by the OTP screens.
///
/// Mix into the screen's [State]; the timer is cancelled in [dispose].
mixin ResendCountdown<T extends StatefulWidget> on State<T> {
  static const int resendSeconds = 30;

  int _secondsLeft = 0;
  Timer? _resendTimer;

  int get secondsLeft => _secondsLeft;

  /// True once the countdown has run out and a new code may be requested.
  bool get resendReady => _secondsLeft == 0;

  void startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _secondsLeft = resendSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft <= 1) {
        timer.cancel();
        if (mounted) setState(() => _secondsLeft = 0);
        return;
      }
      if (mounted) setState(() => _secondsLeft--);
    });
  }

  /// "Resend code 00:ss" in the current language.
  String resendCountdownLabel(BuildContext context) =>
      '${'resend_code'.tr(context)} 00:${_secondsLeft.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _resendTimer?.cancel();
    super.dispose();
  }
}
