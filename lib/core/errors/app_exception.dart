/// Base typed exception for data and service layer errors.
class AppException implements Exception {
  const AppException({
    required this.message,
    this.code,
    this.cause,
  });

  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() =>
      'AppException(code: ${code ?? 'unknown'}, message: $message)';
}
