class SmartAlarm {
  const SmartAlarm({
    required this.id,
    required this.userId,
    required this.title,
    required this.alarmTime,
    required this.repeatDays,
    required this.soundName,
    required this.vibration,
    required this.isEnabled,
    this.routineId,
  });

  final String id;
  final String userId;
  final String title;
  final String alarmTime; // HH:mm
  final List<int> repeatDays;
  final String soundName;
  final bool vibration;
  final bool isEnabled;
  final String? routineId;

  int get notificationId => id.hashCode & 0x7fffffff;

  int get hour {
    final parts = alarmTime.split(':');
    return int.tryParse(parts.first) ?? 7;
  }

  int get minute {
    final parts = alarmTime.split(':');
    return parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  }

  factory SmartAlarm.fromSupabaseMap(Map<String, dynamic> data) {
    final rawDays = data['repeat_days'];
    final days = rawDays is List
        ? rawDays.map((e) => (e as num).toInt()).toList(growable: false)
        : const [1, 2, 3, 4, 5, 6, 7];

    return SmartAlarm(
      id: (data['id'] as String?) ?? '',
      userId: (data['user_id'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      alarmTime: (data['alarm_time'] as String?) ?? '07:00',
      repeatDays: days,
      soundName: (data['sound_name'] as String?) ?? 'default',
      vibration: (data['vibration'] as bool?) ?? true,
      isEnabled: (data['is_enabled'] as bool?) ?? true,
      routineId: data['routine_id'] as String?,
    );
  }
}
