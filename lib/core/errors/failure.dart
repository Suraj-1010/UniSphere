/// Domain-level failure representation decoupled from low-level exceptions.
sealed class Failure {
  const Failure(this.message);

  final String message;
}

final class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'Unable to connect. Please check your internet connection.',
  ]);
}

final class ConfigurationFailure extends Failure {
  const ConfigurationFailure([
    super.message = 'External backend configuration is not yet connected.',
  ]);
}

final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure([
    super.message = 'Something unexpected happened. Please try again.',
  ]);
}
