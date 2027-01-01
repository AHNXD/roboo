import 'package:dartz/dartz.dart';

import '../../../../../core/errors/failuer.dart';
import '../../models/login_response_model.dart';

/// "Move the account to this phone", for an account bound to another one
/// (`403 auth.device_mismatch`).
abstract class DeviceChangeRepo {
  /// Checks the password and e-mails a 6-digit code. Right is the
  /// `challenge` the confirm step needs.
  Future<Either<Failure, String>> requestCode({
    required String email,
    required String password,
  });

  /// Binds the account to this phone and signs in, like a login.
  Future<Either<Failure, LoginResponseModel>> confirm({
    required String challenge,
    required String code,
  });
}
