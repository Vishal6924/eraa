import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/supabase_error_mapper.dart';
import '../../../core/services/notification_service.dart';
import '../domain/smart_alarm.dart';

abstract class AlarmsRepository {
  Stream<List<SmartAlarm>> watchMyAlarms(String uid);

  Future<void> createAlarm({
    required String uid,
    required String title,
    required String alarmTime,
    required List<int> repeatDays,
    required String soundName,
    required bool vibration,
  });

  Future<void> updateAlarm({
    required String id,
    required String title,
    required String alarmTime,
    required List<int> repeatDays,
    required String soundName,
    required bool vibration,
    required bool isEnabled,
  });

  Future<void> toggleAlarm({required SmartAlarm alarm, required bool enabled});
  Future<void> snoozeAlarm(SmartAlarm alarm);
  Future<void> deleteAlarm(SmartAlarm alarm);
}

class SupabaseAlarmsRepository implements AlarmsRepository {
  SupabaseAlarmsRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<List<SmartAlarm>> watchMyAlarms(String uid) {
    return _client
        .from('smart_alarms')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('alarm_time', ascending: true)
        .map((rows) => rows.map(SmartAlarm.fromSupabaseMap).toList());
  }

  @override
  Future<void> createAlarm({
    required String uid,
    required String title,
    required String alarmTime,
    required List<int> repeatDays,
    required String soundName,
    required bool vibration,
  }) async {
    try {
      final inserted = await _client
          .from('smart_alarms')
          .insert({
            'user_id': uid,
            'title': title.trim(),
            'alarm_time': alarmTime,
            'repeat_days': repeatDays,
            'sound_name': soundName,
            'vibration': vibration,
            'is_enabled': true,
          })
          .select()
          .single();

      final alarm = SmartAlarm.fromSupabaseMap(inserted);
      await NotificationService.instance.scheduleDaily(
        id: alarm.notificationId,
        title: alarm.title,
        body: 'Togetherly Alarm • ${alarm.alarmTime}',
        hour: alarm.hour,
        minute: alarm.minute,
        isAlarm: true,
      );
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> updateAlarm({
    required String id,
    required String title,
    required String alarmTime,
    required List<int> repeatDays,
    required String soundName,
    required bool vibration,
    required bool isEnabled,
  }) async {
    try {
      await _client
          .from('smart_alarms')
          .update({
            'title': title.trim(),
            'alarm_time': alarmTime,
            'repeat_days': repeatDays,
            'sound_name': soundName,
            'vibration': vibration,
            'is_enabled': isEnabled,
          })
          .eq('id', id);

      final notifId = id.hashCode & 0x7fffffff;
      if (isEnabled) {
        final parts = alarmTime.split(':');
        await NotificationService.instance.scheduleDaily(
          id: notifId,
          title: title.trim(),
          body: 'Togetherly Alarm • $alarmTime',
          hour: int.tryParse(parts.first) ?? 7,
          minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
          isAlarm: true,
        );
      } else {
        await NotificationService.instance.cancel(notifId);
      }
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }

  @override
  Future<void> toggleAlarm({
    required SmartAlarm alarm,
    required bool enabled,
  }) async {
    await updateAlarm(
      id: alarm.id,
      title: alarm.title,
      alarmTime: alarm.alarmTime,
      repeatDays: alarm.repeatDays,
      soundName: alarm.soundName,
      vibration: alarm.vibration,
      isEnabled: enabled,
    );
  }

  @override
  Future<void> snoozeAlarm(SmartAlarm alarm) async {
    await NotificationService.instance.scheduleSnooze(
      id: alarm.notificationId,
      title: alarm.title,
      body: 'Snoozed Togetherly Alarm',
    );
  }

  @override
  Future<void> deleteAlarm(SmartAlarm alarm) async {
    try {
      await _client.from('smart_alarms').delete().eq('id', alarm.id);
      await NotificationService.instance.cancel(alarm.notificationId);
    } catch (error) {
      throw SupabaseErrorMapper.map(error);
    }
  }
}
