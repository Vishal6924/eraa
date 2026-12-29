# Togetherly — Architecture

Togetherly follows a **feature-first clean architecture** with Riverpod for dependency injection and state management, and GoRouter for declarative navigation.

## Directory Structure

```text
lib/
  main.dart
  app/
    app.dart                  # Root MaterialApp.router wired to ThemeMode & GoRouter
    router.dart               # GoRouter routes & StatefulShellRoute (5 tabs)
    theme/
      app_colors.dart         # Light/Dark romantic pastel palette & gradients
      app_typography.dart     # Material 3 typography hierarchy
      app_theme.dart          # Light & Dark ThemeData
  core/
    constants/                # AppConstants (spacing, radii, keys, durations)
    errors/                   # Sealed AppException hierarchy
    extensions/               # BuildContext theme/snackbar helpers
  features/
    splash/
    onboarding/
    authentication/
    dashboard/
    routines/
    location/
    partner_care/
    profile/
    settings/
  shared/
    providers/                # SharedPreferences & ThemeModeNotifier
    widgets/                  # AppShell, TogetherlyLogo, AppCard, GradientButton
```

## Navigation Structure

- `/splash` -> `/onboarding` (first launch) or `/login` (subsequent launches)
- `/login`, `/register`, `/forgot-password`
- `StatefulShellRoute.indexedStack` (5 bottom tabs):
  - `/home` (Dashboard)
  - `/routines` (Routines & Alarms)
  - `/location` (Mutual Location Sharing)
  - `/care` (Partner Care & Shared Calendar)
  - `/profile` (Profile)
- `/settings`, `/about` (pushed over root navigator)
