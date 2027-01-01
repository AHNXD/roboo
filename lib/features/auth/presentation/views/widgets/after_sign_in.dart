import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../../../core/notification_services/fcm_token_sync.dart';
import '../../../../../core/utils/services_locater.dart';
import '../../../../../core/widgets/main_screen.dart';
import '../../../../app/profile/presentation/view/complete_profile_screen.dart';
import '../../../data/models/login_response_model.dart';

/// Where every sign-in path goes once the session is saved (login, Google,
/// e-mail verification, password reset, moving the account to this phone).
///
/// - The push token goes to the backend if this sign-in did not carry it
///   (only login and Google send `fcm_token` themselves).
/// - A profile the backend still finds incomplete (`profile_complete: false`,
///   e.g. a new Google account without birth date and gender) opens
///   "complete your details" first.
void openAppAfterSignIn(BuildContext context, LoginUserModel user) {
  if (getit.isRegistered<FcmTokenSync>()) {
    unawaited(getit.get<FcmTokenSync>().syncIfNeeded());
  }

  if (!user.profileComplete) {
    Navigator.pushNamedAndRemoveUntil(
      context,
      CompleteProfileScreen.routeName,
      (route) => false,
      arguments: CompleteProfileArgs(
        missingFields: user.missingFields,
        afterSignIn: true,
      ),
    );
    return;
  }

  Navigator.pushNamedAndRemoveUntil(
    context,
    MainScreen.routeName,
    (route) => false,
  );
}
