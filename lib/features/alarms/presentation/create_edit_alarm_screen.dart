import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/notification_service.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../routines/presentation/routines_controller.dart';
import '../domain/smart_alarm.dart';

class CreateEditAlarmScreen extends ConsumerStatefulWidget {
  const CreateEditAlarmScreen({super.key, this.existing});

  final SmartAlarm? existing;

  @override
  ConsumerState<CreateEditAlarmScreen> createState() =>
      _CreateEditAlarmScreenState();
}

class _CreateEditAlarmScreenState extends ConsumerState<CreateEditAlarmScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late TimeOfDay _time;
  late Set<int> _repeatDays;
  late String _soundName;
  late bool _vibration;
  bool _saving = false;

  static const _sounds = ['default', 'gentle_chime', 'morning_rose', 'soft_bell'];
  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _titleController = TextEditingController(text: a?.title ?? '');
    _time = a != null
        ? TimeOfDay(hour: a.hour, minute: a.minute)
        : const TimeOfDay(hour: 6, minute: 30);
    _repeatDays = (a?.repeatDays ?? [1, 2, 3, 4, 5, 6, 7]).toSet();
    _soundName = a?.soundName ?? 'default';
    _vibration = a?.vibration ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (uid == null) return;

    setState(() => _saving = true);
    await NotificationService.instance.requestPermissions();

    final formattedTime =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    final days = _repeatDays.isEmpty
        ? [1, 2, 3, 4, 5, 6, 7]
        : (_repeatDays.toList()..sort());

    try {
      final repo = ref.read(alarmsRepositoryProvider);
      if (widget.existing == null) {
        await repo.createAlarm(
          uid: uid,
          title: _titleController.text,
          alarmTime: formattedTime,
          repeatDays: days,
          soundName: _soundName,
          vibration: _vibration,
        );
      } else {
        await repo.updateAlarm(
          id: widget.existing!.id,
          title: _titleController.text,
          alarmTime: formattedTime,
          repeatDays: days,
          soundName: _soundName,
          vibration: _vibration,
          isEnabled: widget.existing!.isEnabled,
        );
      }
      if (mounted) {
        context.showSnackBar('Alarm scheduled.');
        context.pop();
      }
    } on AppException catch (e) {
      if (mounted) context.showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit Alarm' : 'New Smart Alarm')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppConstants.spacingMd),
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Alarm Label',
                  hintText: 'e.g. Wake Up',
                ),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Label is required' : null,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.radiusMd),
                  side: BorderSide(color: context.colorScheme.outline),
                ),
                leading: const Icon(
                  Icons.alarm_rounded,
                  color: AppColors.primary,
                ),
                title: const Text('Alarm Time'),
                trailing: Text(
                  _time.format(context),
                  style: context.textTheme.headlineMedium,
                ),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _time,
                  );
                  if (picked != null) setState(() => _time = picked);
                },
              ),
              const SizedBox(height: AppConstants.spacingMd),
              Text('Repeat Days', style: context.textTheme.titleSmall),
              const SizedBox(height: AppConstants.spacingSm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(7, (index) {
                  final day = index + 1;
                  return FilterChip(
                    label: Text(_dayLabels[index]),
                    selected: _repeatDays.contains(day),
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _repeatDays.add(day);
                        } else {
                          _repeatDays.remove(day);
                        }
                      });
                    },
                  );
                }),
              ),
              const SizedBox(height: AppConstants.spacingMd),
              DropdownButtonFormField<String>(
                initialValue: _soundName,
                decoration: const InputDecoration(labelText: 'Alarm Sound'),
                items: _sounds
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(s.replaceAll('_', ' ').toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _soundName = v);
                },
              ),
              const SizedBox(height: AppConstants.spacingSm),
              SwitchListTile(
                title: const Text('Vibration'),
                value: _vibration,
                onChanged: (v) => setState(() => _vibration = v),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Text(
                'Note: Alarm delivery respects Android/iOS notification permissions, battery optimization, and silent/Do Not Disturb settings.',
                style: context.textTheme.bodySmall,
              ),
              const SizedBox(height: AppConstants.spacingLg),
              GradientButton(
                label: isEdit ? 'Update Alarm' : 'Save Alarm',
                isLoading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
