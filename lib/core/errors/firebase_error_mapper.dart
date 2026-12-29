import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'app_exception.dart';

/// Translates Firebase, Google, and Apple exceptions into clean user-facing [AppException]s.
abstract final class FirebaseErrorMapper {
  static AppException map(Object error) {
    if (error is AppException) return error;

    if (error is FirebaseAuthException) {
      return _mapAuthException(error);
    }

    if (error is GoogleSignInException) {
      return _mapGoogleException(error);
    }

    if (error is SignInWithAppleAuthorizationException) {
      return _mapAppleException(error);
    }

    if (error is FirebaseException) {
      return _mapFirebaseException(error);
    }

    return const AuthException(
      'Something went wrong. Please try again in a moment.',
      code: 'unknown',
    );
  }

  static AppException _mapAuthException(FirebaseAuthException error) {
    final message = switch (error.code) {
      'invalid-email' => 'Please enter a valid email address.',
      'weak-password' =>
        'Your password is too weak. Use at least 8 characters with letters and numbers.',
      'email-already-in-use' =>
        'An account with this email already exists. Try signing in instead.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'Incorrect email or password. Please check your credentials and try again.',
      'user-disabled' =>
        'This account has been disabled. Please contact support.',
      'too-many-requests' =>
        'Too many attempts. Please wait a moment before trying again.',
      'network-request-failed' =>
        'No internet connection. Please check your network and try again.',
      'requires-recent-login' =>
        'For your security, please sign in again before completing this action.',
      'account-exists-with-different-credential' =>
        'An account already exists with this email using a different sign-in method.',
      'operation-not-allowed' =>
        'This sign-in method is not enabled yet. Please contact support.',
      _ => error.message ?? 'Authentication failed. Please try again.',
    };

    if (error.code == 'network-request-failed') {
      return NetworkException(message);
    }
    return AuthException(message, code: error.code, cause: error);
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

  static AppException _mapFirebaseException(FirebaseException error) {
    final message = switch (error.code) {
      'permission-denied' =>
        'You do not have permission to perform this action.',
      'unavailable' =>
        'Service is temporarily unavailable. Please try again shortly.',
      'not-found' => 'The requested record could not be found.',
      _ => error.message ?? 'A server error occurred. Please try again.',
    };
    return StorageException(message, code: error.code, cause: error);
  }
}
