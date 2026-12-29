import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/togetherly_logo.dart';
import 'auth_controller.dart';

/// Email verification gate shown to signed-in users whose email is not yet verified.
class EmailVerificationScreen extends ConsumerWidget {
  const EmailVerificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final authAction = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Verify Your Email')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.spacingLg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: TogetherlyLogo(size: 64)),
                  const SizedBox(height: AppConstants.spacingLg),
                  AppCard(
                    child: Column(
                      children: [
                        const Icon(
                          Icons.mark_email_read_outlined,
                          size: 48,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: AppConstants.spacingMd),
                        Text(
                          'Check your inbox',
                          style: context.textTheme.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppConstants.spacingSm),
                        Text(
                          'We sent a verification link to ${user?.email ?? 'your email'}. Open the link to verify your account before entering Togetherly.',
                          style: context.textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppConstants.spacingMd),
                  if (authAction.errorMessage != null) ...[
                    Text(
                      authAction.errorMessage!,
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                  ],
                  if (authAction.successMessage != null) ...[
                    Text(
                      authAction.successMessage!,
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                  ],
                  GradientButton(
                    label: "I've Verified — Continue",
                    isLoading: authAction.isLoading,
                    onPressed: authAction.isLoading
                        ? null
                        : () => ref
                              .read(authControllerProvider.notifier)
                              .checkEmailVerified(),
                  ),
                  const SizedBox(height: AppConstants.spacingSm),
                  OutlinedButton(
                    onPressed: authAction.isLoading
                        ? null
                        : () => ref
                              .read(authControllerProvider.notifier)
                              .resendVerificationEmail(),
                    child: const Text('Resend Verification Email'),
                  ),
                  const SizedBox(height: AppConstants.spacingSm),
                  TextButton(
                    onPressed: authAction.isLoading
                        ? null
                        : () =>
                              ref.read(authControllerProvider.notifier).signOut(),
                    child: const Text('Sign Out / Use Another Email'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
