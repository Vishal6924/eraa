import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/togetherly_logo.dart';
import 'partner_connection_controller.dart';

/// Celebratory confirmation screen after a couple connection is accepted.
class ConnectionAcceptedScreen extends ConsumerWidget {
  const ConnectionAcceptedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner = ref.watch(partnerProfileProvider).valueOrNull;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const TogetherlyLogo(size: 88),
              const SizedBox(height: AppConstants.spacingLg),
              Container(
                padding: const EdgeInsets.all(AppConstants.spacingMd),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 40,
                  color: AppColors.secondaryDark,
                ),
              ),
              const SizedBox(height: AppConstants.spacingLg),
              Text(
                'You Are Connected!',
                style: context.textTheme.displayMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Text(
                partner != null
                    ? 'You and ${partner.displayName} now share a private Togetherly space.'
                    : 'Your private Togetherly couple space is ready.',
                style: context.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.spacingXl),
              GradientButton(
                label: 'Go to Couple Dashboard',
                onPressed: () => context.go('/home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
