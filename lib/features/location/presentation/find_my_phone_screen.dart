import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import 'location_controller.dart';

/// Find My Partner's Phone dashboard: last location, battery, Ring Phone, Camera Assistance.
class FindMyPhoneScreen extends ConsumerWidget {
  const FindMyPhoneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final couple = ref.watch(coupleConnectionProvider).valueOrNull;
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final partnerSession = ref.watch(partnerLocationSessionProvider).valueOrNull;
    final partnerLoc = ref.watch(partnerLatestLocationProvider).valueOrNull;
    final ringRequests =
        ref.watch(coupleRingRequestsProvider).valueOrNull ?? const [];

    final incomingRinging = ringRequests
        .where((r) => r.isRinging && r.targetUserId == uid)
        .toList();
    final outgoingRinging = ringRequests
        .where((r) => r.isRinging && r.requesterId == uid)
        .toList();

    final lastSeen = partnerSession?.lastSeenAt ?? partnerLoc?.recordedAt;
    final battery = partnerLoc?.batteryLevel ?? partnerSession?.batteryLevel;
    final isSharing = partnerSession?.isActiveNow ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text("Find Partner's Phone")),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          if (incomingRinging.isNotEmpty) ...[
            AppCard(
              gradient: LinearGradient(
                colors: [
                  AppColors.error.withValues(alpha: 0.2),
                  AppColors.primary.withValues(alpha: 0.2),
                ],
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.notifications_active_rounded,
                    color: AppColors.error,
                    size: 40,
                  ),
                  const SizedBox(height: AppConstants.spacingSm),
                  Text(
                    'Your Partner is Ringing This Phone!',
                    style: context.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppConstants.spacingMd),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.error,
                    ),
                    onPressed: () => ref
                        .read(locationControllerProvider.notifier)
                        .stopIncomingRing(incomingRinging.first.id),
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Stop Alarm'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingMd),
          ],
          if (partner == null || couple == null)
            AppCard(
              child: Text(
                'Connect with a partner to use Find My Phone.',
                style: context.textTheme.bodyMedium,
              ),
            )
          else ...[
            if (partnerLoc != null && isSharing)
              SizedBox(
                height: 200,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppConstants.radiusMd),
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: LatLng(partnerLoc.latitude, partnerLoc.longitude),
                      zoom: 15,
                    ),
                    markers: {
                      Marker(
                        markerId: const MarkerId('partner_phone'),
                        position: LatLng(
                          partnerLoc.latitude,
                          partnerLoc.longitude,
                        ),
                        infoWindow: InfoWindow(title: partner.displayName),
                      ),
                    },
                    myLocationButtonEnabled: false,
                  ),
                ),
              ),
            const SizedBox(height: AppConstants.spacingMd),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    partner.displayName,
                    style: context.textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppConstants.spacingXs),
                  Text(
                    'Location Sharing: ${isSharing ? "Active" : "Off"}',
                    style: context.textTheme.bodyMedium,
                  ),
                  Text(
                    'Last Seen: ${lastSeen != null ? DateFormat('MMM d, h:mm a').format(lastSeen.toLocal()) : "Unavailable"}',
                    style: context.textTheme.bodySmall,
                  ),
                  Text(
                    'Battery: ${battery != null ? "$battery%" : "Unavailable"}',
                    style: context.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            if (outgoingRinging.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(locationRepositoryProvider)
                    .stopRingRequest(outgoingRinging.first.id),
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('Stop Ringing Partner Phone'),
              )
            else
              GradientButton(
                label: 'Ring Partner Phone',
                icon: Icons.ring_volume_rounded,
                onPressed: uid == null
                    ? null
                    : () async {
                        try {
                          await ref
                              .read(locationRepositoryProvider)
                              .sendRingRequest(
                                coupleId: couple.coupleId,
                                requesterId: uid,
                                targetUserId: partner.uid,
                              );
                          if (context.mounted) {
                            context.showSnackBar(
                              'Ring request sent (requires partner consent enabled).',
                            );
                          }
                        } on AppException catch (e) {
                          if (context.mounted) {
                            context.showSnackBar(e.message, isError: true);
                          }
                        }
                      },
              ),
            const SizedBox(height: AppConstants.spacingSm),
            OutlinedButton.icon(
              onPressed: () => context.push('/location/camera'),
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('Camera Assistance (Consent Required)'),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              'Note: Ring Phone respects device sound, notification, Do Not Disturb, and background execution restrictions.',
              style: context.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
