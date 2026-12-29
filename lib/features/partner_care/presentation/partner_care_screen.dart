import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import 'care_controller.dart';

/// Care tab: Quick caring messages, shared notes/reminders, and Shared Calendar.
class PartnerCareScreen extends ConsumerStatefulWidget {
  const PartnerCareScreen({super.key});

  @override
  ConsumerState<PartnerCareScreen> createState() => _PartnerCareScreenState();
}

class _PartnerCareScreenState extends ConsumerState<PartnerCareScreen> {
  final _messageController = TextEditingController();
  String _selectedType = 'custom';
  bool _sending = false;

  static const _presets = [
    'Good morning ❤️',
    'Have you eaten?',
    'Take a little break.',
    "Don't forget your water.",
    'Take care of yourself.',
    'Good night ❤️',
    'I am thinking about you.',
  ];

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send(String content, String type) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    final coupleId = ref.read(coupleConnectionProvider).valueOrNull?.coupleId;
    final partnerUid = ref.read(partnerProfileProvider).valueOrNull?.uid;
    if (uid == null || coupleId == null || partnerUid == null) return;

    setState(() => _sending = true);
    try {
      await ref
          .read(careRepositoryProvider)
          .sendCareMessage(
            coupleId: coupleId,
            senderId: uid,
            recipientId: partnerUid,
            messageType: type,
            content: trimmed,
          );
      if (type != 'quick') _messageController.clear();
      if (mounted) context.showSnackBar('Sent with care ❤️');
    } on AppException catch (e) {
      if (mounted) context.showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final messages = ref.watch(careMessagesProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Partner Care'),
        actions: [
          IconButton(
            tooltip: 'Shared Calendar',
            onPressed: () => context.push('/care/calendar'),
            icon: const Icon(Icons.calendar_month_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          AppCard(
            onTap: () => context.push('/care/calendar'),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_rounded,
                  color: AppColors.secondaryDark,
                  size: 32,
                ),
                const SizedBox(width: AppConstants.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Shared Calendar & Anniversaries',
                        style: context.textTheme.titleMedium,
                      ),
                      Text(
                        'Manage shared dates, birthdays, and reminders.',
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
          if (partner == null)
            AppCard(
              child: Text(
                'Connect with your partner to send caring messages and shared notes.',
                style: context.textTheme.bodyMedium,
              ),
            )
          else ...[
            Text('Quick Care Messages', style: context.textTheme.titleSmall),
            const SizedBox(height: AppConstants.spacingSm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presets.map((preset) {
                return ActionChip(
                  label: Text(preset),
                  onPressed: _sending ? null : () => _send(preset, 'quick'),
                );
              }).toList(),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'custom', label: Text('Message')),
                      ButtonSegment(value: 'note', label: Text('Note')),
                      ButtonSegment(value: 'reminder', label: Text('Reminder')),
                    ],
                    selected: {_selectedType},
                    onSelectionChanged: (s) =>
                        setState(() => _selectedType = s.first),
                  ),
                  const SizedBox(height: AppConstants.spacingSm),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          decoration: InputDecoration(
                            hintText: 'Write a caring $_selectedType...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending
                            ? null
                            : () => _send(
                                _messageController.text,
                                _selectedType,
                              ),
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            Text('Recent Care History', style: context.textTheme.titleSmall),
            const SizedBox(height: AppConstants.spacingSm),
            if (messages.isEmpty)
              AppCard(
                child: Text(
                  'No care messages yet. Send a quick check-in above!',
                  style: context.textTheme.bodyMedium,
                ),
              )
            else
              ...messages.map((msg) {
                final fromMe = msg.senderId == uid;
                if (!fromMe && !msg.isRead) {
                  Future.microtask(
                    () => ref
                        .read(careRepositoryProvider)
                        .markMessageRead(msg.id),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppConstants.spacingSm),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${fromMe ? "You" : partner.displayName} • ${msg.messageType}',
                              style: context.textTheme.labelMedium,
                            ),
                            Text(
                              '${DateFormat('MMM d, h:mm a').format(msg.createdAt.toLocal())}${fromMe ? (msg.isRead ? " • Read" : " • Sent") : ""}',
                              style: context.textTheme.labelSmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(msg.content, style: context.textTheme.bodyLarge),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}
