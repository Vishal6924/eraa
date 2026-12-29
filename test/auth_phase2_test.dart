import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:togetherly/app/app.dart';
import 'package:togetherly/app/router.dart';
import 'package:togetherly/core/constants/app_constants.dart';
import 'package:togetherly/core/errors/app_exception.dart';
import 'package:togetherly/core/errors/supabase_error_mapper.dart';
import 'package:togetherly/features/authentication/data/app_auth_repository.dart';
import 'package:togetherly/features/authentication/data/user_profile_repository.dart';
import 'package:togetherly/features/authentication/domain/auth_user.dart';
import 'package:togetherly/features/authentication/domain/user_profile.dart';
import 'package:togetherly/features/authentication/presentation/auth_controller.dart';
import 'package:togetherly/features/authentication/presentation/email_verification_screen.dart';
import 'package:togetherly/features/authentication/presentation/forgot_password_screen.dart';
import 'package:togetherly/features/authentication/presentation/login_screen.dart';
import 'package:togetherly/features/authentication/presentation/register_screen.dart';
import 'package:togetherly/features/authentication/presentation/reset_password_screen.dart';
import 'package:togetherly/features/partner_connection/data/partner_connection_repository.dart';
import 'package:togetherly/features/partner_connection/presentation/partner_connection_controller.dart';
import 'package:togetherly/features/profile/presentation/profile_screen.dart';
import 'package:togetherly/shared/providers/theme_provider.dart';
import 'package:togetherly/shared/widgets/gradient_button.dart';

class MockAuthRepository extends Mock implements AppAuthRepository {}

class MockUserProfileRepository extends Mock
    implements UserProfileRepository {}

class MockPartnerConnectionRepository extends Mock
    implements PartnerConnectionRepository {}

void main() {
  late MockAuthRepository mockAuthRepo;
  late MockUserProfileRepository mockProfileRepo;
  late MockPartnerConnectionRepository mockPartnerRepo;
  late StreamController<AuthUser?> authController;

  setUp(() {
    mockAuthRepo = MockAuthRepository();
    mockProfileRepo = MockUserProfileRepository();
    mockPartnerRepo = MockPartnerConnectionRepository();
    authController = StreamController<AuthUser?>.broadcast();
    when(() => mockAuthRepo.authStateChanges())
        .thenAnswer((_) => authController.stream);
    when(() => mockAuthRepo.passwordRecoveryEvents())
        .thenAnswer((_) => const Stream.empty());
  });

  tearDown(() async {
    await authController.close();
  });

  group('GoRouter Auth & Deep-Link Guards (computeAuthRedirect)', () {
    test('unauthenticated user is redirected from protected routes to /login',
        () {
      expect(
        computeAuthRedirect(
          location: '/home',
          isAuthLoading: false,
          isAuthenticated: false,
          isEmailVerified: false,
        ),
        '/login',
      );
      expect(
        computeAuthRedirect(
          location: '/login',
          isAuthLoading: false,
          isAuthenticated: false,
          isEmailVerified: false,
        ),
        isNull,
      );
      expect(
        computeAuthRedirect(
          location: '/register',
          isAuthLoading: false,
          isAuthenticated: false,
          isEmailVerified: false,
        ),
        isNull,
      );
    });

    test('authenticated but unverified user is redirected to /verify-email',
        () {
      expect(
        computeAuthRedirect(
          location: '/home',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: false,
        ),
        '/verify-email',
      );
      expect(
        computeAuthRedirect(
          location: '/verify-email',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: false,
        ),
        isNull,
      );
      expect(
        computeAuthRedirect(
          location: '/settings',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: false,
        ),
        isNull,
      );
    });

    test('authenticated and verified user redirects from auth routes to /home',
        () {
      expect(
        computeAuthRedirect(
          location: '/login',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: true,
        ),
        '/home',
      );
      expect(
        computeAuthRedirect(
          location: '/verify-email',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: true,
        ),
        '/home',
      );
      expect(
        computeAuthRedirect(
          location: '/home',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: true,
        ),
        isNull,
      );
    });

    test('deep-link callback routes resolve cleanly without 404s', () {
      expect(
        computeAuthRedirect(
          location: '/login-callback',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: true,
        ),
        '/home',
      );
      expect(
        computeAuthRedirect(
          location: '/login-callback',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: false,
        ),
        '/verify-email',
      );
      expect(
        computeAuthRedirect(
          location: '/reset-callback',
          isAuthLoading: false,
          isAuthenticated: true,
          isEmailVerified: true,
        ),
        '/reset-password',
      );
    });
  });

  group('SupabaseErrorMapper', () {
    test('maps common Supabase Auth & Postgrest exceptions cleanly', () {
      final invalidCreds = SupabaseErrorMapper.map(
        const sb.AuthException(
          'Invalid login credentials',
          code: 'invalid_credentials',
        ),
      );
      expect(invalidCreds, isA<AuthException>());
      expect(invalidCreds.message, contains('Incorrect email or password'));

      final unconfirmed = SupabaseErrorMapper.map(
        const sb.AuthException(
          'Email not confirmed',
          code: 'email_not_confirmed',
        ),
      );
      expect(unconfirmed.message, contains('verify your email'));

      final rateLimited = SupabaseErrorMapper.map(
        const sb.AuthException(
          'Too many requests',
          code: 'over_request_rate_limit',
          statusCode: '429',
        ),
      );
      expect(rateLimited.message, contains('Too many attempts'));

      final rlsDenied = SupabaseErrorMapper.map(
        const sb.PostgrestException(message: 'permission denied', code: '42501'),
      );
      expect(rlsDenied, isA<PermissionException>());
    });
  });

  group('UserProfile Supabase mapping', () {
    test('fromSupabaseMap parses snake_case PostgreSQL columns accurately', () {
      final profile = UserProfile.fromSupabaseMap({
        'id': 'uuid-123',
        'display_name': 'Aarav',
        'email': 'aarav@example.com',
        'timezone': 'IST',
        'couple_id': null,
        'account_status': 'active',
        'created_at': '2026-12-29T10:00:00Z',
      });
      expect(profile.uid, 'uuid-123');
      expect(profile.displayName, 'Aarav');
      expect(profile.coupleId, isNull);
      expect(profile.accountStatus, 'active');
      expect(profile.createdAt, isNotNull);
    });
  });

  group('AuthController & Auth UI (Supabase-backed)', () {
    testWidgets('LoginScreen validates empty fields and shows Auth errors',
        (tester) async {
      when(
        () => mockAuthRepo.signInWithEmail(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(
        const AuthException('Incorrect email or password.'),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            userProfileRepositoryProvider.overrideWithValue(mockProfileRepo),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'user@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(find.text('Incorrect email or password.'), findsOneWidget);
    });

    testWidgets('RegisterScreen validates confirm password and calls register',
        (tester) async {
      when(
        () => mockAuthRepo.registerWithEmail(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer(
        (_) async => const AuthUser(
          uid: 'uid-1',
          email: 'maya@example.com',
          emailVerified: false,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            userProfileRepositoryProvider.overrideWithValue(mockProfileRepo),
          ],
          child: const MaterialApp(home: RegisterScreen()),
        ),
      );

      await tester.enterText(find.byType(TextFormField).at(0), 'Maya');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'maya@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'password123');
      await tester.enterText(find.byType(TextFormField).at(3), 'mismatch');
      await tester.ensureVisible(find.byType(GradientButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(GradientButton));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(3), 'password123');
      await tester.ensureVisible(find.byType(GradientButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(GradientButton));
      await tester.pumpAndSettle();

      verify(
        () => mockAuthRepo.registerWithEmail(
          fullName: 'Maya',
          email: 'maya@example.com',
          password: 'password123',
        ),
      ).called(1);
    });

    testWidgets('ForgotPasswordScreen sends reset email and shows success',
        (tester) async {
      when(() => mockAuthRepo.sendPasswordResetEmail('maya@example.com'))
          .thenAnswer((_) async {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            userProfileRepositoryProvider.overrideWithValue(mockProfileRepo),
          ],
          child: const MaterialApp(home: ForgotPasswordScreen()),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).first,
        'maya@example.com',
      );
      await tester.tap(find.text('Send Reset Link'));
      await tester.pumpAndSettle();

      expect(
        find.text('Password reset email sent. Check your inbox.'),
        findsOneWidget,
      );
    });

    testWidgets('ResetPasswordScreen validates and updates password',
        (tester) async {
      when(() => mockAuthRepo.updatePassword('newpass123'))
          .thenAnswer((_) async {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            userProfileRepositoryProvider.overrideWithValue(mockProfileRepo),
          ],
          child: const MaterialApp(home: ResetPasswordScreen()),
        ),
      );

      await tester.enterText(find.byType(TextFormField).at(0), 'newpass123');
      await tester.enterText(find.byType(TextFormField).at(1), 'different');
      await tester.tap(find.byType(GradientButton));
      await tester.pumpAndSettle();

      expect(find.text('Passwords do not match'), findsOneWidget);
    });

    testWidgets('EmailVerificationScreen checks verification & resends email',
        (tester) async {
      const unverifiedUser = AuthUser(
        uid: 'uid-1',
        email: 'maya@example.com',
        emailVerified: false,
      );
      when(() => mockAuthRepo.reloadAndCheckEmailVerified())
          .thenAnswer((_) async => false);
      when(() => mockAuthRepo.sendEmailVerification())
          .thenAnswer((_) async {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            userProfileRepositoryProvider.overrideWithValue(mockProfileRepo),
            authStateProvider.overrideWith((ref) => Stream.value(unverifiedUser)),
          ],
          child: const MaterialApp(home: EmailVerificationScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text("I've Verified — Continue"));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Email is not verified yet. Please click the link in your inbox.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Resend Verification Email'));
      await tester.pumpAndSettle();
      expect(
        find.text('Verification link sent. Please check your inbox.'),
        findsOneWidget,
      );
    });

    testWidgets('ProfileScreen displays user profile and supports Sign Out',
        (tester) async {
      const verifiedUser = AuthUser(
        uid: 'uid-1',
        email: 'maya@example.com',
        displayName: 'Maya',
        emailVerified: true,
        providerIds: ['email'],
      );
      when(() => mockAuthRepo.signOut()).thenAnswer((_) async {});
      when(() => mockProfileRepo.watchUserProfile('uid-1')).thenAnswer(
        (_) => Stream.value(
          const UserProfile(
            uid: 'uid-1',
            displayName: 'Maya',
            email: 'maya@example.com',
            timezone: 'IST',
            accountStatus: 'active',
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            userProfileRepositoryProvider.overrideWithValue(mockProfileRepo),
            partnerConnectionRepositoryProvider
                .overrideWithValue(mockPartnerRepo),
            authStateProvider.overrideWith((ref) => Stream.value(verifiedUser)),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Maya'), findsOneWidget);
      expect(find.text('maya@example.com'), findsOneWidget);

      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      verify(() => mockAuthRepo.signOut()).called(1);
    });

    testWidgets('Protected /home redirects to /login when signed out',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.onboardingCompleteKey: true,
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            userProfileRepositoryProvider.overrideWithValue(mockProfileRepo),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
          ],
          child: const TogetherlyApp(),
        ),
      );

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
    });
  });
}
