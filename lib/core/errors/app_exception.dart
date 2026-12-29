/// Base exception hierarchy for domain and infrastructure errors.
sealed class AppException implements Exception {
  const AppException(this.message, {this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() => 'AppException($code): $message';
}

final class NetworkException extends AppException {
  const NetworkException([
    super.message = 'Unable to connect. Please check your internet connection.',
  ]) : super(code: 'network-error');
}

final class AuthException extends AppException {
  const AuthException(super.message, {super.code, super.cause});
}

final class PermissionException extends AppException {
  const PermissionException(super.message, {super.code, super.cause});
}

final class ValidationException extends AppException {
  const ValidationException(super.message, {super.code});
}

final class StorageException extends AppException {
  const StorageException(super.message, {super.code, super.cause});
}
