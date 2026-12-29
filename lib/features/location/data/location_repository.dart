import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/supabase_error_mapper.dart';
import '../domain/location_models.dart';

abstract class LocationRepository {
  Stream<LocationSharingSession?> watchSession(String uid);
  Stream<LocationUpdatePoint?> watchLatestLocation(String uid);
  Stream<List<PhoneRingRequest>> watchRingRequests(String coupleId);
  Stream<List<CameraSession>> watchCameraSessions(String coupleId);

  Future<void> startSharing({
    required String uid,
    required String coupleId,
    required String sharingMode,
    required bool historyEnabled,
    Duration? duration,
  });
  Future<void> stopSharing(String uid);
  Future<void> publishLocation({
    required String uid,
    required String coupleId,
    required double latitude,
    required double longitude,
    double? accuracy,
    int? batteryLevel,
    bool keepHistory = false,
  });

  Future<void> sendRingRequest({
    required String coupleId,
    required String requesterId,
    required String targetUserId,
  });
  Future<void> stopRingRequest(String requestId);

  Future<void> requestCameraSession({
    required String coupleId,
    required String requesterId,
    required String targetUserId,
  });
  Future<void> respondToCameraSession({
    required String sessionId,
    required bool accept,
  });
  Future<void> markCameraSessionActive(String sessionId);
  Future<void> endCameraSession(String sessionId);
}

class SupabaseLocationRepository implements LocationRepository {
  SupabaseLocationRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<LocationSharingSession?> watchSession(String uid) {
    return _client
        .from('location_sharing_sessions')
        .stream(primaryKey: ['user_id'])
        .eq('user_id', uid)
        .map(
          (rows) => rows.isEmpty
              ? null
              : LocationSharingSession.fromSupabaseMap(rows.first),
        );
  }

  @override
  Stream<LocationUpdatePoint?> watchLatestLocation(String uid) {
    return _client
        .from('location_updates')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('recorded_at', ascending: false)
        .limit(1)
        .map(
          (rows) => rows.isEmpty
              ? null
              : LocationUpdatePoint.fromSupabaseMap(rows.first),
        );
  }

  @override
  Stream<List<PhoneRingRequest>> watchRingRequests(String coupleId) {
    return _client
        .from('phone_ring_requests')
        .stream(primaryKey: ['id'])
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .map((rows) => rows.map(PhoneRingRequest.fromSupabaseMap).toList());
  }

  @override
  Stream<List<CameraSession>> watchCameraSessions(String coupleId) {
    return _client
        .from('camera_sessions')
        .stream(primaryKey: ['id'])
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .map((rows) => rows.map(CameraSession.fromSupabaseMap).toList());
  }

  @override
  Future<void> startSharing({
    required String uid,
    required String coupleId,
    required String sharingMode,
    required bool historyEnabled,
    Duration? duration,
  }) async {
    try {
      final expiresAt = duration == null
          ? null
          : DateTime.now().add(duration).toUtc().toIso8601String();
      await _client.from('location_sharing_sessions').upsert({
        'user_id': uid,
        'couple_id': coupleId,
        'is_sharing': true,
        'sharing_mode': sharingMode,
        'expires_at': expiresAt,
        'history_enabled': historyEnabled,
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> stopSharing(String uid) async {
    try {
      await _client
          .from('location_sharing_sessions')
          .update({'is_sharing': false})
          .eq('user_id', uid);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> publishLocation({
    required String uid,
    required String coupleId,
    required double latitude,
    required double longitude,
    double? accuracy,
    int? batteryLevel,
    bool keepHistory = false,
  }) async {
    try {
      if (!keepHistory) {
        await _client.from('location_updates').delete().eq('user_id', uid);
      }
      await _client.from('location_updates').insert({
        'user_id': uid,
        'couple_id': coupleId,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'battery_level': batteryLevel,
      });
      await _client
          .from('location_sharing_sessions')
          .update({
            'battery_level': batteryLevel,
            'last_seen_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('user_id', uid);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> sendRingRequest({
    required String coupleId,
    required String requesterId,
    required String targetUserId,
  }) async {
    try {
      await _client.from('phone_ring_requests').insert({
        'couple_id': coupleId,
        'requester_id': requesterId,
        'target_user_id': targetUserId,
        'status': 'ringing',
      });
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> stopRingRequest(String requestId) async {
    try {
      await _client
          .from('phone_ring_requests')
          .update({
            'status': 'stopped',
            'stopped_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', requestId);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> requestCameraSession({
    required String coupleId,
    required String requesterId,
    required String targetUserId,
  }) async {
    try {
      await _client.from('camera_sessions').insert({
        'couple_id': coupleId,
        'requester_id': requesterId,
        'target_user_id': targetUserId,
        'status': 'requested',
      });
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> respondToCameraSession({
    required String sessionId,
    required bool accept,
  }) async {
    try {
      await _client
          .from('camera_sessions')
          .update({
            'status': accept ? 'accepted' : 'declined',
            if (accept) 'accepted_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', sessionId);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> markCameraSessionActive(String sessionId) async {
    try {
      await _client
          .from('camera_sessions')
          .update({'status': 'active'})
          .eq('id', sessionId);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> endCameraSession(String sessionId) async {
    try {
      await _client
          .from('camera_sessions')
          .update({
            'status': 'ended',
            'ended_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', sessionId);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }
}
