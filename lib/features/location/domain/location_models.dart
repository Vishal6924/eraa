class LocationSharingSession {
  const LocationSharingSession({
    required this.userId,
    required this.isSharing,
    required this.sharingMode,
    required this.historyEnabled,
    this.coupleId,
    this.expiresAt,
    this.batteryLevel,
    this.lastSeenAt,
  });

  final String userId;
  final String? coupleId;
  final bool isSharing;
  final String sharingMode; // while_using | background | temporary
  final DateTime? expiresAt;
  final bool historyEnabled;
  final int? batteryLevel;
  final DateTime? lastSeenAt;

  bool get isActiveNow =>
      isSharing && (expiresAt == null || expiresAt!.isAfter(DateTime.now()));

  factory LocationSharingSession.fromSupabaseMap(Map<String, dynamic> data) {
    return LocationSharingSession(
      userId: (data['user_id'] as String?) ?? '',
      coupleId: data['couple_id'] as String?,
      isSharing: (data['is_sharing'] as bool?) ?? false,
      sharingMode: (data['sharing_mode'] as String?) ?? 'while_using',
      expiresAt: _parseDate(data['expires_at']),
      historyEnabled: (data['history_enabled'] as bool?) ?? false,
      batteryLevel: (data['battery_level'] as num?)?.toInt(),
      lastSeenAt: _parseDate(data['last_seen_at']),
    );
  }

  static DateTime? _parseDate(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;
}

class LocationUpdatePoint {
  const LocationUpdatePoint({
    required this.id,
    required this.userId,
    required this.latitude,
    required this.longitude,
    required this.recordedAt,
    this.accuracy,
    this.batteryLevel,
  });

  final String id;
  final String userId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final int? batteryLevel;
  final DateTime recordedAt;

  bool get isStale =>
      DateTime.now().difference(recordedAt) > const Duration(minutes: 15);

  factory LocationUpdatePoint.fromSupabaseMap(Map<String, dynamic> data) {
    return LocationUpdatePoint(
      id: (data['id'] as String?) ?? '',
      userId: (data['user_id'] as String?) ?? '',
      latitude: (data['latitude'] as num).toDouble(),
      longitude: (data['longitude'] as num).toDouble(),
      accuracy: (data['accuracy'] as num?)?.toDouble(),
      batteryLevel: (data['battery_level'] as num?)?.toInt(),
      recordedAt:
          DateTime.tryParse((data['recorded_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class PhoneRingRequest {
  const PhoneRingRequest({
    required this.id,
    required this.coupleId,
    required this.requesterId,
    required this.targetUserId,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String coupleId;
  final String requesterId;
  final String targetUserId;
  final String status; // ringing | stopped | expired | declined
  final DateTime createdAt;

  bool get isRinging => status == 'ringing';

  factory PhoneRingRequest.fromSupabaseMap(Map<String, dynamic> data) {
    return PhoneRingRequest(
      id: (data['id'] as String?) ?? '',
      coupleId: (data['couple_id'] as String?) ?? '',
      requesterId: (data['requester_id'] as String?) ?? '',
      targetUserId: (data['target_user_id'] as String?) ?? '',
      status: (data['status'] as String?) ?? 'stopped',
      createdAt:
          DateTime.tryParse((data['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class CameraSession {
  const CameraSession({
    required this.id,
    required this.coupleId,
    required this.requesterId,
    required this.targetUserId,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String coupleId;
  final String requesterId;
  final String targetUserId;
  final String status; // requested | accepted | declined | active | ended
  final DateTime createdAt;

  bool get isPendingApproval => status == 'requested';
  bool get isApprovedOrActive => status == 'accepted' || status == 'active';

  factory CameraSession.fromSupabaseMap(Map<String, dynamic> data) {
    return CameraSession(
      id: (data['id'] as String?) ?? '',
      coupleId: (data['couple_id'] as String?) ?? '',
      requesterId: (data['requester_id'] as String?) ?? '',
      targetUserId: (data['target_user_id'] as String?) ?? '',
      status: (data['status'] as String?) ?? 'ended',
      createdAt:
          DateTime.tryParse((data['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
