part of 'move_device_cubit.dart';

sealed class MoveDeviceState extends Equatable {
  const MoveDeviceState();

  @override
  List<Object?> get props => [];
}

/// Step 1: e-mail and password.
final class MoveDeviceInitial extends MoveDeviceState {}

final class MoveDeviceRequesting extends MoveDeviceState {}

/// Step 2: the code was e-mailed. [resent] is true for a "send again".
final class MoveDeviceCodeSent extends MoveDeviceState {
  final bool resent;

  const MoveDeviceCodeSent({this.resent = false});

  @override
  List<Object?> get props => [resent];
}

final class MoveDeviceConfirming extends MoveDeviceState {}

final class MoveDeviceSuccess extends MoveDeviceState {
  final LoginUserModel user;

  const MoveDeviceSuccess(this.user);

  @override
  List<Object?> get props => [user];
}

/// [onCodeStep] tells the screen which step to stay on; [retryAfter] is the
/// wait a `429` asked for.
final class MoveDeviceError extends MoveDeviceState {
  final String errorMsg;
  final bool onCodeStep;
  final Duration? retryAfter;

  const MoveDeviceError({
    required this.errorMsg,
    required this.onCodeStep,
    this.retryAfter,
  });

  @override
  List<Object?> get props => [errorMsg, onCodeStep, retryAfter];
}
