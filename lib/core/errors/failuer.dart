abstract class Failure {
  final String message;
  const Failure(this.message);
}

class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

class ServerFailure extends Failure {
  const ServerFailure(super.message);
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

class UnknownFailure extends Failure {
  const UnknownFailure(super.message);
}

/// HTTP 401: the request was not authenticated (expired or missing token, or
/// wrong credentials on a sign-in endpoint). Only this failure may end a session.
class UnauthorizedFailure extends ServerFailure {
  const UnauthorizedFailure(super.message);
}

/// HTTP 404: the item is gone or hidden (a deleted course, a lesson of a
/// hidden course, a homework of another section).
class NotFoundFailure extends ServerFailure {
  const NotFoundFailure(super.message);
}

/// `403 auth.device_mismatch`: the account is bound to another phone. The
/// student can move it here with the two `auth/device/*` requests.
class DeviceMismatchFailure extends ServerFailure {
  const DeviceMismatchFailure([super.message = messageKey]);

  static const String messageKey = 'auth.device_mismatch';
}

/// `403 auth.app_update_required`: the account is bound and the request carried
/// no device id.
class AppUpdateRequiredFailure extends ServerFailure {
  const AppUpdateRequiredFailure([super.message = messageKey]);

  static const String messageKey = 'auth.app_update_required';
}

/// `403 profile.incomplete`: the backend wants [missingFields] (`name`,
/// `birthdate`, `gender`) before it answers.
class ProfileIncompleteFailure extends ServerFailure {
  const ProfileIncompleteFailure(
    this.missingFields, [
    super.message = messageKey,
  ]);

  static const String messageKey = 'profile.incomplete';

  final List<String> missingFields;
}

/// `403 lesson.download_not_allowed`: the student may not keep this lesson for
/// offline watching, or no longer may.
class DownloadNotAllowedFailure extends ServerFailure {
  const DownloadNotAllowedFailure([super.message = messageKey]);

  static const String messageKey = 'lesson.download_not_allowed';
}

/// HTTP 429. [retryAfter] is the server's `Retry-After`, when it sent one.
class RateLimitedFailure extends ServerFailure {
  const RateLimitedFailure(super.message, {this.retryAfter});

  final Duration? retryAfter;
}

/// `503 app.maintenance`. The texts come from the server; either may be empty.
class MaintenanceFailure extends ServerFailure {
  const MaintenanceFailure({this.messageEn = '', this.messageAr = ''})
    : super(messageKey);

  static const String messageKey = 'app.maintenance';

  final String messageEn;
  final String messageAr;
}
