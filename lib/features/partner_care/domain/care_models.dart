class CareMessage {
  const CareMessage({
    required this.id,
    required this.coupleId,
    required this.senderId,
    required this.recipientId,
    required this.messageType,
    required this.content,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String coupleId;
  final String senderId;
  final String recipientId;
  final String messageType; // quick | custom | note | reminder
  final String content;
  final bool isRead;
  final DateTime createdAt;

  factory CareMessage.fromSupabaseMap(Map<String, dynamic> data) {
    return CareMessage(
      id: (data['id'] as String?) ?? '',
      coupleId: (data['couple_id'] as String?) ?? '',
      senderId: (data['sender_id'] as String?) ?? '',
      recipientId: (data['recipient_id'] as String?) ?? '',
      messageType: (data['message_type'] as String?) ?? 'quick',
      content: (data['content'] as String?) ?? '',
      isRead: (data['is_read'] as bool?) ?? false,
      createdAt:
          DateTime.tryParse((data['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class SharedCalendarEvent {
  const SharedCalendarEvent({
    required this.id,
    required this.coupleId,
    required this.createdBy,
    required this.title,
    required this.description,
    required this.eventType,
    required this.eventDate,
    required this.reminderMinutesBefore,
  });

  final String id;
  final String coupleId;
  final String createdBy;
  final String title;
  final String description;
  final String eventType; // shared | anniversary | birthday | reminder
  final DateTime eventDate;
  final int reminderMinutesBefore;

  factory SharedCalendarEvent.fromSupabaseMap(Map<String, dynamic> data) {
    return SharedCalendarEvent(
      id: (data['id'] as String?) ?? '',
      coupleId: (data['couple_id'] as String?) ?? '',
      createdBy: (data['created_by'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      eventType: (data['event_type'] as String?) ?? 'shared',
      eventDate:
          DateTime.tryParse((data['event_date'] as String?) ?? '') ??
          DateTime.now(),
      reminderMinutesBefore:
          (data['reminder_minutes_before'] as num?)?.toInt() ?? 30,
    );
  }
}

class ConsentRecords {
  const ConsentRecords({
    required this.userId,
    this.shareRoutines = false,
    this.shareLocation = false,
    this.backgroundLocation = false,
    this.receiveRingRequests = false,
    this.allowCameraAssistance = false,
    this.notificationsEnabled = true,
    this.sharedCalendarEnabled = true,
    this.routinesConsentedAt,
    this.locationConsentedAt,
    this.ringConsentedAt,
    this.cameraConsentedAt,
  });

  final String userId;
  final bool shareRoutines;
  final bool shareLocation;
  final bool backgroundLocation;
  final bool receiveRingRequests;
  final bool allowCameraAssistance;
  final bool notificationsEnabled;
  final bool sharedCalendarEnabled;
  final DateTime? routinesConsentedAt;
  final DateTime? locationConsentedAt;
  final DateTime? ringConsentedAt;
  final DateTime? cameraConsentedAt;

  factory ConsentRecords.fromSupabaseMap(Map<String, dynamic> data) {
    return ConsentRecords(
      userId: (data['user_id'] as String?) ?? '',
      shareRoutines: (data['share_routines'] as bool?) ?? false,
      shareLocation: (data['share_location'] as bool?) ?? false,
      backgroundLocation: (data['background_location'] as bool?) ?? false,
      receiveRingRequests: (data['receive_ring_requests'] as bool?) ?? false,
      allowCameraAssistance:
          (data['allow_camera_assistance'] as bool?) ?? false,
      notificationsEnabled: (data['notifications_enabled'] as bool?) ?? true,
      sharedCalendarEnabled:
          (data['shared_calendar_enabled'] as bool?) ?? true,
      routinesConsentedAt: _parseDate(data['routines_consented_at']),
      locationConsentedAt: _parseDate(data['location_consented_at']),
      ringConsentedAt: _parseDate(data['ring_consented_at']),
      cameraConsentedAt: _parseDate(data['camera_consented_at']),
    );
  }

  static DateTime? _parseDate(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;
}
