import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/app_constants.dart';
import '../features/alarms/domain/smart_alarm.dart';
import '../features/alarms/presentation/create_edit_alarm_screen.dart';
import '../features/authentication/presentation/auth_controller.dart';
import '../features/authentication/presentation/email_verification_screen.dart';
import '../features/authentication/presentation/forgot_password_screen.dart';
import '../features/authentication/presentation/login_screen.dart';
import '../features/authentication/presentation/register_screen.dart';
import '../features/authentication/presentation/reset_password_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/location/presentation/camera_assistance_screen.dart';
import '../features/location/presentation/find_my_phone_screen.dart';
import '../features/location/presentation/location_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/partner_care/presentation/partner_care_screen.dart';
import '../features/partner_connection/presentation/connection_accepted_screen.dart';
import '../features/partner_connection/presentation/create_connection_screen.dart';
import '../features/partner_connection/presentation/disconnect_confirmation_screen.dart';
import '../features/partner_connection/presentation/enter_invitation_code_screen.dart';
import '../features/partner_connection/presentation/incoming_request_screen.dart';
import '../features/partner_connection/presentation/invitation_code_screen.dart';
import '../features/partner_connection/presentation/partner_profile_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/routines/domain/routine.dart';
import '../features/routines/presentation/create_edit_routine_screen.dart';
import '../features/routines/presentation/routines_screen.dart';
import '../features/settings/presentation/about_screen.dart';
import '../features/settings/presentation/privacy_controls_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/shared_calendar/presentation/shared_calendar_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../shared/providers/theme_provider.dart';
import '../shared/widgets/app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Pure redirect calculation for authentication, verification & deep-link guards.
String? computeAuthRedirect({
  required String location,
  required bool isAuthLoading,
  required bool isAuthenticated,
  required bool isEmailVerified,
}) {
  if (location == '/splash' || isAuthLoading) {
    return null;
  }

  if (location == '/reset-callback') {
    return isAuthenticated ? '/reset-password' : '/login';
  }

  if (location == '/login-callback') {
    if (!isAuthenticated) return '/login';
    return isEmailVerified ? '/home' : '/verify-email';
  }

  final isPublicAuthRoute =
      location == '/onboarding' ||
      location == '/login' ||
      location == '/register' ||
      location == '/forgot-password';

  if (!isAuthenticated) {
    return isPublicAuthRoute ? null : '/login';
  }

  if (location == '/reset-password') {
    return null;
  }

  if (!isEmailVerified) {
    if (location == '/verify-email' ||
        location == '/settings' ||
        location == '/about') {
      return null;
    }
    return '/verify-email';
  }

  if (isPublicAuthRoute || location == '/verify-email') {
    return '/home';
  }

  return null;
}

class _AuthRouterRefreshNotifier extends ChangeNotifier {
  _AuthRouterRefreshNotifier(Ref ref) {
    ref.listen(authStateProvider, (_, _) => notifyListeners());
    ref.listen(passwordRecoveryProvider, (_, next) {
      if (next.valueOrNull == true) {
        pendingPasswordRecovery = true;
        notifyListeners();
      }
    });
  }

  bool pendingPasswordRecovery = false;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AuthRouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      if (refreshNotifier.pendingPasswordRecovery) {
        refreshNotifier.pendingPasswordRecovery = false;
        return '/reset-password';
      }

      final authAsync = ref.read(authStateProvider);
      final user = authAsync.valueOrNull;
      return computeAuthRedirect(
        location: state.matchedLocation,
        isAuthLoading: authAsync.isLoading,
        isAuthenticated: user != null,
        isEmailVerified: user?.emailVerified ?? false,
      );
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: '/login-callback',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/reset-callback',
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => const EmailVerificationScreen(),
      ),
      GoRoute(
        path: '/partner/connect',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CreateConnectionScreen(),
      ),
      GoRoute(
        path: '/partner/invite',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const InvitationCodeScreen(),
      ),
      GoRoute(
        path: '/partner/enter-code',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const EnterInvitationCodeScreen(),
      ),
      GoRoute(
        path: '/partner/incoming-request',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const IncomingRequestScreen(),
      ),
      GoRoute(
        path: '/partner/accepted',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ConnectionAcceptedScreen(),
      ),
      GoRoute(
        path: '/partner/profile',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PartnerProfileScreen(),
      ),
      GoRoute(
        path: '/partner/disconnect',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DisconnectConfirmationScreen(),
      ),
      GoRoute(
        path: '/routines/edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => CreateEditRoutineScreen(
          existing: state.extra as PersonalRoutine?,
        ),
      ),
      GoRoute(
        path: '/alarms/edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => CreateEditAlarmScreen(
          existing: state.extra as SmartAlarm?,
        ),
      ),
      GoRoute(
        path: '/location/find-phone',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const FindMyPhoneScreen(),
      ),
      GoRoute(
        path: '/location/camera',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CameraAssistanceScreen(),
      ),
      GoRoute(
        path: '/care/calendar',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SharedCalendarScreen(),
      ),
      GoRoute(
        path: '/privacy',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PrivacyControlsScreen(),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/about',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AboutScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/routines',
                builder: (context, state) => const RoutinesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/location',
                builder: (context, state) => const LocationScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/care',
                builder: (context, state) => const PartnerCareScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Resolves the initial post-splash route based on onboarding & auth state.
String resolveInitialRoute(WidgetRef ref) {
  final prefs = ref.read(sharedPreferencesProvider);
  final onboardingDone =
      prefs.getBool(AppConstants.onboardingCompleteKey) ?? false;
  if (!onboardingDone) return '/onboarding';

  final user = ref.read(authStateProvider).valueOrNull;
  if (user == null) return '/login';
  if (!user.emailVerified) return '/verify-email';
  return '/home';
}
