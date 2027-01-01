part of 'token_cubit.dart';

sealed class TokenState extends Equatable {
  const TokenState();

  @override
  List<Object> get props => [];
}

final class TokenInitial extends TokenState {}

final class IsVaildToken extends TokenState {
  /// The fresh user from `auth/me`; null when the check could not finish
  /// (offline), in which case the session is kept as it was.
  final LoginUserModel? user;

  const IsVaildToken({this.user});

  @override
  List<Object> get props => [?user];
}

/// `auth/me` answered with something that took over the app (maintenance, or
/// the account bound to another phone): `AppGate` has already opened the
/// right screen, so the splash must not navigate.
final class TokenBlocked extends TokenState {}

final class IsNotVaildToken extends TokenState {}

final class TokenLoadingState extends TokenState {}

final class IsFirstUseTrue extends TokenState {}

final class IsFirstUseFalse extends TokenState {}

final class TokenErrorState extends TokenState {
  final String errorMsg;
  const TokenErrorState(this.errorMsg);
}
