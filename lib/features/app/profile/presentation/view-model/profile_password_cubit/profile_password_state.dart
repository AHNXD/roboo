part of 'profile_password_cubit.dart';

sealed class ProfilePasswordState extends Equatable {
  const ProfilePasswordState();

  @override
  List<Object> get props => [];
}

final class ProfilePasswordInitial extends ProfilePasswordState {}

final class ProfilePasswordLoading extends ProfilePasswordState {}

final class ProfilePasswordResendLoading extends ProfilePasswordState {}

final class ProfilePasswordCodeSent extends ProfilePasswordState {
  final String message;

  const ProfilePasswordCodeSent({required this.message});

  @override
  List<Object> get props => [message];
}

final class ProfilePasswordCodeResent extends ProfilePasswordState {
  final String message;

  const ProfilePasswordCodeResent({required this.message});

  @override
  List<Object> get props => [message];
}

final class ProfilePasswordUpdateSuccess extends ProfilePasswordState {
  final ProfilePasswordUpdateResponseModel response;

  const ProfilePasswordUpdateSuccess({required this.response});

  @override
  List<Object> get props => [response];
}

final class ProfilePasswordError extends ProfilePasswordState {
  final String errorMsg;

  /// The wait a `429` asked for (`Retry-After`); "send again" stays off that
  /// long. The code request allows 3 per 10 minutes.
  final Duration? retryAfter;

  /// True for a `429`, with or without `Retry-After`.
  final bool isRateLimited;

  const ProfilePasswordError({
    required this.errorMsg,
    this.retryAfter,
    this.isRateLimited = false,
  });

  factory ProfilePasswordError.from(Failure failure) => ProfilePasswordError(
    errorMsg: failure.message,
    retryAfter: failure is RateLimitedFailure ? failure.retryAfter : null,
    isRateLimited: failure is RateLimitedFailure,
  );

  @override
  List<Object> get props => [errorMsg, ?retryAfter, isRateLimited];
}
