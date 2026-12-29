import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/theme/app_colors.dart';
import 'app/theme/app_theme.dart';
import 'core/constants/app_constants.dart';
import 'core/services/notification_service.dart';
import 'core/services/supabase_service.dart';
import 'shared/providers/theme_provider.dart';
import 'shared/widgets/gradient_button.dart';
import 'shared/widgets/togetherly_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _bootstrapAndRun();
}

Future<void> _bootstrapAndRun() async {
  try {
    await SupabaseService.initialize();
    await NotificationService.instance.initialize();
    final prefs = await SharedPreferences.getInstance();

    runApp(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const TogetherlyApp(),
      ),
    );
  } catch (error) {
    runApp(
      BackendInitErrorApp(
        onRetry: _bootstrapAndRun,
      ),
    );
  }
}

/// Fallback application displayed if backend initialization fails.
class BackendInitErrorApp extends StatelessWidget {
  const BackendInitErrorApp({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.spacingLg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const TogetherlyLogo(size: 72),
                    const SizedBox(height: AppConstants.spacingLg),
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 48,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                    Text(
                      'Unable to Connect',
                      style: Theme.of(context).textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    Text(
                      'Togetherly could not initialize its backend services. Please check your configuration and connection and try again.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppConstants.spacingLg),
                    GradientButton(label: 'Retry', onPressed: onRetry),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
