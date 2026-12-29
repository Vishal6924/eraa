import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'app_exception.dart';

/// Translates Supabase Auth, PostgREST, Edge Function, Google, and Apple
/// exceptions into clean user-facing [AppException]s.
abstract final class SupabaseErrorMapper {
  static AppException map(Object error) {
    if (error is AppException) return error;

    if (error is sb.AuthException) {
      return _mapAuthException(error);
    }

    if (error is sb.PostgrestException) {
      return _mapPostgrestException(error);
    }

    if (error is sb.FunctionException) {
      return _mapFunctionException(error);
    }

    if (error is GoogleSignInException) {
      return _mapGoogleException(error);
    }

    if (error is SignInWithAppleAuthorizationException) {
      return _mapAppleException(error);
    }

    return const AuthException(
      'Something went wrong. Please try again in a moment.',
      code: 'unknown',
    );
  }

  static AppException _mapAuthException(sb.AuthException error) {
    final code = (error.code ?? '').toLowerCase();
    final msgLower = error.message.toLowerCase();

    if (code == 'invalid_credentials' ||
        msgLower.contains('invalid login credentials')) {
      return const AuthException(
        'Incorrect email or password. Please check your credentials and try again.',
        code: 'invalid_credentials',
      );
    }
    if (code == 'email_not_confirmed' ||
        msgLower.contains('email not confirmed')) {
      return const AuthException(
        'Please verify your email address before signing in.',
        code: 'email_not_confirmed',
      );
    }
    if (code == 'user_already_exists' ||
        msgLower.contains('already registered')) {
      return const AuthException(
        'An account with this email already exists. Try signing in instead.',
        code: 'user_already_exists',
      );
    }
    if (code == 'weak_password' || msgLower.contains('password')) {
      if (msgLower.contains('weak') || msgLower.contains('at least')) {
        return AuthException(error.message, code: 'weak_password', cause: error);
      }
    }
    if (code == 'over_request_rate_limit' ||
        code == 'over_email_send_rate_limit' ||
        error.statusCode == '429') {
      return const AuthException(
        'Too many attempts. Please wait a moment before trying again.',
        code: 'rate_limited',
      );
    }
    if (msgLower.contains('network') ||
        msgLower.contains('socketexception') ||
        msgLower.contains('failed host lookup')) {
      return const NetworkException();
    }

    return AuthException(
      error.message.isNotEmpty
          ? error.message
          : 'Authentication failed. Please try again.',
      code: error.code,
      cause: error,
    );
  }

  static AppException _mapPostgrestException(sb.PostgrestException error) {
    if (error.code == '42501') {
      return const PermissionException(
        'You do not have permission to perform this action.',
        code: '42501',
      );
    }
    return StorageException(
      error.message.isNotEmpty
          ? error.message
          : 'A database error occurred. Please try again.',
      code: error.code,
      cause: error,
    );
  }

  static AppException _mapFunctionException(sb.FunctionException error) {
    if (error.status == 401 || error.status == 403) {
      return const PermissionException(
        'Session expired or unauthorized. Please sign in again.',
        code: 'unauthorized',
      );
    }
    return AuthException(
      'Unable to complete the server request. Please try again.',
      code: 'function-${error.status}',
      cause: error,
    );
  }

  static AppException _mapGoogleException(GoogleSignInException error) {
    if (error.code == GoogleSignInExceptionCode.canceled ||
        error.code == GoogleSignInExceptionCode.interrupted) {
      return const AuthException(
        'Google sign-in was cancelled.',
        code: 'cancelled',
      );
    }
    return AuthException(
      'Could not sign in with Google. Please try again.',
      code: error.code.name,
      cause: error,
    );
  }

  static AppException _mapAppleException(
    SignInWithAppleAuthorizationException error,
  ) {
    if (error.code == AuthorizationErrorCode.canceled) {
      return const AuthException(
        'Apple sign-in was cancelled.',
        code: 'cancelled',
      );
    }
    return AuthException(
      'Could not sign in with Apple. Please try again.',
      code: error.code.name,
      cause: error,
    );
  }
}
