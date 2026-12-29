/// Application-wide constants for Togetherly.
abstract final class AppConstants {
  static const String appName = 'Togetherly';
  static const String tagline = 'Two lives. One caring connection.';
  static const String appVersion = '1.0.0';
  static const String deepLinkScheme = 'com.example.togetherly';

  // SharedPreferences keys
  static const String themeModeKey = 'togetherly_theme_mode';
  static const String onboardingCompleteKey = 'togetherly_onboarding_complete';

  // Layout & spacing
  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;
  static const double spacingXxl = 48.0;

  // Border radii
  static const double radiusSm = 10.0;
  static const double radiusMd = 16.0;
  static const double radiusLg = 24.0;
  static const double radiusPill = 999.0;

  // Animation durations
  static const Duration animFast = Duration(milliseconds: 200);
  static const Duration animMedium = Duration(milliseconds: 350);
  static const Duration animSlow = Duration(milliseconds: 600);
}
