import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/location_service.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import 'location_controller.dart';

/// Location tab: Mutual-consent live location sharing & Google Maps view.
class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key});

  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  Duration? _selectedDuration = const Duration(hours: 1);
  bool _historyEnabled = false;
  bool _busy = false;

  Future<void> _toggleSharing(bool currentlySharing) async {
    setState(() => _busy = true);
    final controller = ref.read(locationControllerProvider.notifier);
    if (currentlySharing) {
      await controller.stopSharing();
      if (mounted) context.showSnackBar('Location sharing stopped.');
    } else {
      final ok = await controller.startSharing(
        duration: _selectedDuration,
        sharingMode: _selectedDuration == null ? 'while_using' : 'temporary',
        historyEnabled: _historyEnabled,
      );
      if (mounted) {
        context.showSnackBar(
          ok
              ? 'Location sharing started.'
              : 'Location permission or GPS is disabled.',
          isError: !ok,
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final mySession = ref.watch(myLocationSessionProvider).valueOrNull;
    final partnerSession = ref.watch(partnerLocationSessionProvider).valueOrNull;
    final myLoc = ref.watch(myLatestLocationProvider).valueOrNull;
    final partnerLoc = ref.watch(partnerLatestLocationProvider).valueOrNull;

    final isSharing = mySession?.isActiveNow ?? false;
    final partnerSharing = partnerSession?.isActiveNow ?? false;

    final markers = <Marker>{};
    if (myLoc != null && isSharing) {
      markers.add(
        Marker(
          markerId: const MarkerId('me'),
          position: LatLng(myLoc.latitude, myLoc.longitude),
          infoWindow: const InfoWindow(title: 'You'),
        ),
      );
    }
    if (partnerLoc != null && partnerSharing && partner != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('partner'),
          position: LatLng(partnerLoc.latitude, partnerLoc.longitude),
          infoWindow: InfoWindow(
            title: partner.displayName,
            snippet: partnerLoc.isStale
                ? 'Last seen (stale)'
                : 'Updated ${DateFormat('h:mm a').format(partnerLoc.recordedAt.toLocal())}',
          ),
        ),
      );
    }

    final initialTarget = partnerLoc != null && partnerSharing
        ? LatLng(partnerLoc.latitude, partnerLoc.longitude)
        : (myLoc != null
              ? LatLng(myLoc.latitude, myLoc.longitude)
              : const LatLng(28.6139, 77.2090));

    String? distanceText;
    if (myLoc != null &&
        isSharing &&
        partnerLoc != null &&
        partnerSharing) {
      final meters = LocationService.instance.distanceMeters(
        startLat: myLoc.latitude,
        startLng: myLoc.longitude,
        endLat: partnerLoc.latitude,
        endLng: partnerLoc.longitude,
      );
      distanceText = meters >= 1000
          ? '${(meters / 1000).toStringAsFixed(1)} km apart'
          : '${meters.round()} m apart';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Location Sharing'),
        actions: [
          if (partner != null)
            IconButton(
              tooltip: "Find Partner's Phone",
              onPressed: () => context.push('/location/find-phone'),
              icon: const Icon(Icons.phonelink_ring_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          SizedBox(
            height: 240,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.radiusMd),
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: initialTarget,
                  zoom: 14,
                ),
                markers: markers,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: true,
              ),
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isSharing
                          ? Icons.location_on_rounded
                          : Icons.location_off_outlined,
                      color: isSharing
                          ? AppColors.secondaryDark
                          : AppColors.primary,
                    ),
                    const SizedBox(width: AppConstants.spacingSm),
                    Expanded(
                      child: Text(
                        isSharing
                            ? 'Your Location Sharing is Active'
                            : 'Location Sharing is Off',
                        style: context.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                if (distanceText != null) ...[
                  const SizedBox(height: 4),
                  Text(distanceText, style: context.textTheme.bodyMedium),
                ],
                if (partner != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    partnerSharing && partnerLoc != null
                        ? '${partner.displayName}: ${partnerLoc.isStale ? "Stale" : "Live"} • ±${partnerLoc.accuracy?.round() ?? 0}m • ${DateFormat('h:mm a').format(partnerLoc.recordedAt.toLocal())}'
                        : '${partner.displayName} is not sharing live location.',
                    style: context.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (partner == null)
            AppCard(
              child: Text(
                'Connect with a partner first to enable mutual location sharing and Find My Phone.',
                style: context.textTheme.bodyMedium,
              ),
            )
          else ...[
            if (!isSharing) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Share Duration', style: context.textTheme.titleSmall),
                    const SizedBox(height: AppConstants.spacingSm),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('1 Hour'),
                          selected:
                              _selectedDuration == const Duration(hours: 1),
                          onSelected: (_) => setState(
                            () => _selectedDuration = const Duration(hours: 1),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('8 Hours'),
                          selected:
                              _selectedDuration == const Duration(hours: 8),
                          onSelected: (_) => setState(
                            () => _selectedDuration = const Duration(hours: 8),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('24 Hours'),
                          selected:
                              _selectedDuration == const Duration(hours: 24),
                          onSelected: (_) => setState(
                            () =>
                                _selectedDuration = const Duration(hours: 24),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Until Stopped'),
                          selected: _selectedDuration == null,
                          onSelected: (_) =>
                              setState(() => _selectedDuration = null),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Keep Location History'),
                      value: _historyEnabled,
                      onChanged: (v) => setState(() => _historyEnabled = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.spacingMd),
            ],
            GradientButton(
              label: isSharing
                  ? 'Stop Location Sharing'
                  : 'Start Sharing Location',
              isLoading: _busy,
              onPressed: _busy ? null : () => _toggleSharing(isSharing),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            OutlinedButton.icon(
              onPressed: () => context.push('/location/find-phone'),
              icon: const Icon(Icons.phonelink_ring_rounded),
              label: const Text("Find My Partner's Phone & Camera"),
            ),
          ],
        ],
      ),
    );
  }
}
