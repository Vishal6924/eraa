import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';

/// Profile tab connected to Firebase Auth and Firestore `users/{uid}`.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _showEditProfileDialog(
    BuildContext context,
    WidgetRef ref,
    String uid,
    String currentName,
    String currentTimezone,
  ) async {
    final nameController = TextEditingController(text: currentName);
    final timezoneController = TextEditingController(text: currentTimezone);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Display Name'),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            TextField(
              controller: timezoneController,
              decoration: const InputDecoration(labelText: 'Timezone'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final ok = await ref
          .read(authControllerProvider.notifier)
          .updateProfile(
            uid: uid,
            displayName: nameController.text,
            timezone: timezoneController.text,
          );
      if (ok && context.mounted) {
        context.showSnackBar('Profile updated.');
      }
    }
    nameController.dispose();
    timezoneController.dispose();
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
    bool hasPasswordProvider,
  ) async {
    final passwordController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This permanently deletes your profile and authentication account. This action cannot be undone.',
            ),
            if (hasPasswordProvider) ...[
              const SizedBox(height: AppConstants.spacingMd),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm Password',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete Account'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final ok = await ref
          .read(authControllerProvider.notifier)
          .deleteAccount(password: passwordController.text);
      if (!ok && context.mounted) {
        final error = ref.read(authControllerProvider).errorMessage;
        if (error != null) {
          context.showSnackBar(error, isError: true);
        }
      }
    }
    passwordController.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final profileAsync = ref.watch(currentUserProfileProvider);
    final profile = profileAsync.valueOrNull;
    final authAction = ref.watch(authControllerProvider);
    final couple = ref.watch(coupleConnectionProvider).valueOrNull;
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final isConnected = couple != null && couple.isConnected;

    final displayName =
        profile?.displayName ?? user?.displayName ?? 'Togetherly User';
    final email = profile?.email ?? user?.email ?? '';
    final timezone = profile?.timezone ?? DateTime.now().timeZoneName;
    final hasPasswordProvider = user?.hasPasswordProvider ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          AppCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.16),
                  child: Text(
                    displayName.isNotEmpty
                        ? displayName[0].toUpperCase()
                        : 'T',
                    style: context.textTheme.headlineMedium?.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: AppConstants.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName, style: context.textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text(email, style: context.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        'Timezone: $timezone',
                        style: context.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                if (user != null)
                  IconButton(
                    tooltip: 'Edit Profile',
                    onPressed: authAction.isLoading
                        ? null
                        : () => _showEditProfileDialog(
                              context,
                              ref,
                              user.uid,
                              displayName,
                              timezone,
                            ),
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.favorite_outline_rounded),
                  title: const Text('Partner Management'),
                  subtitle: Text(
                    isConnected && partner != null
                        ? 'Connected with ${partner.displayName}'
                        : 'Invite or connect with your partner',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(
                    isConnected ? '/partner/profile' : '/partner/connect',
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Privacy & Permissions'),
                  subtitle: const Text(
                    'Routine, location, ring & camera consent',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/privacy'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Appearance & Settings'),
                  subtitle: const Text('Theme mode, notifications, preferences'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/settings'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About Togetherly'),
                  subtitle: const Text('Version ${AppConstants.appVersion}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/about'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Sign Out'),
                  enabled: !authAction.isLoading,
                  onTap: () =>
                      ref.read(authControllerProvider.notifier).signOut(),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: AppColors.error,
                  ),
                  title: Text(
                    'Delete Account',
                    style: context.textTheme.bodyLarge?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                  enabled: !authAction.isLoading,
                  onTap: () => _confirmDeleteAccount(
                    context,
                    ref,
                    hasPasswordProvider,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
