import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/firebase_error_mapper.dart';
import 'user_profile_repository.dart';

/// Abstraction for authentication operations.
abstract class AuthRepository {
  Stream<User?> authStateChanges();
  User? get currentUser;

  Future<UserCredential> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
  });

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  });

  Future<void> sendPasswordResetEmail(String email);
  Future<void> sendEmailVerification();
  Future<bool> reloadAndCheckEmailVerified();

  Future<UserCredential?> signInWithGoogle();
  Future<UserCredential?> signInWithApple();

  Future<void> reauthenticateWithPassword(String password);
  Future<void> deleteCurrentAccount({String? password});
  Future<void> signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required FirebaseAuth firebaseAuth,
    required UserProfileRepository profileRepository,
  }) : _auth = firebaseAuth,
       _profileRepo = profileRepository;

  final FirebaseAuth _auth;
  final UserProfileRepository _profileRepo;
  bool _googleInitialized = false;

  @override
  Stream<User?> authStateChanges() => _auth.userChanges();

  @override
  User? get currentUser => _auth.currentUser;

  @override
  Future<UserCredential> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(fullName.trim());
        await _profileRepo.createUserProfileIfMissing(
          uid: user.uid,
          displayName: fullName.trim(),
          email: user.email ?? email.trim(),
        );
        await user.sendEmailVerification();
      }
      return credential;
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        await _profileRepo.createUserProfileIfMissing(
          uid: user.uid,
          displayName: user.displayName ?? _fallbackName(user.email),
          email: user.email ?? email.trim(),
          profileImage: user.photoURL,
        );
      }
      return credential;
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException('No signed-in user found.');
      }
      await user.sendEmailVerification();
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<bool> reloadAndCheckEmailVerified() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;
      await user.reload();
      return _auth.currentUser?.emailVerified ?? false;
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<UserCredential?> signInWithGoogle() async {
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

      final oauthCredential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential = await _auth.signInWithCredential(oauthCredential);
      final user = userCredential.user;
      if (user != null) {
        await _profileRepo.createUserProfileIfMissing(
          uid: user.uid,
          displayName:
              user.displayName ??
              googleUser.displayName ??
              _fallbackName(user.email),
          email: user.email ?? googleUser.email,
          profileImage: user.photoURL ?? googleUser.photoUrl,
        );
      }
      return userCredential;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw FirebaseErrorMapper.map(error);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<UserCredential?> signInWithApple() async {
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

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );

      final userCredential = await _auth.signInWithCredential(oauthCredential);
      final user = userCredential.user;
      if (user != null) {
        final given = appleCredential.givenName?.trim() ?? '';
        final family = appleCredential.familyName?.trim() ?? '';
        final fullName = '$given $family'.trim();
        if (fullName.isNotEmpty && (user.displayName?.isEmpty ?? true)) {
          await user.updateDisplayName(fullName);
        }

        await _profileRepo.createUserProfileIfMissing(
          uid: user.uid,
          displayName: fullName.isNotEmpty
              ? fullName
              : (user.displayName ?? _fallbackName(user.email)),
          email: user.email ?? appleCredential.email ?? '',
          profileImage: user.photoURL,
        );
      }
      return userCredential;
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        return null;
      }
      throw FirebaseErrorMapper.map(error);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    try {
      final user = _auth.currentUser;
      final email = user?.email;
      if (user == null || email == null) {
        throw const AuthException('No email/password session found.');
      }
      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> deleteCurrentAccount({String? password}) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException('No active user session found.');
      }

      if (password != null && password.isNotEmpty && user.email != null) {
        await reauthenticateWithPassword(password);
      }

      final uid = user.uid;
      await _profileRepo.deleteUserProfile(uid);
      await user.delete();
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (error) {
      throw FirebaseErrorMapper.map(error);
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
