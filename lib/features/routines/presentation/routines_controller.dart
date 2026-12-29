import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../alarms/data/alarms_repository.dart';
import '../../alarms/domain/smart_alarm.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import '../data/routines_repository.dart';
import '../domain/routine.dart';

final routinesRepositoryProvider = Provider<RoutinesRepository>((ref) {
  return SupabaseRoutinesRepository(ref.watch(supabaseClientProvider));
});

final alarmsRepositoryProvider = Provider<AlarmsRepository>((ref) {
  return SupabaseAlarmsRepository(ref.watch(supabaseClientProvider));
});

final myRoutinesProvider = StreamProvider<List<PersonalRoutine>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(const []);
  return ref.watch(routinesRepositoryProvider).watchMyRoutines(user.uid);
});

final myCompletionsProvider = StreamProvider<List<RoutineCompletion>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(const []);
  return ref.watch(routinesRepositoryProvider).watchUserCompletions(user.uid);
});

final mySharingSettingsProvider = StreamProvider<RoutineSharingSettings?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(null);
  return ref.watch(routinesRepositoryProvider).watchSharingSettings(user.uid);
});

final partnerSharedRoutinesProvider = StreamProvider<List<PersonalRoutine>>((
  ref,
) {
  final partner = ref.watch(partnerProfileProvider).valueOrNull;
  if (partner == null) return Stream.value(const []);
  return ref
      .watch(routinesRepositoryProvider)
      .watchPartnerSharedRoutines(partner.uid);
});

final partnerCompletionsProvider = StreamProvider<List<RoutineCompletion>>((
  ref,
) {
  final partner = ref.watch(partnerProfileProvider).valueOrNull;
  if (partner == null) return Stream.value(const []);
  return ref
      .watch(routinesRepositoryProvider)
      .watchUserCompletions(partner.uid);
});

final myAlarmsProvider = StreamProvider<List<SmartAlarm>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(const []);
  return ref.watch(alarmsRepositoryProvider).watchMyAlarms(user.uid);
});

String todayDateKey() => DateFormat('yyyy-MM-dd').format(DateTime.now());

/// Computes daily completion percentage (0..100) for scheduled routines.
int computeDailyCompletionPercent({
  required List<PersonalRoutine> routines,
  required List<RoutineCompletion> completions,
  required String dateKey,
  required int weekday,
}) {
  final due = routines.where((r) => r.isScheduledForWeekday(weekday)).toList();
  if (due.isEmpty) return 0;

  final completedIds = completions
      .where(
        (c) =>
            c.completedDate == dateKey &&
            c.status == RoutineCompletionStatus.completed,
      )
      .map((c) => c.routineId)
      .toSet();

  final doneCount = due.where((r) => completedIds.contains(r.id)).length;
  return ((doneCount / due.length) * 100).round();
}

/// Computes completion count over the last [days] days for weekly/monthly summaries.
int computePeriodCompletedCount({
  required List<RoutineCompletion> completions,
  required int days,
  DateTime? now,
}) {
  final cutoff = (now ?? DateTime.now()).subtract(Duration(days: days));
  final cutoffKey = DateFormat('yyyy-MM-dd').format(cutoff);
  return completions
      .where(
        (c) =>
            c.status == RoutineCompletionStatus.completed &&
            c.completedDate.compareTo(cutoffKey) >= 0,
      )
      .length;
}
