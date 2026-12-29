import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/togetherly_logo.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../location/presentation/location_controller.dart';
import '../../partner_care/presentation/care_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import '../../routines/presentation/routines_controller.dart';

/// Home tab: Togetherly Daily Overview wired to live Riverpod & Supabase streams.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _greetingForHour(int hour) {
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final greeting = _greetingForHour(DateTime.now().hour);
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final user = ref.watch(authStateProvider).valueOrNull;
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final couple = ref.watch(coupleConnectionProvider).valueOrNull;
    final outgoing = ref.watch(outgoingPendingInvitationProvider).valueOrNull;
    final incoming = ref.watch(incomingPendingInvitationProvider).valueOrNull;

    final myRoutines = ref.watch(myRoutinesProvider).valueOrNull ?? const [];
    final myCompletions =
        ref.watch(myCompletionsProvider).valueOrNull ?? const [];
    final partnerRoutines =
        ref.watch(partnerSharedRoutinesProvider).valueOrNull ?? const [];
    final partnerCompletions =
        ref.watch(partnerCompletionsProvider).valueOrNull ?? const [];
    final myAlarms = ref.watch(myAlarmsProvider).valueOrNull ?? const [];
    final myLocSession = ref.watch(myLocationSessionProvider).valueOrNull;
    final events =
        ref.watch(sharedCalendarEventsProvider).valueOrNull ?? const [];
    final messages = ref.watch(careMessagesProvider).valueOrNull ?? const [];

    final dateKey = todayDateKey();
    final weekday = DateTime.now().weekday;
    final myPercent = computeDailyCompletionPercent(
      routines: myRoutines,
      completions: myCompletions,
      dateKey: dateKey,
      weekday: weekday,
    );
    final partnerPercent = computeDailyCompletionPercent(
      routines: partnerRoutines,
      completions: partnerCompletions,
      dateKey: dateKey,
      weekday: weekday,
    );

    final enabledAlarms = myAlarms.where((a) => a.isEnabled).toList();
    final nextAlarmText =
        enabledAlarms.isNotEmpty ? enabledAlarms.first.alarmTime : 'None';
    final nextAlarmSub =
        enabledAlarms.isNotEmpty ? enabledAlarms.first.title : 'Tap to configure';

    final isSharingLoc = myLocSession?.isActiveNow ?? false;

    final firstName = (profile?.displayName ?? user?.displayName ?? '')
        .trim()
        .split(' ')
        .first;
    final greetingLine =
        firstName.isNotEmpty ? '$greeting, $firstName ❤️' : '$greeting ❤️';

    final isConnected = couple != null && couple.isConnected && partner != null;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppConstants.spacingMd,
        title: Row(
          children: [
            const TogetherlyLogo(size: 32),
            const SizedBox(width: AppConstants.spacingSm),
            Text(AppConstants.appName, style: context.textTheme.titleLarge),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Privacy & Permissions',
            onPressed: () => context.push('/privacy'),
            icon: const Icon(Icons.shield_outlined),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          Text(greetingLine, style: context.textTheme.displayMedium),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            'Togetherly Daily Overview',
            style: context.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppConstants.spacingLg),
          AppCard(
            onTap: () {
              if (isConnected) {
                context.push('/partner/profile');
              } else if (incoming != null) {
                context.push('/partner/incoming-request');
              } else if (outgoing != null) {
                context.push('/partner/invite');
              } else {
                context.push('/partner/connect');
              }
            },
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withValues(alpha: 0.14),
                AppColors.secondary.withValues(alpha: 0.12),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isConnected ? Icons.favorite_rounded : Icons.link_rounded,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppConstants.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isConnected
                            ? 'Connected with ${partner.displayName}'
                            : incoming != null
                            ? 'Incoming Partner Request'
                            : outgoing != null
                            ? 'Invitation Pending'
                            : 'Partner Not Connected Yet',
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isConnected
                            ? 'Tap to view partner profile or manage connection.'
                            : incoming != null
                            ? 'Tap to accept or decline the connection request.'
                            : outgoing != null
                            ? 'Tap to view invitation status or cancel.'
                            : 'Tap to generate or enter an invitation code.',
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          Row(
            children: [
              Expanded(
                child: _SummaryMetricCard(
                  icon: Icons.check_circle_outline_rounded,
                  iconColor: AppColors.primary,
                  title: 'My Routine',
                  value: '$myPercent%',
                  subtitle: '${myRoutines.length} routines',
                  onTap: () => context.go('/routines'),
                ),
              ),
              const SizedBox(width: AppConstants.spacingMd),
              Expanded(
                child: _SummaryMetricCard(
                  icon: Icons.favorite_outline_rounded,
                  iconColor: AppColors.secondaryDark,
                  title: 'Partner Routine',
                  value: isConnected ? '$partnerPercent%' : '—',
                  subtitle: isConnected
                      ? '${partnerRoutines.length} shared'
                      : 'Awaiting connection',
                  onTap: () => context.go('/routines'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMd),
          Row(
            children: [
              Expanded(
                child: _SummaryMetricCard(
                  icon: Icons.alarm_rounded,
                  iconColor: AppColors.accent,
                  title: 'Next Alarm',
                  value: nextAlarmText,
                  subtitle: nextAlarmSub,
                  onTap: () => context.go('/routines'),
                ),
              ),
              const SizedBox(width: AppConstants.spacingMd),
              Expanded(
                child: _SummaryMetricCard(
                  icon: Icons.location_on_outlined,
                  iconColor: AppColors.info,
                  title: 'Location',
                  value: isSharingLoc ? 'Active' : 'Off',
                  subtitle: isSharingLoc
                      ? 'Sharing enabled'
                      : 'Mutual consent off',
                  onTap: () => context.go('/location'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingLg),
          Text('Upcoming Shared Events', style: context.textTheme.titleMedium),
          const SizedBox(height: AppConstants.spacingSm),
          if (events.isEmpty)
            AppCard(
              onTap: () => context.push('/care/calendar'),
              child: Row(
                children: [
                  Icon(
                    Icons.event_available_outlined,
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppConstants.spacingMd),
                  Expanded(
                    child: Text(
                      'No upcoming shared events. Tap to open Shared Calendar.',
                      style: context.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            )
          else
            AppCard(
              onTap: () => context.push('/care/calendar'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: events
                    .take(2)
                    .map(
                      (ev) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '• ${ev.title} (${DateFormat('MMM d').format(ev.eventDate.toLocal())})',
                          style: context.textTheme.bodyMedium,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          if (messages.isNotEmpty) ...[
            const SizedBox(height: AppConstants.spacingLg),
            Text('Latest Care Message', style: context.textTheme.titleMedium),
            const SizedBox(height: AppConstants.spacingSm),
            AppCard(
              onTap: () => context.go('/care'),
              child: Text(
                messages.first.content,
                style: context.textTheme.bodyLarge,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 24),
          const SizedBox(height: AppConstants.spacingSm),
          Text(title, style: context.textTheme.labelMedium),
          const SizedBox(height: 2),
          Text(value, style: context.textTheme.headlineMedium),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: context.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
