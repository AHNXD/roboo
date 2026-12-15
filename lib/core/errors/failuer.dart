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
