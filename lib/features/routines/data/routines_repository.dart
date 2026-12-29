import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/supabase_error_mapper.dart';
import '../../../core/services/notification_service.dart';
import '../domain/routine.dart';

abstract class RoutinesRepository {
  Stream<List<PersonalRoutine>> watchMyRoutines(String uid);
  Stream<List<RoutineCompletion>> watchUserCompletions(String uid);
  Stream<List<PersonalRoutine>> watchPartnerSharedRoutines(String partnerUid);
  Stream<RoutineSharingSettings?> watchSharingSettings(String uid);

  Future<void> createRoutine({
    required String uid,
    required String title,
    required String description,
    required String category,
    required String scheduledTime,
    required List<int> repeatDays,
    required bool isShared,
    required bool reminderEnabled,
  });

  Future<void> updateRoutine({
    required String id,
    required String title,
    required String description,
    required String category,
    required String scheduledTime,
    required List<int> repeatDays,
    required bool isShared,
    required bool isEnabled,
    required bool reminderEnabled,
  });

  Future<void> deleteRoutine(String id);

  Future<void> setCompletionStatus({
    required String uid,
    required String routineId,
    required String dateKey,
    required RoutineCompletionStatus status,
    String? note,
  });

  Future<void> setRoutineSharing({
    required String uid,
    required bool shareRoutines,
    required bool shareCompletionAlerts,
  });
}

class SupabaseRoutinesRepository implements RoutinesRepository {
  SupabaseRoutinesRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<List<PersonalRoutine>> watchMyRoutines(String uid) {
    return _client
        .from('personal_routines')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('scheduled_time', ascending: true)
        .map((rows) => rows.map(PersonalRoutine.fromSupabaseMap).toList());
  }

  @override
  Stream<List<RoutineCompletion>> watchUserCompletions(String uid) {
    return _client
        .from('routine_completions')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .map((rows) => rows.map(RoutineCompletion.fromSupabaseMap).toList());
  }

  @override
  Stream<List<PersonalRoutine>> watchPartnerSharedRoutines(String partnerUid) {
    return _client
        .from('personal_routines')
        .stream(primaryKey: ['id'])
        .eq('user_id', partnerUid)
        .order('scheduled_time', ascending: true)
        .map(
          (rows) => rows
              .where((r) => r['is_shared'] == true)
              .map(PersonalRoutine.fromSupabaseMap)
              .toList(),
        );
  }

  @override
  Stream<RoutineSharingSettings?> watchSharingSettings(String uid) {
    return _client
        .from('routine_sharing_settings')
        .stream(primaryKey: ['user_id'])
        .eq('user_id', uid)
        .map(
          (rows) => rows.isEmpty
              ? null
              : RoutineSharingSettings.fromSupabaseMap(rows.first),
        );
  }

  @override
  Future<void> createRoutine({
    required String uid,
    required String title,
    required String description,
    required String category,
    required String scheduledTime,
    required List<int> repeatDays,
    required bool isShared,
    required bool reminderEnabled,
  }) async {
    try {
      final inserted = await _client
          .from('personal_routines')
          .insert({
            'user_id': uid,
            'title': title.trim(),
            'description': description.trim(),
            'category': category.trim(),
            'scheduled_time': scheduledTime,
            'repeat_days': repeatDays,
            'is_shared': isShared,
            'is_enabled': true,
            'reminder_enabled': reminderEnabled,
          })
          .select()
          .single();

      final routine = PersonalRoutine.fromSupabaseMap(inserted);
      if (routine.reminderEnabled) {
        await NotificationService.instance.scheduleDaily(
          id: routine.id.hashCode & 0x7fffffff,
          title: 'Routine Reminder: ${routine.title}',
          body: routine.description.isNotEmpty
              ? routine.description
              : '${routine.category} at ${routine.scheduledTime}',
          hour: routine.hour,
          minute: routine.minute,
        );
      }
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> updateRoutine({
    required String id,
    required String title,
    required String description,
    required String category,
    required String scheduledTime,
    required List<int> repeatDays,
    required bool isShared,
    required bool isEnabled,
    required bool reminderEnabled,
  }) async {
    try {
      await _client
          .from('personal_routines')
          .update({
            'title': title.trim(),
            'description': description.trim(),
            'category': category.trim(),
            'scheduled_time': scheduledTime,
            'repeat_days': repeatDays,
            'is_shared': isShared,
            'is_enabled': isEnabled,
            'reminder_enabled': reminderEnabled,
          })
          .eq('id', id);

      final notifId = id.hashCode & 0x7fffffff;
      if (isEnabled && reminderEnabled) {
        final parts = scheduledTime.split(':');
        await NotificationService.instance.scheduleDaily(
          id: notifId,
          title: 'Routine Reminder: ${title.trim()}',
          body: description.trim().isNotEmpty
              ? description.trim()
              : '$category at $scheduledTime',
          hour: int.tryParse(parts.first) ?? 8,
          minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
        );
      } else {
        await NotificationService.instance.cancel(notifId);
      }
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> deleteRoutine(String id) async {
    try {
      await _client.from('personal_routines').delete().eq('id', id);
      await NotificationService.instance.cancel(id.hashCode & 0x7fffffff);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> setCompletionStatus({
    required String uid,
    required String routineId,
    required String dateKey,
    required RoutineCompletionStatus status,
    String? note,
  }) async {
    try {
      await _client.from('routine_completions').upsert({
        'routine_id': routineId,
        'user_id': uid,
        'completed_date': dateKey,
        'status': status.name,
        'completed_at': status == RoutineCompletionStatus.completed
            ? DateTime.now().toUtc().toIso8601String()
            : null,
        'note': note,
      }, onConflict: 'routine_id,completed_date');
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> setRoutineSharing({
    required String uid,
    required bool shareRoutines,
    required bool shareCompletionAlerts,
  }) async {
    try {
      await _client.from('routine_sharing_settings').upsert({
        'user_id': uid,
        'share_routines': shareRoutines,
        'share_completion_alerts': shareCompletionAlerts,
      });
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }
}
