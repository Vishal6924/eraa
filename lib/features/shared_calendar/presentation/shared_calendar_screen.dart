import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/notification_service.dart';
import '../../../shared/widgets/app_card.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_care/domain/care_models.dart';
import '../../partner_care/presentation/care_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';

class SharedCalendarScreen extends ConsumerWidget {
  const SharedCalendarScreen({super.key});

  Future<void> _showEventDialog(
    BuildContext context,
    WidgetRef ref, {
    SharedCalendarEvent? existing,
  }) async {
    final coupleId = ref.read(coupleConnectionProvider).valueOrNull?.coupleId;
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (coupleId == null || uid == null) return;

    final titleController = TextEditingController(text: existing?.title ?? '');
    final descController = TextEditingController(
      text: existing?.description ?? '',
    );
    var eventType = existing?.eventType ?? 'shared';
    var eventDate =
        existing?.eventDate ?? DateTime.now().add(const Duration(days: 1));

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'New Shared Event' : 'Edit Event'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descController,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: eventType,
                  decoration: const InputDecoration(labelText: 'Event Type'),
                  items: const [
                    DropdownMenuItem(value: 'shared', child: Text('Shared')),
                    DropdownMenuItem(
                      value: 'anniversary',
                      child: Text('Anniversary'),
                    ),
                    DropdownMenuItem(
                      value: 'birthday',
                      child: Text('Birthday'),
                    ),
                    DropdownMenuItem(
                      value: 'reminder',
                      child: Text('Reminder'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => eventType = v);
                  },
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date'),
                  trailing: Text(DateFormat('MMM d, y').format(eventDate)),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: eventDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setDialogState(() => eventDate = picked);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && titleController.text.trim().isNotEmpty) {
      final repo = ref.read(careRepositoryProvider);
      if (existing == null) {
        await repo.createCalendarEvent(
          coupleId: coupleId,
          createdBy: uid,
          title: titleController.text,
          description: descController.text,
          eventType: eventType,
          eventDate: eventDate,
        );
      } else {
        await repo.updateCalendarEvent(
          eventId: existing.id,
          title: titleController.text,
          description: descController.text,
          eventType: eventType,
          eventDate: eventDate,
        );
      }
      await NotificationService.instance.showImmediate(
        id: titleController.text.hashCode & 0x7fffffff,
        title: 'Shared Calendar Updated',
        body:
            '${titleController.text.trim()} on ${DateFormat('MMM d').format(eventDate)}',
      );
    }

    titleController.dispose();
    descController.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final events =
        ref.watch(sharedCalendarEventsProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Shared Calendar')),
      floatingActionButton: partner == null
          ? null
          : FloatingActionButton(
              onPressed: () => _showEventDialog(context, ref),
              child: const Icon(Icons.add_rounded),
            ),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          if (partner == null)
            AppCard(
              child: Text(
                'Connect with your partner to create and sync shared calendar events.',
                style: context.textTheme.bodyMedium,
              ),
            )
          else if (events.isEmpty)
            AppCard(
              child: Column(
                children: [
                  const Icon(
                    Icons.event_available_outlined,
                    size: 48,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: AppConstants.spacingSm),
                  Text(
                    'No shared events yet',
                    style: context.textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppConstants.spacingXs),
                  Text(
                    'Tap + to add anniversaries, birthdays, or reminders.',
                    style: context.textTheme.bodyMedium,
                  ),
                ],
              ),
            )
          else
            ...events.map(
              (ev) => Padding(
                padding: const EdgeInsets.only(bottom: AppConstants.spacingSm),
                child: AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.event_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(ev.title),
                    subtitle: Text(
                      '${ev.eventType.toUpperCase()} • ${DateFormat('MMM d, y').format(ev.eventDate.toLocal())}${ev.description.isNotEmpty ? "\n${ev.description}" : ""}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) {
                        if (action == 'edit') {
                          _showEventDialog(context, ref, existing: ev);
                        } else if (action == 'delete') {
                          ref
                              .read(careRepositoryProvider)
                              .deleteCalendarEvent(ev.id);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
