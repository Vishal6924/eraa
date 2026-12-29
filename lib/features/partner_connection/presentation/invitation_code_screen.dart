import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../domain/partner_invitation.dart';
import 'partner_connection_controller.dart';

/// Displays the generated invitation code, copy/share actions, expiration, and status.
class InvitationCodeScreen extends ConsumerWidget {
  const InvitationCodeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outgoing = ref.watch(outgoingPendingInvitationProvider).valueOrNull;
    final action = ref.watch(partnerConnectionControllerProvider);
    final invitation = action.latestCreatedInvitation ?? outgoing;
    final rawCode = action.latestCreatedInvitation?.rawCode;

    return Scaffold(
      appBar: AppBar(title: const Text('Partner Invitation')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          children: [
            if (action.errorMessage != null) ...[
              Text(
                action.errorMessage!,
                style: context.textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: AppConstants.spacingMd),
            ],
            if (invitation == null) ...[
              AppCard(
                child: Column(
                  children: [
                    const Icon(
                      Icons.vpn_key_rounded,
                      size: 48,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                    Text(
                      'Invite Your Partner',
                      style: context.textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    Text(
                      'Generate a one-time invitation code valid for 24 hours. Share it privately with your partner.',
                      style: context.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.spacingLg),
              GradientButton(
                label: 'Generate Invitation Code',
                isLoading: action.isLoading,
                onPressed: action.isLoading
                    ? null
                    : () => ref
                          .read(partnerConnectionControllerProvider.notifier)
                          .createInvitation(),
              ),
            ] else ...[
              _ActiveInvitationCard(
                invitation: invitation,
                rawCode: rawCode,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              if (rawCode != null) ...[
                GradientButton(
                  label: 'Share Invitation Code',
                  icon: Icons.share_outlined,
                  onPressed: () {
                    SharePlus.instance.share(
                      ShareParams(
                        text:
                            'Join me on Togetherly! Use my private invitation code: $rawCode (expires in 24 hours).',
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppConstants.spacingSm),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: rawCode));
                    if (context.mounted) {
                      context.showSnackBar('Invitation code copied.');
                    }
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy Code'),
                ),
                const SizedBox(height: AppConstants.spacingMd),
              ],
              TextButton(
                onPressed: action.isLoading
                    ? null
                    : () => ref
                          .read(partnerConnectionControllerProvider.notifier)
                          .cancelInvitation(invitation.invitationId),
                child: Text(
                  'Cancel Invitation',
                  style: context.textTheme.labelLarge?.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActiveInvitationCard extends StatelessWidget {
  const _ActiveInvitationCard({
    required this.invitation,
    required this.rawCode,
  });

  final PartnerInvitation invitation;
  final String? rawCode;

  @override
  Widget build(BuildContext context) {
    final expiryText = DateFormat('MMM d, h:mm a').format(invitation.expiresAt);
    final statusLabel = invitation.isExpired
        ? 'Expired'
        : invitation.status.name.toUpperCase();

    return AppCard(
      gradient: LinearGradient(
        colors: [
          AppColors.primary.withValues(alpha: 0.1),
          AppColors.secondary.withValues(alpha: 0.1),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Column(
        children: [
          Chip(
            label: Text('Status: $statusLabel'),
            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (rawCode != null) ...[
            SelectableText(
              rawCode!,
              style: context.textTheme.displayMedium?.copyWith(
                letterSpacing: 4,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppConstants.spacingSm),
          ] else ...[
            Text(
              'Active invitation awaiting partner',
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppConstants.spacingXs),
            Text(
              'For security, raw codes are never stored after generation. Cancel to issue a new code if needed.',
              style: context.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppConstants.spacingSm),
          ],
          Text(
            'Expires: $expiryText',
            style: context.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
