part of 'reset_password_cubit.dart';

sealed class ResetPasswordState extends Equatable {
  const ResetPasswordState();

  @override
  List<Object> get props => [];
}

final class ResetPasswordInitial extends ResetPasswordState {}

class ResetPasswordLoading extends ResetPasswordState {}

class ResetPasswordResendLoading extends ResetPasswordState {}

class PasswordResetCodeSent extends ResetPasswordState {
  final String message;
  const PasswordResetCodeSent({required this.message});

  @override
  List<Object> get props => [message];
}

class ResetPasswordError extends ResetPasswordState {
  final String errorMsg;

  /// The wait a `429` asked for, if any.
  final Duration? retryAfter;

  const ResetPasswordError({required this.errorMsg, this.retryAfter});

  factory ResetPasswordError.from(Failure failure) => ResetPasswordError(
    errorMsg: failure.message,
    retryAfter: failure is RateLimitedFailure ? failure.retryAfter : null,
  );

  @override
  List<Object> get props => [errorMsg, ?retryAfter];
}

/// The account is bound to another phone (`auth.device_mismatch`, or
/// `data.device_blocked` after the password was reset).
class ResetPasswordDeviceBlocked extends ResetPasswordState {
  final bool passwordChanged;

  const ResetPasswordDeviceBlocked({required this.passwordChanged});

  @override
  List<Object> get props => [passwordChanged];
}

class ResetPasswordSuccess extends ResetPasswordState {
  final LoginResponseModel loginResponse;

  const ResetPasswordSuccess({required this.loginResponse});

  @override
  List<Object> get props => [loginResponse];
}

class ResendCodeSuccess extends ResetPasswordState {
  final String message;

  const ResendCodeSuccess({required this.message});

  @override
  List<Object> get props => [message];
}
