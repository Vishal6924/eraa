import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/supabase_error_mapper.dart';
import '../domain/care_models.dart';

abstract class CareCalendarPrivacyRepository {
  Stream<List<CareMessage>> watchCareMessages(String coupleId);
  Stream<List<SharedCalendarEvent>> watchCalendarEvents(String coupleId);
  Stream<ConsentRecords?> watchConsentRecords(String uid);

  Future<void> sendCareMessage({
    required String coupleId,
    required String senderId,
    required String recipientId,
    required String messageType,
    required String content,
  });
  Future<void> markMessageRead(String messageId);

  Future<void> createCalendarEvent({
    required String coupleId,
    required String createdBy,
    required String title,
    required String description,
    required String eventType,
    required DateTime eventDate,
    int reminderMinutesBefore = 30,
  });
  Future<void> updateCalendarEvent({
    required String eventId,
    required String title,
    required String description,
    required String eventType,
    required DateTime eventDate,
    int reminderMinutesBefore = 30,
  });
  Future<void> deleteCalendarEvent(String eventId);

  Future<void> upsertConsentRecords({
    required String uid,
    required bool shareRoutines,
    required bool shareLocation,
    required bool backgroundLocation,
    required bool receiveRingRequests,
    required bool allowCameraAssistance,
    required bool notificationsEnabled,
    required bool sharedCalendarEnabled,
  });
}

class SupabaseCareCalendarPrivacyRepository
    implements CareCalendarPrivacyRepository {
  SupabaseCareCalendarPrivacyRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<List<CareMessage>> watchCareMessages(String coupleId) {
    return _client
        .from('care_messages')
        .stream(primaryKey: ['id'])
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .map((rows) => rows.map(CareMessage.fromSupabaseMap).toList());
  }

  @override
  Stream<List<SharedCalendarEvent>> watchCalendarEvents(String coupleId) {
    return _client
        .from('shared_calendar_events')
        .stream(primaryKey: ['id'])
        .eq('couple_id', coupleId)
        .order('event_date', ascending: true)
        .map((rows) => rows.map(SharedCalendarEvent.fromSupabaseMap).toList());
  }

  @override
  Stream<ConsentRecords?> watchConsentRecords(String uid) {
    return _client
        .from('consent_records')
        .stream(primaryKey: ['user_id'])
        .eq('user_id', uid)
        .map(
          (rows) =>
              rows.isEmpty ? null : ConsentRecords.fromSupabaseMap(rows.first),
        );
  }

  @override
  Future<void> sendCareMessage({
    required String coupleId,
    required String senderId,
    required String recipientId,
    required String messageType,
    required String content,
  }) async {
    try {
      await _client.from('care_messages').insert({
        'couple_id': coupleId,
        'sender_id': senderId,
        'recipient_id': recipientId,
        'message_type': messageType,
        'content': content.trim(),
      });
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> markMessageRead(String messageId) async {
    try {
      await _client
          .from('care_messages')
          .update({'is_read': true})
          .eq('id', messageId);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> createCalendarEvent({
    required String coupleId,
    required String createdBy,
    required String title,
    required String description,
    required String eventType,
    required DateTime eventDate,
    int reminderMinutesBefore = 30,
  }) async {
    try {
      await _client.from('shared_calendar_events').insert({
        'couple_id': coupleId,
        'created_by': createdBy,
        'title': title.trim(),
        'description': description.trim(),
        'event_type': eventType,
        'event_date': eventDate.toUtc().toIso8601String(),
        'reminder_minutes_before': reminderMinutesBefore,
      });
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> updateCalendarEvent({
    required String eventId,
    required String title,
    required String description,
    required String eventType,
    required DateTime eventDate,
    int reminderMinutesBefore = 30,
  }) async {
    try {
      await _client
          .from('shared_calendar_events')
          .update({
            'title': title.trim(),
            'description': description.trim(),
            'event_type': eventType,
            'event_date': eventDate.toUtc().toIso8601String(),
            'reminder_minutes_before': reminderMinutesBefore,
          })
          .eq('id', eventId);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> deleteCalendarEvent(String eventId) async {
    try {
      await _client
          .from('shared_calendar_events')
          .delete()
          .eq('id', eventId);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> upsertConsentRecords({
    required String uid,
    required bool shareRoutines,
    required bool shareLocation,
    required bool backgroundLocation,
    required bool receiveRingRequests,
    required bool allowCameraAssistance,
    required bool notificationsEnabled,
    required bool sharedCalendarEnabled,
  }) async {
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _client.from('consent_records').upsert({
        'user_id': uid,
        'share_routines': shareRoutines,
        'share_location': shareLocation,
        'background_location': backgroundLocation,
        'receive_ring_requests': receiveRingRequests,
        'allow_camera_assistance': allowCameraAssistance,
        'notifications_enabled': notificationsEnabled,
        'shared_calendar_enabled': sharedCalendarEnabled,
        if (shareRoutines) 'routines_consented_at': nowIso,
        if (shareLocation) 'location_consented_at': nowIso,
        if (receiveRingRequests) 'ring_consented_at': nowIso,
        if (allowCameraAssistance) 'camera_consented_at': nowIso,
      });

      await _client.from('routine_sharing_settings').upsert({
        'user_id': uid,
        'share_routines': shareRoutines,
        'share_completion_alerts': shareRoutines,
      });
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }
}
