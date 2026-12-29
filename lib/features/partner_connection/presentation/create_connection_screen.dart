import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/togetherly_logo.dart';
import 'partner_connection_controller.dart';

/// Hub for establishing a private couple connection or continuing personally.
class CreateConnectionScreen extends ConsumerWidget {
  const CreateConnectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outgoing = ref.watch(outgoingPendingInvitationProvider).valueOrNull;
    final incoming = ref.watch(incomingPendingInvitationProvider).valueOrNull;
    final action = ref.watch(partnerConnectionControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Partner Connection')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          children: [
            const Center(child: TogetherlyLogo(size: 64)),
            const SizedBox(height: AppConstants.spacingMd),
            Text(
              'Connect Two Lives',
              textAlign: TextAlign.center,
              style: context.textTheme.headlineLarge,
            ),
            const SizedBox(height: AppConstants.spacingXs),
            Text(
              'Create a private workspace with your partner. Both of you must explicitly approve the connection.',
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppConstants.spacingLg),
            if (incoming != null) ...[
              AppCard(
                gradient: LinearGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.14),
                    AppColors.accent.withValues(alpha: 0.14),
                  ],
                ),
                onTap: () => context.push('/partner/incoming-request'),
                child: Row(
                  children: [
                    const Icon(
                      Icons.mark_email_unread_outlined,
                      color: AppColors.primary,
                      size: 32,
                    ),
                    const SizedBox(width: AppConstants.spacingMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Incoming Connection Request',
                            style: context.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tap to review and accept or decline.',
                            style: context.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.spacingMd),
            ],
            if (outgoing != null) ...[
              AppCard(
                onTap: () => context.push('/partner/invite'),
                child: Row(
                  children: [
                    const Icon(
                      Icons.hourglass_top_rounded,
                      color: AppColors.secondaryDark,
                      size: 32,
                    ),
                    const SizedBox(width: AppConstants.spacingMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pending Invitation Active',
                            style: context.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'View invitation status or cancel it.',
                            style: context.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.spacingMd),
            ],
            GradientButton(
              label: outgoing != null
                  ? 'View Pending Invitation'
                  : 'Generate Invitation Code',
              icon: Icons.favorite_outline_rounded,
              isLoading: action.isLoading,
              onPressed: action.isLoading
                  ? null
                  : () => context.push('/partner/invite'),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            OutlinedButton.icon(
              onPressed: action.isLoading
                  ? null
                  : () => context.push('/partner/enter-code'),
              icon: const Icon(Icons.vpn_key_outlined),
              label: const Text('Enter Partner Invitation Code'),
            ),
            const SizedBox(height: AppConstants.spacingLg),
            TextButton(
              onPressed: () => context.go('/home'),
              child: const Text('Continue to Personal Workspace for Now'),
            ),
          ],
        ),
      ),
    );
  }
}
