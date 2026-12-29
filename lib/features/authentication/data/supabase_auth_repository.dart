import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/errors/supabase_error_mapper.dart';
import '../domain/auth_user.dart';
import 'app_auth_repository.dart';
import 'user_profile_repository.dart';

/// Supabase Auth implementation of [AppAuthRepository].
class SupabaseAuthRepository implements AppAuthRepository {
  SupabaseAuthRepository({
    required sb.SupabaseClient supabaseClient,
    required UserProfileRepository profileRepository,
  }) : _client = supabaseClient,
       _profileRepo = profileRepository;

  final sb.SupabaseClient _client;
  final UserProfileRepository _profileRepo;
  bool _googleInitialized = false;

  static const String loginRedirectUrl =
      '${AppConstants.deepLinkScheme}://login-callback';
  static const String resetRedirectUrl =
      '${AppConstants.deepLinkScheme}://reset-callback';

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield currentUser;
    await for (final event in _client.auth.onAuthStateChange) {
      final user = event.session?.user ?? _client.auth.currentUser;
      yield user == null ? null : AuthUser.fromSupabaseUser(user);
    }
  }

  @override
  Stream<bool> passwordRecoveryEvents() {
    return _client.auth.onAuthStateChange
        .where((event) => event.event == sb.AuthChangeEvent.passwordRecovery)
        .map((_) => true);
  }

  @override
  AuthUser? get currentUser {
    final user = _client.auth.currentUser;
    return user == null ? null : AuthUser.fromSupabaseUser(user);
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    try {
      final trimmedName = fullName.trim();
      final trimmedEmail = email.trim();
      final response = await _client.auth.signUp(
        email: trimmedEmail,
        password: password,
        data: {'display_name': trimmedName, 'full_name': trimmedName},
        emailRedirectTo: loginRedirectUrl,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('Registration did not return a user.');
      }

      // If Supabase returned an active session immediately (e.g., auto-confirm),
      // ensure the profile row exists. Otherwise the DB trigger handles creation.
      if (response.session != null) {
        await _profileRepo.createUserProfileIfMissing(
          uid: user.id,
          displayName: trimmedName,
          email: user.email ?? trimmedEmail,
        );
      }

      return AuthUser.fromSupabaseUser(user);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final trimmedEmail = email.trim();
      final response = await _client.auth.signInWithPassword(
        email: trimmedEmail,
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('Sign in did not return a user session.');
      }

      final authUser = AuthUser.fromSupabaseUser(user);
      await _profileRepo.createUserProfileIfMissing(
        uid: authUser.uid,
        displayName: authUser.displayName ?? _fallbackName(authUser.email),
        email: authUser.email ?? trimmedEmail,
        profileImage: authUser.photoUrl,
      );
      return authUser;
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: resetRedirectUrl,
      );
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    try {
      await _client.auth.updateUser(
        sb.UserAttributes(password: newPassword),
      );
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final email = _client.auth.currentUser?.email;
      if (email == null || email.isEmpty) {
        throw const AuthException('No signed-in user email found.');
      }
      await _client.auth.resend(
        type: sb.OtpType.signup,
        email: email,
        emailRedirectTo: loginRedirectUrl,
      );
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<bool> reloadAndCheckEmailVerified() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) return false;
      final refreshed = await _client.auth.refreshSession();
      final user = refreshed.user ?? _client.auth.currentUser;
      return user?.emailConfirmedAt != null;
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    try {
      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize();
        _googleInitialized = true;
      }

      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null) {
        throw const AuthException(
          'Google sign-in did not return an identity token.',
        );
      }

      final response = await _client.auth.signInWithIdToken(
        provider: sb.OAuthProvider.google,
        idToken: idToken,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('Google sign-in did not return a user.');
      }

      final authUser = AuthUser.fromSupabaseUser(user);
      await _profileRepo.createUserProfileIfMissing(
        uid: authUser.uid,
        displayName:
            authUser.displayName ??
            googleUser.displayName ??
            _fallbackName(authUser.email),
        email: authUser.email ?? googleUser.email,
        profileImage: authUser.photoUrl ?? googleUser.photoUrl,
      );
      return authUser;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw SupabaseErrorMapper.map(error);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<AuthUser?> signInWithApple() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.iOS &&
            defaultTargetPlatform != TargetPlatform.macOS)) {
      throw const AuthException(
        'Sign in with Apple is only available on Apple devices.',
      );
    }

    try {
      final rawNonce = _generateNonce();
      final hashedNonce = _sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );

      final idToken = appleCredential.identityToken;
      if (idToken == null) {
        throw const AuthException(
          'Apple sign-in did not return an identity token.',
        );
      }

      final response = await _client.auth.signInWithIdToken(
        provider: sb.OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('Apple sign-in did not return a user.');
      }

      final given = appleCredential.givenName?.trim() ?? '';
      final family = appleCredential.familyName?.trim() ?? '';
      final fullName = '$given $family'.trim();
      var authUser = AuthUser.fromSupabaseUser(user);

      if (fullName.isNotEmpty && (authUser.displayName?.isEmpty ?? true)) {
        await updateDisplayName(fullName);
        authUser = currentUser ?? authUser;
      }

      await _profileRepo.createUserProfileIfMissing(
        uid: authUser.uid,
        displayName: fullName.isNotEmpty
            ? fullName
            : (authUser.displayName ?? _fallbackName(authUser.email)),
        email: authUser.email ?? appleCredential.email ?? '',
        profileImage: authUser.photoUrl,
      );
      return authUser;
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        return null;
      }
      throw SupabaseErrorMapper.map(error);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> updateDisplayName(String displayName) async {
    try {
      await _client.auth.updateUser(
        sb.UserAttributes(data: {'display_name': displayName.trim()}),
      );
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    try {
      final email = _client.auth.currentUser?.email;
      if (email == null || email.isEmpty) {
        throw const AuthException('No email/password session found.');
      }
      await _client.auth.signInWithPassword(email: email, password: password);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> deleteCurrentAccount({String? password}) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        throw const AuthException('No active user session found.');
      }

      if (password != null &&
          password.isNotEmpty &&
          user.email != null &&
          user.email!.isNotEmpty) {
        await reauthenticateWithPassword(password);
      }

      final response = await _client.functions.invoke('delete-account');
      if (response.status >= 400) {
        throw const AuthException(
          'Unable to delete account on the server. Please try again.',
        );
      }

      await signOut();
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  String _fallbackName(String? email) {
    if (email == null || !email.contains('@')) return 'Togetherly User';
    return email.split('@').first;
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    return sha256.convert(bytes).toString();
  }
}
