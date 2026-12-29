import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_care/domain/care_models.dart';
import '../../partner_care/presentation/care_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';

/// Dedicated Privacy & Permissions Center with independent consent controls.
class PrivacyControlsScreen extends ConsumerWidget {
  const PrivacyControlsScreen({super.key});

  Future<void> _updateConsent(
    WidgetRef ref,
    String uid,
    ConsentRecords current, {
    bool? shareRoutines,
    bool? shareLocation,
    bool? backgroundLocation,
    bool? receiveRingRequests,
    bool? allowCameraAssistance,
    bool? notificationsEnabled,
    bool? sharedCalendarEnabled,
  }) {
    return ref
        .read(careRepositoryProvider)
        .upsertConsentRecords(
          uid: uid,
          shareRoutines: shareRoutines ?? current.shareRoutines,
          shareLocation: shareLocation ?? current.shareLocation,
          backgroundLocation: backgroundLocation ?? current.backgroundLocation,
          receiveRingRequests:
              receiveRingRequests ?? current.receiveRingRequests,
          allowCameraAssistance:
              allowCameraAssistance ?? current.allowCameraAssistance,
          notificationsEnabled:
              notificationsEnabled ?? current.notificationsEnabled,
          sharedCalendarEnabled:
              sharedCalendarEnabled ?? current.sharedCalendarEnabled,
        );
  }

  String _consentSubtitle(String base, DateTime? timestamp) {
    if (timestamp == null) return base;
    return '$base\nConsented: ${DateFormat('MMM d, h:mm a').format(timestamp.toLocal())}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final consent =
        ref.watch(myConsentRecordsProvider).valueOrNull ??
        ConsentRecords(userId: uid ?? '');
    final couple = ref.watch(coupleConnectionProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Permissions')),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mutual Consent & OS Permissions',
                  style: context.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Installing Togetherly never grants permanent access to your partner. Each sharing feature is controlled independently below and also respects Android/iOS system permissions.',
                  style: context.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (uid != null)
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Share Routines'),
                    subtitle: Text(
                      _consentSubtitle(
                        'Allow partner to view routines marked as shared',
                        consent.routinesConsentedAt,
                      ),
                    ),
                    value: consent.shareRoutines,
                    onChanged: (v) =>
                        _updateConsent(ref, uid, consent, shareRoutines: v),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Share Location'),
                    subtitle: Text(
                      _consentSubtitle(
                        'Allow live location sharing when started',
                        consent.locationConsentedAt,
                      ),
                    ),
                    value: consent.shareLocation,
                    onChanged: (v) =>
                        _updateConsent(ref, uid, consent, shareLocation: v),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Background Location'),
                    subtitle: const Text(
                      'Only active when explicitly enabled in Location settings',
                    ),
                    value: consent.backgroundLocation,
                    onChanged: (v) => _updateConsent(
                      ref,
                      uid,
                      consent,
                      backgroundLocation: v,
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Receive Phone-Ring Requests'),
                    subtitle: Text(
                      _consentSubtitle(
                        'Allow partner to ring this phone from Find My Phone',
                        consent.ringConsentedAt,
                      ),
                    ),
                    value: consent.receiveRingRequests,
                    onChanged: (v) => _updateConsent(
                      ref,
                      uid,
                      consent,
                      receiveRingRequests: v,
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Allow Camera Assistance Requests'),
                    subtitle: Text(
                      _consentSubtitle(
                        'Every session still requires your explicit Accept tap',
                        consent.cameraConsentedAt,
                      ),
                    ),
                    value: consent.allowCameraAssistance,
                    onChanged: (v) => _updateConsent(
                      ref,
                      uid,
                      consent,
                      allowCameraAssistance: v,
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Notifications'),
                    value: consent.notificationsEnabled,
                    onChanged: (v) => _updateConsent(
                      ref,
                      uid,
                      consent,
                      notificationsEnabled: v,
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Shared Calendar'),
                    value: consent.sharedCalendarEnabled,
                    onChanged: (v) => _updateConsent(
                      ref,
                      uid,
                      consent,
                      sharedCalendarEnabled: v,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppConstants.spacingMd),
          if (uid != null)
            OutlinedButton(
              onPressed: () async {
                await _updateConsent(
                  ref,
                  uid,
                  consent,
                  shareRoutines: false,
                  shareLocation: false,
                  backgroundLocation: false,
                  receiveRingRequests: false,
                  allowCameraAssistance: false,
                );
                if (context.mounted) {
                  context.showSnackBar('All sharing permissions revoked.');
                }
              },
              child: const Text('Revoke All Sharing Access'),
            ),
          if (couple != null && couple.isConnected) ...[
            const SizedBox(height: AppConstants.spacingSm),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
              onPressed: () => context.push('/partner/disconnect'),
              child: const Text('Disconnect Partner'),
            ),
          ],
        ],
      ),
    );
  }
}
