import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import 'partner_connection_controller.dart';

/// Confirmation screen for disconnecting the active couple connection.
class DisconnectConfirmationScreen extends ConsumerWidget {
  const DisconnectConfirmationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final action = ref.watch(partnerConnectionControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Disconnect Partner')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.error,
                      size: 40,
                    ),
                    const SizedBox(height: AppConstants.spacingMd),
                    Text(
                      'Are you sure you want to disconnect?',
                      style: context.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    Text(
                      'Disconnecting immediately revokes shared access to routines, location sharing, care messages, and couple notifications. Your personal routines remain private to you.',
                      style: context.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              if (action.errorMessage != null) ...[
                const SizedBox(height: AppConstants.spacingMd),
                Text(
                  action.errorMessage!,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  minimumSize: const Size(double.infinity, 52),
                ),
                onPressed: action.isLoading
                    ? null
                    : () async {
                        final ok = await ref
                            .read(partnerConnectionControllerProvider.notifier)
                            .disconnectPartner();
                        if (ok && context.mounted) {
                          context.showSnackBar('Partner disconnected.');
                          context.go('/home');
                        }
                      },
                child: action.isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Confirm Disconnect'),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              OutlinedButton(
                onPressed: action.isLoading ? null : () => context.pop(),
                child: const Text('Keep Connection'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
