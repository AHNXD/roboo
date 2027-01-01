import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../features/app/profile/presentation/view/complete_profile_screen.dart';
import '../../features/auth/presentation/views/login/view/login_screen.dart';
import '../../features/auth/presentation/views/move-device/move_device_screen.dart';
import '../../features/shared/maintenance/presentation/view/maintenance_screen.dart';
import '../../features/shared/splash/presentation/view/splash_screen.dart';
import '../Api_services/app_gate_interceptor.dart';
import '../errors/failuer.dart';
import '../session/session_store.dart';
import '../utils/cache_helper.dart';

/// Opens the screens that answer an app-wide API state, whichever screen sent
/// the request: the maintenance page, "move the account to this phone", and
/// "complete your details". Each opens once, however many requests fail at the
/// same moment.
class AppGate implements AppGateHandler {
  AppGate(this._session, this._navigatorKey);

  final SessionStore _session;
  final GlobalKey<NavigatorState> _navigatorKey;

  bool _blockOpen = false;
  bool _deviceOpen = false;
  bool _profileOpen = false;

  /// True while the maintenance / update page covers the app. The splash
  /// checks it so it does not navigate over the page.
  bool get isBlocked => _blockOpen;

  @override
  void onMaintenance(MaintenanceFailure info) => _block(info);

  void _block(ServerFailure reason) {
    if (_blockOpen) return;
    _blockOpen = true;
    _withNavigator(
      (navigator) => navigator.pushNamedAndRemoveUntil(
        MaintenanceScreen.routeName,
        (_) => false,
        arguments: reason,
      ),
    );
  }

  /// Maintenance is over (or the student retried the update page): start
  /// again from the splash. The session was never touched.
  void blockEnded() {
    _blockOpen = false;
    _withNavigator(
      (navigator) => navigator.pushNamedAndRemoveUntil(
        SplashScreen.routeName,
        (_) => false,
      ),
    );
  }

  @override
  void onDeviceBlocked(ServerFailure failure) {
    if (failure is AppUpdateRequiredFailure) {
      _block(failure);
      return;
    }
    if (_deviceOpen) return;
    _deviceOpen = true;

    // This phone can no longer use the session: the account now belongs to
    // another one. The student can move it back with their password.
    final email = _cachedEmail();
    _session.clear().whenComplete(() {
      _withNavigator((navigator) {
        navigator.pushNamedAndRemoveUntil(LoginScreen.routeName, (_) => false);
        navigator
            .pushNamed(
              MoveDeviceScreen.routeName,
              arguments: MoveDeviceArgs(email: email, fromSession: true),
            )
            .whenComplete(() => _deviceOpen = false);
      });
    });
  }

  @override
  void onProfileIncomplete(List<String> missingFields) {
    if (_profileOpen || _blockOpen) return;
    _profileOpen = true;
    _withNavigator(
      (navigator) => navigator
          .pushNamed(
            CompleteProfileScreen.routeName,
            arguments: CompleteProfileArgs(missingFields: missingFields),
          )
          .whenComplete(() => _profileOpen = false),
    );
  }

  /// The navigator does not exist before the first frame; a start-up check
  /// that answers that early waits for it.
  void _withNavigator(void Function(NavigatorState navigator) action) {
    final navigator = _navigatorKey.currentState;
    if (navigator != null) {
      action(navigator);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final later = _navigatorKey.currentState;
      if (later != null) action(later);
    });
  }

  static String _cachedEmail() {
    final cached = CacheHelper.getData(key: SessionStore.userKey)?.toString();
    if (cached == null || cached.isEmpty) return '';
    try {
      final json = jsonDecode(cached);
      return json is Map ? json['email']?.toString() ?? '' : '';
    } catch (_) {
      return '';
    }
  }
}
