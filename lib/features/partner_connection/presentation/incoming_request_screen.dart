import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import 'partner_connection_controller.dart';

/// Explicit approval screen where the invitation receiver accepts or rejects.
class IncomingRequestScreen extends ConsumerWidget {
  const IncomingRequestScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incoming = ref.watch(incomingPendingInvitationProvider).valueOrNull;
    final action = ref.watch(partnerConnectionControllerProvider);
    final invitation = action.latestClaimedInvitation ?? incoming;

    return Scaffold(
      appBar: AppBar(title: const Text('Connection Request')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: invitation == null
              ? Center(
                  child: Text(
                    'No pending connection request found.',
                    style: context.textTheme.bodyLarge,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Column(
                        children: [
                          const Icon(
                            Icons.favorite_rounded,
                            size: 48,
                            color: AppColors.primary,
                          ),
                          const SizedBox(height: AppConstants.spacingMd),
                          Text(
                            invitation.senderDisplayName ??
                                'Partner Connection Request',
                            style: context.textTheme.headlineMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppConstants.spacingSm),
                          Text(
                            'Accepting creates a private shared Togetherly workspace for the two of you.',
                            style: context.textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppConstants.spacingSm),
                          Text(
                            'Expires: ${DateFormat('MMM d, h:mm a').format(invitation.expiresAt)}',
                            style: context.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (action.errorMessage != null) ...[
                      const SizedBox(height: AppConstants.spacingMd),
                      Text(
                        action.errorMessage!,
                        textAlign: TextAlign.center,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ],
                    const Spacer(),
                    GradientButton(
                      label: 'Accept Connection',
                      isLoading: action.isLoading,
                      onPressed: action.isLoading
                          ? null
                          : () async {
                              final ok = await ref
                                  .read(
                                    partnerConnectionControllerProvider
                                        .notifier,
                                  )
                                  .acceptInvitation(invitation.invitationId);
                              if (ok && context.mounted) {
                                context.go('/partner/accepted');
                              }
                            },
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    OutlinedButton(
                      onPressed: action.isLoading
                          ? null
                          : () async {
                              final ok = await ref
                                  .read(
                                    partnerConnectionControllerProvider
                                        .notifier,
                                  )
                                  .rejectInvitation(invitation.invitationId);
                              if (ok && context.mounted) {
                                context.go('/home');
                              }
                            },
                      child: const Text('Decline'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
