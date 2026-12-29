import 'dart:async';

import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/services/location_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import '../data/location_repository.dart';
import '../domain/location_models.dart';

final locationRepositoryProvider = Provider<LocationRepository>((ref) {
  return SupabaseLocationRepository(ref.watch(supabaseClientProvider));
});

final myLocationSessionProvider = StreamProvider<LocationSharingSession?>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(locationRepositoryProvider).watchSession(uid);
});

final partnerLocationSessionProvider = StreamProvider<LocationSharingSession?>((
  ref,
) {
  final partnerUid = ref.watch(partnerProfileProvider).valueOrNull?.uid;
  if (partnerUid == null) return Stream.value(null);
  return ref.watch(locationRepositoryProvider).watchSession(partnerUid);
});

final partnerLatestLocationProvider = StreamProvider<LocationUpdatePoint?>((
  ref,
) {
  final partnerUid = ref.watch(partnerProfileProvider).valueOrNull?.uid;
  if (partnerUid == null) return Stream.value(null);
  return ref.watch(locationRepositoryProvider).watchLatestLocation(partnerUid);
});

final myLatestLocationProvider = StreamProvider<LocationUpdatePoint?>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(locationRepositoryProvider).watchLatestLocation(uid);
});

final coupleRingRequestsProvider = StreamProvider<List<PhoneRingRequest>>((
  ref,
) {
  final couple = ref.watch(coupleConnectionProvider).valueOrNull;
  if (couple == null || !couple.isConnected) return Stream.value(const []);
  return ref
      .watch(locationRepositoryProvider)
      .watchRingRequests(couple.coupleId);
});

final coupleCameraSessionsProvider = StreamProvider<List<CameraSession>>((ref) {
  final couple = ref.watch(coupleConnectionProvider).valueOrNull;
  if (couple == null || !couple.isConnected) return Stream.value(const []);
  return ref
      .watch(locationRepositoryProvider)
      .watchCameraSessions(couple.coupleId);
});

final locationControllerProvider =
    StateNotifierProvider<LocationController, bool>((ref) {
      return LocationController(ref);
    });

class LocationController extends StateNotifier<bool> {
  LocationController(this._ref) : super(false);

  final Ref _ref;
  StreamSubscription<Position>? _positionSub;
  final FlutterRingtonePlayer _ringtone = FlutterRingtonePlayer();

  Future<bool> startSharing({
    required Duration? duration,
    required String sharingMode,
    required bool historyEnabled,
  }) async {
    final uid = _ref.read(authStateProvider).valueOrNull?.uid;
    final coupleId = _ref.read(coupleConnectionProvider).valueOrNull?.coupleId;
    if (uid == null || coupleId == null) return false;

    final pos = await LocationService.instance.getCurrentPosition();
    if (pos == null) return false;

    final repo = _ref.read(locationRepositoryProvider);
    await repo.startSharing(
      uid: uid,
      coupleId: coupleId,
      sharingMode: sharingMode,
      historyEnabled: historyEnabled,
      duration: duration,
    );

    final battery = await LocationService.instance.getBatteryLevel();
    await repo.publishLocation(
      uid: uid,
      coupleId: coupleId,
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracy: pos.accuracy,
      batteryLevel: battery,
      keepHistory: historyEnabled,
    );

    await _positionSub?.cancel();
    _positionSub = LocationService.instance.watchPosition().listen((
      nextPos,
    ) async {
      final level = await LocationService.instance.getBatteryLevel();
      await repo.publishLocation(
        uid: uid,
        coupleId: coupleId,
        latitude: nextPos.latitude,
        longitude: nextPos.longitude,
        accuracy: nextPos.accuracy,
        batteryLevel: level,
        keepHistory: historyEnabled,
      );
    });
    state = true;
    return true;
  }

  Future<void> stopSharing() async {
    await _positionSub?.cancel();
    _positionSub = null;
    final uid = _ref.read(authStateProvider).valueOrNull?.uid;
    if (uid != null) {
      await _ref.read(locationRepositoryProvider).stopSharing(uid);
    }
    state = false;
  }

  Future<void> playIncomingRing() async {
    await _ringtone.playAlarm();
  }

  Future<void> stopIncomingRing(String requestId) async {
    await _ringtone.stop();
    await _ref.read(locationRepositoryProvider).stopRingRequest(requestId);
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }
}
