import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import '../domain/routine.dart';
import 'routines_controller.dart';

/// Routine tab: Personal routines, Partner shared routines, and Smart Alarms.
class RoutinesScreen extends ConsumerWidget {
  const RoutinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Routines & Alarms'),
          actions: [
            IconButton(
              tooltip: 'New Routine',
              onPressed: () => context.push('/routines/edit'),
              icon: const Icon(Icons.add_task_rounded),
            ),
            IconButton(
              tooltip: 'New Alarm',
              onPressed: () => context.push('/alarms/edit'),
              icon: const Icon(Icons.alarm_add_rounded),
            ),
          ],
          bottom: const TabBar(
            indicatorColor: AppColors.primary,
            labelColor: AppColors.primary,
            tabs: [
              Tab(text: 'My Routine'),
              Tab(text: 'Partner'),
              Tab(text: 'Alarms'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _MyRoutinesTab(),
            _PartnerRoutinesTab(),
            _AlarmsTab(),
          ],
        ),
      ),
    );
  }
}

class _MyRoutinesTab extends ConsumerWidget {
  const _MyRoutinesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(myRoutinesProvider).valueOrNull ?? const [];
    final completions =
        ref.watch(myCompletionsProvider).valueOrNull ?? const [];
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final dateKey = todayDateKey();
    final weekday = DateTime.now().weekday;

    final dailyPercent = computeDailyCompletionPercent(
      routines: routines,
      completions: completions,
      dateKey: dateKey,
      weekday: weekday,
    );
    final weeklyDone = computePeriodCompletedCount(
      completions: completions,
      days: 7,
    );
    final monthlyDone = computePeriodCompletedCount(
      completions: completions,
      days: 30,
    );

    final statusByRoutine = <String, RoutineCompletionStatus>{
      for (final c in completions.where((c) => c.completedDate == dateKey))
        c.routineId: c.status,
    };

    return ListView(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      children: [
        AppCard(
          gradient: LinearGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.14),
              AppColors.secondary.withValues(alpha: 0.12),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Today’s Progress', style: context.textTheme.titleMedium),
                  Text(
                    '$dailyPercent%',
                    style: context.textTheme.headlineMedium?.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.spacingSm),
              LinearProgressIndicator(
                value: dailyPercent / 100.0,
                minHeight: 8,
                borderRadius: BorderRadius.circular(AppConstants.radiusPill),
                color: AppColors.primary,
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Text(
                '7-day completions: $weeklyDone   •   30-day completions: $monthlyDone',
                style: context.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppConstants.spacingMd),
        if (routines.isEmpty)
          AppCard(
            child: Column(
              children: [
                const Icon(
                  Icons.wb_sunny_outlined,
                  size: 48,
                  color: AppColors.primary,
                ),
                const SizedBox(height: AppConstants.spacingSm),
                Text(
                  'No personal routines yet',
                  style: context.textTheme.titleLarge,
                ),
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  'Tap + above to create your first routine.',
                  style: context.textTheme.bodyMedium,
                ),
              ],
            ),
          )
        else
          ...routines.map((routine) {
            final status =
                statusByRoutine[routine.id] ?? RoutineCompletionStatus.pending;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppConstants.spacingSm),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                routine.title,
                                style: context.textTheme.titleMedium,
                              ),
                              Text(
                                '${routine.category} • ${routine.scheduledTime}${routine.isShared ? " • Shared" : ""}',
                                style: context.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'edit') {
                              context.push('/routines/edit', extra: routine);
                            } else if (action == 'delete') {
                              await ref
                                  .read(routinesRepositoryProvider)
                                  .deleteRoutine(routine.id);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (routine.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        routine.description,
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: AppConstants.spacingSm),
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Completed'),
                          selected:
                              status == RoutineCompletionStatus.completed,
                          onSelected: uid == null
                              ? null
                              : (_) => ref
                                    .read(routinesRepositoryProvider)
                                    .setCompletionStatus(
                                      uid: uid,
                                      routineId: routine.id,
                                      dateKey: dateKey,
                                      status:
                                          status ==
                                              RoutineCompletionStatus
                                                  .completed
                                          ? RoutineCompletionStatus.pending
                                          : RoutineCompletionStatus.completed,
                                    ),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Skip'),
                          selected: status == RoutineCompletionStatus.skipped,
                          onSelected: uid == null
                              ? null
                              : (_) => ref
                                    .read(routinesRepositoryProvider)
                                    .setCompletionStatus(
                                      uid: uid,
                                      routineId: routine.id,
                                      dateKey: dateKey,
                                      status:
                                          status ==
                                              RoutineCompletionStatus.skipped
                                          ? RoutineCompletionStatus.pending
                                          : RoutineCompletionStatus.skipped,
                                    ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _PartnerRoutinesTab extends ConsumerWidget {
  const _PartnerRoutinesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final sharedRoutines =
        ref.watch(partnerSharedRoutinesProvider).valueOrNull ?? const [];
    final partnerCompletions =
        ref.watch(partnerCompletionsProvider).valueOrNull ?? const [];
    final mySettings = ref.watch(mySharingSettingsProvider).valueOrNull;
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final dateKey = todayDateKey();

    final statusByRoutine = <String, RoutineCompletionStatus>{
      for (final c
          in partnerCompletions.where((c) => c.completedDate == dateKey))
        c.routineId: c.status,
    };

    final percent = computeDailyCompletionPercent(
      routines: sharedRoutines,
      completions: partnerCompletions,
      dateKey: dateKey,
      weekday: DateTime.now().weekday,
    );

    return ListView(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      children: [
        if (uid != null)
          AppCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Share My Routines with Partner'),
              subtitle: const Text(
                'You can enable or revoke routine sharing anytime',
              ),
              value: mySettings?.shareRoutines ?? false,
              onChanged: (val) => ref
                  .read(routinesRepositoryProvider)
                  .setRoutineSharing(
                    uid: uid,
                    shareRoutines: val,
                    shareCompletionAlerts:
                        mySettings?.shareCompletionAlerts ?? val,
                  ),
            ),
          ),
        const SizedBox(height: AppConstants.spacingMd),
        if (partner == null)
          AppCard(
            child: Text(
              'Connect with your partner to see routines they explicitly share with you.',
              style: context.textTheme.bodyMedium,
            ),
          )
        else if (sharedRoutines.isEmpty)
          AppCard(
            child: Text(
              '${partner.displayName} has not shared any routines yet.',
              style: context.textTheme.bodyMedium,
            ),
          )
        else ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${partner.displayName} • $percent% Today',
                  style: context.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Last synced: ${DateFormat('h:mm a').format(DateTime.now())}',
                  style: context.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingSm),
          ...sharedRoutines.map((routine) {
            final status =
                statusByRoutine[routine.id] ?? RoutineCompletionStatus.pending;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppConstants.spacingSm),
              child: AppCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(routine.title),
                  subtitle: Text('${routine.category} • ${routine.scheduledTime}'),
                  trailing: Chip(label: Text(status.name.toUpperCase())),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _AlarmsTab extends ConsumerWidget {
  const _AlarmsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarms = ref.watch(myAlarmsProvider).valueOrNull ?? const [];

    if (alarms.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: AppCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.alarm_outlined,
                  size: 48,
                  color: AppColors.primary,
                ),
                const SizedBox(height: AppConstants.spacingSm),
                Text(
                  'No alarms scheduled',
                  style: context.textTheme.titleLarge,
                ),
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  'Tap the alarm + button above to schedule a smart alarm.',
                  style: context.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppConstants.spacingMd),
      itemCount: alarms.length,
      itemBuilder: (context, index) {
        final alarm = alarms[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppConstants.spacingSm),
          child: AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            alarm.alarmTime,
                            style: context.textTheme.headlineMedium,
                          ),
                          Text(
                            '${alarm.title} • ${alarm.soundName}',
                            style: context.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: alarm.isEnabled,
                      onChanged: (val) => ref
                          .read(alarmsRepositoryProvider)
                          .toggleAlarm(alarm: alarm, enabled: val),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () async {
                        await ref
                            .read(alarmsRepositoryProvider)
                            .snoozeAlarm(alarm);
                        if (context.mounted) {
                          context.showSnackBar('Snoozed for 10 minutes.');
                        }
                      },
                      child: const Text('Snooze 10m'),
                    ),
                    TextButton(
                      onPressed: () =>
                          context.push('/alarms/edit', extra: alarm),
                      child: const Text('Edit'),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(alarmsRepositoryProvider).deleteAlarm(alarm),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
