import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import 'partner_connection_controller.dart';

/// Displays connected partner details and disconnect option.
class PartnerProfileScreen extends ConsumerWidget {
  const PartnerProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final couple = ref.watch(coupleConnectionProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Partner Profile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          children: [
            if (partner == null || couple == null || !couple.isConnected)
              AppCard(
                child: Column(
                  children: [
                    const Icon(
                      Icons.link_off_rounded,
                      size: 48,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                    Text(
                      'No Partner Connected',
                      style: context.textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    TextButton(
                      onPressed: () => context.pushReplacement('/partner/connect'),
                      child: const Text('Connect with Partner'),
                    ),
                  ],
                ),
              )
            else ...[
              AppCard(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.16),
                      child: Text(
                        partner.displayName.isNotEmpty
                            ? partner.displayName[0].toUpperCase()
                            : 'P',
                        style: context.textTheme.headlineLarge?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                    Text(
                      partner.displayName,
                      style: context.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppConstants.spacingXs),
                    Text(
                      'Timezone: ${partner.timezone}',
                      style: context.textTheme.bodyMedium,
                    ),
                    if (couple.createdAt != null) ...[
                      const SizedBox(height: AppConstants.spacingXs),
                      Text(
                        'Connected since ${DateFormat('MMM d, y').format(couple.createdAt!)}',
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.spacingLg),
              OutlinedButton.icon(
                onPressed: () => context.push('/partner/disconnect'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                ),
                icon: const Icon(Icons.link_off_rounded),
                label: const Text('Disconnect Partner'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
