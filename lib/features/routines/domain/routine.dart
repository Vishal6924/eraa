enum RoutineCompletionStatus {
  pending,
  completed,
  skipped;

  static RoutineCompletionStatus fromString(String? value) {
    return switch (value) {
      'completed' => RoutineCompletionStatus.completed,
      'skipped' => RoutineCompletionStatus.skipped,
      _ => RoutineCompletionStatus.pending,
    };
  }
}

abstract final class RoutineCategories {
  static const List<String> defaults = [
    'Wake Up',
    'Exercise',
    'Breakfast',
    'Water',
    'Work',
    'Medication',
    'Study',
    'Sleep',
    'Custom',
  ];
}

class PersonalRoutine {
  const PersonalRoutine({
    required this.id,
    required this.userId,
    required this.title,
    required this.description,
    required this.category,
    required this.scheduledTime,
    required this.repeatDays,
    required this.isShared,
    required this.isEnabled,
    required this.reminderEnabled,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String description;
  final String category;
  final String scheduledTime; // HH:mm
  final List<int> repeatDays; // 1 = Mon ... 7 = Sun
  final bool isShared;
  final bool isEnabled;
  final bool reminderEnabled;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool isScheduledForWeekday(int weekday) =>
      isEnabled && (repeatDays.isEmpty || repeatDays.contains(weekday));

  int get hour {
    final parts = scheduledTime.split(':');
    return int.tryParse(parts.first) ?? 8;
  }

  int get minute {
    final parts = scheduledTime.split(':');
    return parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  }

  factory PersonalRoutine.fromSupabaseMap(Map<String, dynamic> data) {
    final rawDays = data['repeat_days'];
    final days = rawDays is List
        ? rawDays.map((e) => (e as num).toInt()).toList(growable: false)
        : const [1, 2, 3, 4, 5, 6, 7];

    return PersonalRoutine(
      id: (data['id'] as String?) ?? '',
      userId: (data['user_id'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      category: (data['category'] as String?) ?? 'Wake Up',
      scheduledTime: (data['scheduled_time'] as String?) ?? '08:00',
      repeatDays: days,
      isShared: (data['is_shared'] as bool?) ?? false,
      isEnabled: (data['is_enabled'] as bool?) ?? true,
      reminderEnabled: (data['reminder_enabled'] as bool?) ?? true,
      createdAt: _parseDate(data['created_at']),
      updatedAt: _parseDate(data['updated_at']),
    );
  }

  static DateTime? _parseDate(Object? v) =>
      v is String ? DateTime.tryParse(v) : (v is DateTime ? v : null);
}

class RoutineCompletion {
  const RoutineCompletion({
    required this.id,
    required this.routineId,
    required this.userId,
    required this.completedDate,
    required this.status,
    this.completedAt,
    this.note,
  });

  final String id;
  final String routineId;
  final String userId;
  final String completedDate; // yyyy-MM-dd
  final RoutineCompletionStatus status;
  final DateTime? completedAt;
  final String? note;

  factory RoutineCompletion.fromSupabaseMap(Map<String, dynamic> data) {
    return RoutineCompletion(
      id: (data['id'] as String?) ?? '',
      routineId: (data['routine_id'] as String?) ?? '',
      userId: (data['user_id'] as String?) ?? '',
      completedDate: (data['completed_date'] as String?) ?? '',
      status: RoutineCompletionStatus.fromString(data['status'] as String?),
      completedAt: data['completed_at'] is String
          ? DateTime.tryParse(data['completed_at'] as String)
          : null,
      note: data['note'] as String?,
    );
  }
}

class RoutineSharingSettings {
  const RoutineSharingSettings({
    required this.userId,
    required this.shareRoutines,
    required this.shareCompletionAlerts,
    this.updatedAt,
  });

  final String userId;
  final bool shareRoutines;
  final bool shareCompletionAlerts;
  final DateTime? updatedAt;

  factory RoutineSharingSettings.fromSupabaseMap(Map<String, dynamic> data) {
    return RoutineSharingSettings(
      userId: (data['user_id'] as String?) ?? '',
      shareRoutines: (data['share_routines'] as bool?) ?? false,
      shareCompletionAlerts:
          (data['share_completion_alerts'] as bool?) ?? false,
      updatedAt: data['updated_at'] is String
          ? DateTime.tryParse(data['updated_at'] as String)
          : null,
    );
  }
}
