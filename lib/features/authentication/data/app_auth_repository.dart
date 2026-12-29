import '../domain/auth_user.dart';

/// Backend-agnostic authentication repository interface.
abstract class AppAuthRepository {
  Stream<AuthUser?> authStateChanges();
  Stream<bool> passwordRecoveryEvents();
  AuthUser? get currentUser;

  Future<AuthUser> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
  });

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<void> sendPasswordResetEmail(String email);
  Future<void> updatePassword(String newPassword);
  Future<void> sendEmailVerification();
  Future<bool> reloadAndCheckEmailVerified();

  Future<AuthUser?> signInWithGoogle();
  Future<AuthUser?> signInWithApple();

  Future<void> updateDisplayName(String displayName);
  Future<void> reauthenticateWithPassword(String password);
  Future<void> deleteCurrentAccount({String? password});
  Future<void> signOut();
}
