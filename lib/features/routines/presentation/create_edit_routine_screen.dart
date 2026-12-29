import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../domain/routine.dart';
import 'routines_controller.dart';

class CreateEditRoutineScreen extends ConsumerStatefulWidget {
  const CreateEditRoutineScreen({super.key, this.existing});

  final PersonalRoutine? existing;

  @override
  ConsumerState<CreateEditRoutineScreen> createState() =>
      _CreateEditRoutineScreenState();
}

class _CreateEditRoutineScreenState
    extends ConsumerState<CreateEditRoutineScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _customCategoryController;

  late String _category;
  late TimeOfDay _time;
  late Set<int> _repeatDays;
  late bool _isShared;
  late bool _reminderEnabled;
  bool _saving = false;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _titleController = TextEditingController(text: r?.title ?? '');
    _descriptionController = TextEditingController(text: r?.description ?? '');
    final isDefaultCat =
        r == null || RoutineCategories.defaults.contains(r.category);
    _category = isDefaultCat ? (r?.category ?? 'Wake Up') : 'Custom';
    _customCategoryController = TextEditingController(
      text: isDefaultCat ? '' : r.category,
    );
    _time = r != null
        ? TimeOfDay(hour: r.hour, minute: r.minute)
        : const TimeOfDay(hour: 7, minute: 30);
    _repeatDays = (r?.repeatDays ?? [1, 2, 3, 4, 5, 6, 7]).toSet();
    _isShared = r?.isShared ?? false;
    _reminderEnabled = r?.reminderEnabled ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _customCategoryController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
    );
    if (picked != null) {
      setState(() => _time = picked);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (uid == null) return;

    setState(() => _saving = true);
    final formattedTime =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    final effectiveCategory = _category == 'Custom'
        ? (_customCategoryController.text.trim().isEmpty
              ? 'Custom'
              : _customCategoryController.text.trim())
        : _category;
    final days = _repeatDays.isEmpty
        ? [1, 2, 3, 4, 5, 6, 7]
        : (_repeatDays.toList()..sort());

    try {
      final repo = ref.read(routinesRepositoryProvider);
      if (widget.existing == null) {
        await repo.createRoutine(
          uid: uid,
          title: _titleController.text,
          description: _descriptionController.text,
          category: effectiveCategory,
          scheduledTime: formattedTime,
          repeatDays: days,
          isShared: _isShared,
          reminderEnabled: _reminderEnabled,
        );
      } else {
        await repo.updateRoutine(
          id: widget.existing!.id,
          title: _titleController.text,
          description: _descriptionController.text,
          category: effectiveCategory,
          scheduledTime: formattedTime,
          repeatDays: days,
          isShared: _isShared,
          isEnabled: widget.existing!.isEnabled,
          reminderEnabled: _reminderEnabled,
        );
      }
      if (mounted) {
        context.showSnackBar('Routine saved.');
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
      appBar: AppBar(title: Text(isEdit ? 'Edit Routine' : 'New Routine')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppConstants.spacingMd),
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Routine Title',
                  hintText: 'e.g. Morning Walk',
                ),
                validator: (v) =>
                    (v?.trim().isEmpty ?? true) ? 'Title is required' : null,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              TextFormField(
                controller: _descriptionController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
              const SizedBox(height: AppConstants.spacingMd),
              Text('Category', style: context.textTheme.titleSmall),
              const SizedBox(height: AppConstants.spacingSm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: RoutineCategories.defaults.map((cat) {
                  return ChoiceChip(
                    label: Text(cat),
                    selected: _category == cat,
                    onSelected: (_) => setState(() => _category = cat),
                  );
                }).toList(),
              ),
              if (_category == 'Custom') ...[
                const SizedBox(height: AppConstants.spacingSm),
                TextFormField(
                  controller: _customCategoryController,
                  decoration: const InputDecoration(
                    labelText: 'Custom Category Name',
                  ),
                ),
              ],
              const SizedBox(height: AppConstants.spacingMd),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.radiusMd),
                  side: BorderSide(color: context.colorScheme.outline),
                ),
                leading: const Icon(
                  Icons.access_time_rounded,
                  color: AppColors.primary,
                ),
                title: const Text('Start Time'),
                trailing: Text(
                  _time.format(context),
                  style: context.textTheme.titleMedium,
                ),
                onTap: _pickTime,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              Text('Repeat Days', style: context.textTheme.titleSmall),
              const SizedBox(height: AppConstants.spacingSm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(7, (index) {
                  final day = index + 1;
                  final selected = _repeatDays.contains(day);
                  return FilterChip(
                    label: Text(_dayLabels[index]),
                    selected: selected,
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
              SwitchListTile(
                title: const Text('Routine Reminder Notification'),
                subtitle: const Text('Schedule local notification at start time'),
                value: _reminderEnabled,
                onChanged: (v) => setState(() => _reminderEnabled = v),
              ),
              SwitchListTile(
                title: const Text('Share with Connected Partner'),
                subtitle: const Text(
                  'Requires partner routine sharing enabled in Privacy Settings',
                ),
                value: _isShared,
                onChanged: (v) => setState(() => _isShared = v),
              ),
              const SizedBox(height: AppConstants.spacingLg),
              GradientButton(
                label: isEdit ? 'Update Routine' : 'Create Routine',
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
