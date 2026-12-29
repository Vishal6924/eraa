import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../core/errors/app_exception.dart';
import '../../../core/services/supabase_service.dart';
import '../data/app_auth_repository.dart';
import '../data/supabase_auth_repository.dart';
import '../data/supabase_user_profile_repository.dart';
import '../data/user_profile_repository.dart';
import '../domain/auth_user.dart';
import '../domain/user_profile.dart';

// Retained temporarily until Stage 3 migrates partner_connection off Firestore.
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final supabaseClientProvider = Provider<sb.SupabaseClient>((ref) {
  return SupabaseService.client;
});

final userProfileRepositoryProvider = Provider<UserProfileRepository>((ref) {
  return SupabaseUserProfileRepository(ref.watch(supabaseClientProvider));
});

final authRepositoryProvider = Provider<AppAuthRepository>((ref) {
  return SupabaseAuthRepository(
    supabaseClient: ref.watch(supabaseClientProvider),
    profileRepository: ref.watch(userProfileRepositoryProvider),
  );
});

/// Streams the current authenticated [AuthUser] from Supabase Auth.
final authStateProvider = StreamProvider<AuthUser?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

/// Emits true when a Supabase password-recovery deep link is opened.
final passwordRecoveryProvider = StreamProvider<bool>((ref) {
  return ref.watch(authRepositoryProvider).passwordRecoveryEvents();
});

/// Streams the current user's PostgreSQL profile row (`public.profiles`).
final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final authState = ref.watch(authStateProvider);
  final user = authState.valueOrNull;
  if (user == null) {
    return Stream.value(null);
  }
  return ref.watch(userProfileRepositoryProvider).watchUserProfile(user.uid);
});

class AuthActionState {
  const AuthActionState({
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
  });

  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;

  AuthActionState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? successMessage,
  }) {
    return AuthActionState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthActionState>((ref) {
      return AuthController(
        authRepository: ref.watch(authRepositoryProvider),
        profileRepository: ref.watch(userProfileRepositoryProvider),
      );
    });

class AuthController extends StateNotifier<AuthActionState> {
  AuthController({
    required AppAuthRepository authRepository,
    required UserProfileRepository profileRepository,
  }) : _authRepo = authRepository,
       _profileRepo = profileRepository,
       super(const AuthActionState());

  final AppAuthRepository _authRepo;
  final UserProfileRepository _profileRepo;

  void clearMessages() {
    state = const AuthActionState();
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    return _runAction(() async {
      await _authRepo.registerWithEmail(
        fullName: fullName,
        email: email,
        password: password,
      );
      state = const AuthActionState(
        successMessage: 'Verification email sent. Please check your inbox.',
      );
    });
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _runAction(() async {
      await _authRepo.signInWithEmail(email: email, password: password);
      state = const AuthActionState();
    });
  }

  Future<bool> signInWithGoogle() async {
    return _runAction(() async {
      final result = await _authRepo.signInWithGoogle();
      if (result == null) {
        state = const AuthActionState();
        return;
      }
      state = const AuthActionState();
    });
  }

  Future<bool> signInWithApple() async {
    return _runAction(() async {
      final result = await _authRepo.signInWithApple();
      if (result == null) {
        state = const AuthActionState();
        return;
      }
      state = const AuthActionState();
    });
  }

  Future<bool> sendPasswordReset(String email) async {
    return _runAction(() async {
      await _authRepo.sendPasswordResetEmail(email);
      state = const AuthActionState(
        successMessage: 'Password reset email sent. Check your inbox.',
      );
    });
  }

  Future<bool> updatePassword(String newPassword) async {
    return _runAction(() async {
      await _authRepo.updatePassword(newPassword);
      state = const AuthActionState(
        successMessage: 'Your password has been updated.',
      );
    });
  }

  Future<bool> resendVerificationEmail() async {
    return _runAction(() async {
      await _authRepo.sendEmailVerification();
      state = const AuthActionState(
        successMessage: 'Verification link sent. Please check your inbox.',
      );
    });
  }

  Future<bool> checkEmailVerified() async {
    state = const AuthActionState(isLoading: true);
    try {
      final verified = await _authRepo.reloadAndCheckEmailVerified();
      state = verified
          ? const AuthActionState(successMessage: 'Email verified!')
          : const AuthActionState(
              errorMessage:
                  'Email is not verified yet. Please click the link in your inbox.',
            );
      return verified;
    } on AppException catch (error) {
      state = AuthActionState(errorMessage: error.message);
      return false;
    }
  }

  Future<bool> updateProfile({
    required String uid,
    String? displayName,
    String? timezone,
  }) async {
    return _runAction(() async {
      await _profileRepo.updateUserProfile(
        uid: uid,
        displayName: displayName,
        timezone: timezone,
      );
      if (displayName != null) {
        await _authRepo.updateDisplayName(displayName);
      }
      state = const AuthActionState(successMessage: 'Profile updated.');
    });
  }

  Future<bool> signOut() async {
    return _runAction(() async {
      await _authRepo.signOut();
      state = const AuthActionState();
    });
  }

  Future<bool> deleteAccount({String? password}) async {
    return _runAction(() async {
      await _authRepo.deleteCurrentAccount(password: password);
      state = const AuthActionState();
    });
  }

  Future<bool> _runAction(Future<void> Function() action) async {
    state = const AuthActionState(isLoading: true);
    try {
      await action();
      return true;
    } on AppException catch (error) {
      state = AuthActionState(errorMessage: error.message);
      return false;
    } catch (_) {
      state = const AuthActionState(
        errorMessage: 'An unexpected error occurred. Please try again.',
      );
      return false;
    }
  }
}
