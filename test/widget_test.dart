import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:togetherly/app/app.dart';
import 'package:togetherly/app/theme/app_colors.dart';
import 'package:togetherly/app/theme/app_theme.dart';
import 'package:togetherly/core/constants/app_constants.dart';
import 'package:togetherly/features/alarms/data/alarms_repository.dart';
import 'package:togetherly/features/authentication/data/app_auth_repository.dart';
import 'package:togetherly/features/authentication/data/user_profile_repository.dart';
import 'package:togetherly/features/authentication/domain/auth_user.dart';
import 'package:togetherly/features/authentication/domain/user_profile.dart';
import 'package:togetherly/features/authentication/presentation/auth_controller.dart';
import 'package:togetherly/features/location/data/location_repository.dart';
import 'package:togetherly/features/location/presentation/location_controller.dart';
import 'package:togetherly/features/partner_care/data/care_calendar_privacy_repository.dart';
import 'package:togetherly/features/partner_care/presentation/care_controller.dart';
import 'package:togetherly/features/partner_connection/data/partner_connection_repository.dart';
import 'package:togetherly/features/partner_connection/presentation/partner_connection_controller.dart';
import 'package:togetherly/features/routines/data/routines_repository.dart';
import 'package:togetherly/features/routines/presentation/routines_controller.dart';
import 'package:togetherly/features/settings/presentation/settings_screen.dart';
import 'package:togetherly/shared/providers/theme_provider.dart';

class _MockAuthRepository extends Mock implements AppAuthRepository {}

class _MockUserProfileRepository extends Mock
    implements UserProfileRepository {}

class _MockPartnerConnectionRepository extends Mock
    implements PartnerConnectionRepository {}

class _MockRoutinesRepository extends Mock implements RoutinesRepository {}

class _MockAlarmsRepository extends Mock implements AlarmsRepository {}

class _MockLocationRepository extends Mock implements LocationRepository {}

class _MockCareRepository extends Mock
    implements CareCalendarPrivacyRepository {}

void main() {
  group('Phase 1 & Stage 2: Theme, Branding & Auth-Guarded Navigation', () {
    test('AppTheme light and dark configure expected brand colors', () {
      expect(AppTheme.light.colorScheme.primary, AppColors.primary);
      expect(
        AppTheme.light.scaffoldBackgroundColor,
        AppColors.backgroundLight,
      );
      expect(AppTheme.dark.colorScheme.primary, AppColors.primary);
      expect(AppTheme.dark.scaffoldBackgroundColor, AppColors.backgroundDark);
    });

    testWidgets('TogetherlyApp boots to SplashScreen and navigates to Onboarding',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final mockAuthRepo = _MockAuthRepository();
      when(() => mockAuthRepo.passwordRecoveryEvents())
          .thenAnswer((_) => const Stream.empty());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
          ],
          child: const TogetherlyApp(),
        ),
      );

      expect(find.text(AppConstants.appName), findsOneWidget);
      expect(find.text(AppConstants.tagline), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();

      expect(find.text('Shared Daily Routines'), findsOneWidget);
    });

    testWidgets('Onboarding Skip navigates to Login and persists completion',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final mockAuthRepo = _MockAuthRepository();
      final mockProfileRepo = _MockUserProfileRepository();
      when(() => mockAuthRepo.passwordRecoveryEvents())
          .thenAnswer((_) => const Stream.empty());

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

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(prefs.getBool(AppConstants.onboardingCompleteKey), isTrue);
    });

    testWidgets('Authenticated verified user sees all 5 bottom navigation tabs',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.onboardingCompleteKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final mockAuthRepo = _MockAuthRepository();
      final mockProfileRepo = _MockUserProfileRepository();
      final mockPartnerRepo = _MockPartnerConnectionRepository();
      final mockRoutinesRepo = _MockRoutinesRepository();
      final mockAlarmsRepo = _MockAlarmsRepository();
      final mockLocationRepo = _MockLocationRepository();
      final mockCareRepo = _MockCareRepository();

      when(() => mockAuthRepo.passwordRecoveryEvents())
          .thenAnswer((_) => const Stream.empty());
      when(() => mockPartnerRepo.watchOutgoingPendingInvitation('uid-1'))
          .thenAnswer((_) => Stream.value(null));
      when(() => mockPartnerRepo.watchIncomingPendingInvitation('uid-1'))
          .thenAnswer((_) => Stream.value(null));
      when(() => mockRoutinesRepo.watchMyRoutines('uid-1'))
          .thenAnswer((_) => Stream.value(const []));
      when(() => mockRoutinesRepo.watchUserCompletions('uid-1'))
          .thenAnswer((_) => Stream.value(const []));
      when(() => mockRoutinesRepo.watchSharingSettings('uid-1'))
          .thenAnswer((_) => Stream.value(null));
      when(() => mockAlarmsRepo.watchMyAlarms('uid-1'))
          .thenAnswer((_) => Stream.value(const []));
      when(() => mockLocationRepo.watchSession('uid-1'))
          .thenAnswer((_) => Stream.value(null));
      when(() => mockLocationRepo.watchLatestLocation('uid-1'))
          .thenAnswer((_) => Stream.value(null));
      when(() => mockCareRepo.watchConsentRecords('uid-1'))
          .thenAnswer((_) => Stream.value(null));

      const verifiedUser = AuthUser(
        uid: 'uid-1',
        email: 'maya@example.com',
        displayName: 'Maya',
        emailVerified: true,
        providerIds: ['email'],
      );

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
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            userProfileRepositoryProvider.overrideWithValue(mockProfileRepo),
            partnerConnectionRepositoryProvider
                .overrideWithValue(mockPartnerRepo),
            routinesRepositoryProvider.overrideWithValue(mockRoutinesRepo),
            alarmsRepositoryProvider.overrideWithValue(mockAlarmsRepo),
            locationRepositoryProvider.overrideWithValue(mockLocationRepo),
            careRepositoryProvider.overrideWithValue(mockCareRepo),
            authStateProvider.overrideWith((ref) => Stream.value(verifiedUser)),
          ],
          child: const TogetherlyApp(),
        ),
      );

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();

      final navBar = find.byType(NavigationBar);
      expect(find.text('Togetherly Daily Overview'), findsOneWidget);
      expect(
        find.descendant(of: navBar, matching: find.text('Home')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('Routine')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('Location')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('Care')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('Profile')),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Routine')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Routines & Alarms'), findsOneWidget);

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Location')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Location Sharing'), findsOneWidget);

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Care')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Partner Care'), findsOneWidget);

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Profile')),
      );
      await tester.pumpAndSettle();
      expect(find.text('About Togetherly'), findsOneWidget);
    });

    testWidgets('SettingsScreen updates and persists ThemeMode',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(prefs.getString(AppConstants.themeModeKey), 'dark');
    });
  });
}
